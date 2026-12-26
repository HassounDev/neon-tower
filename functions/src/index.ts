import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { getFirestore } from "firebase-admin/firestore";
import { defineSecret, defineString } from "firebase-functions/params";
import { setGlobalOptions } from "firebase-functions/v2";
import { HttpsError, onCall, onRequest } from "firebase-functions/v2/https";
import * as logger from "firebase-functions/logger";

import { AccountDirectory, deleteAccount as deletePlayer } from "./account";
import { completeMerge as mergeInto, prepareMerge as openMerge } from "./account_merge";
import { revokeAppleAccess } from "./apple_revocation";
import { AppleTransactionVerifier } from "./apple_verifier";
import { BUNDLE_ID } from "./catalog";
import { ClientLine, MAX_LINES, parseLine } from "./ledger_rules";
import { syncLedger as syncLines } from "./ledger_sync";
import { parseSnapshot, syncProgress as syncSnapshot } from "./progress";
import {
  creditedPurchases,
  reverseTransaction,
  verifyAndCredit,
} from "./purchases";
import { InvalidTransactionError, TransactionVerifier } from "./verifier";

initializeApp();
setGlobalOptions({ region: "europe-west1", maxInstances: 10 });

/** App Store Connect Apple ID of "Neon Tower Stack". */
const APP_APPLE_ID = 6843640434;

/**
 * Apple root certificates (public .cer files from
 * apple.com/certificateauthority), deployed in functions/certs/ at step 3.7.
 * Without them nothing can be verified, so nothing is ever credited.
 */
function loadVerifier(): TransactionVerifier | null {
  const dir = join(__dirname, "..", "..", "certs");
  if (!existsSync(dir)) return null;
  const certificates = readdirSync(dir)
    .filter((f) => f.endsWith(".cer"))
    .map((f) => readFileSync(join(dir, f)));
  if (certificates.length === 0) return null;
  return new AppleTransactionVerifier({
    rootCertificates: certificates,
    bundleId: BUNDLE_ID,
    appAppleId: APP_APPLE_ID,
  });
}

let verifier: TransactionVerifier | null | undefined;
const getVerifier = (): TransactionVerifier | null =>
  verifier === undefined ? (verifier = loadVerifier()) : verifier;

/** Verifies a StoreKit 2 transaction and credits it once. */
export const verifyPurchase = onCall(async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "sign-in required");
  const { transactionId, signedTransaction } = (request.data ?? {}) as {
    transactionId?: unknown;
    signedTransaction?: unknown;
  };
  if (
    typeof transactionId !== "string" ||
    typeof signedTransaction !== "string" ||
    transactionId.length === 0 ||
    transactionId.length > 64 ||
    signedTransaction.length > 20000
  ) {
    throw new HttpsError("invalid-argument", "bad purchase payload");
  }
  const v = getVerifier();
  if (!v) throw new HttpsError("unavailable", "verification not configured");
  try {
    const result = await verifyAndCredit(getFirestore(), v, uid, {
      transactionId,
      signedTransaction,
    });
    logger.info("verifyPurchase", {
      uid,
      transactionId,
      status: result.status,
      ...(result.status === "rejected" ? { reason: result.reason } : {}),
    });
    return result;
  } catch (e) {
    logger.error("verifyPurchase failed", { uid, transactionId, error: `${e}` });
    throw new HttpsError("unavailable", "try again later");
  }
});

/** The caller's credited purchases (reconciliation). */
export const listPurchases = onCall(async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "sign-in required");
  return { purchases: await creditedPurchases(getFirestore(), uid) };
});

/** Sign in with Apple key: the .p8 content is only in Secret Manager. */
const appleSignInKey = defineSecret("APPLE_SIGN_IN_KEY");
const appleSignInKeyId = defineString("APPLE_SIGN_IN_KEY_ID");
const appleTeamId = defineString("APPLE_TEAM_ID");

const isMissingUser = (e: unknown): boolean =>
  (e as { code?: unknown })?.code === "auth/user-not-found";

const accounts: AccountDirectory = {
  async isAppleLinked(uid) {
    try {
      const user = await getAuth().getUser(uid);
      return user.providerData.some((p) => p.providerId === "apple.com");
    } catch (e) {
      if (isMissingUser(e)) return null;
      throw e;
    }
  },
  async delete(uid) {
    try {
      await getAuth().deleteUser(uid);
    } catch (e) {
      if (!isMissingUser(e)) throw e;
    }
  },
};

/** Deletes the caller's own account and data (Settings › Account). */
export const deleteAccount = onCall(
  { secrets: [appleSignInKey] },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "sign-in required");
    const { authorizationCode } = (request.data ?? {}) as {
      authorizationCode?: unknown;
    };
    if (
      authorizationCode != null &&
      (typeof authorizationCode !== "string" ||
        authorizationCode.length === 0 ||
        authorizationCode.length > 2000)
    ) {
      throw new HttpsError("invalid-argument", "bad authorization code");
    }
    try {
      const result = await deletePlayer(
        getFirestore(),
        accounts,
        uid,
        {
          authorizationCode: authorizationCode ?? undefined,
          revoke: (code) =>
            revokeAppleAccess(
              {
                teamId: appleTeamId.value(),
                keyId: appleSignInKeyId.value(),
                privateKey: appleSignInKey.value(),
              },
              code,
            ),
        },
        (e) => logger.error("Apple revocation failed", { error: `${e}` }),
      );
      // No uid: the log must not outlive the account it names.
      logger.info("deleteAccount", result);
      return result;
    } catch (e) {
      logger.error("deleteAccount failed", { error: `${e}` });
      throw new HttpsError("unavailable", "try again later");
    }
  },
);

/**
 * Step 1 of restoring an Apple account on this iPhone (Settings › Account):
 * the guest gets a single-use ticket for its data.
 */
export const prepareMerge = onCall(async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "sign-in required");
  if (request.auth?.token.firebase?.sign_in_provider !== "anonymous") {
    throw new HttpsError("failed-precondition", "guests only");
  }
  const ticket = await openMerge(getFirestore(), uid);
  if (!ticket) throw new HttpsError("failed-precondition", "already merged");
  return { ticket };
});

/** Step 2: the Apple account takes over the guest's data. */
export const completeMerge = onCall({ timeoutSeconds: 120 }, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "sign-in required");
  if (!request.auth?.token.firebase?.identities?.["apple.com"]) {
    throw new HttpsError("failed-precondition", "Apple accounts only");
  }
  const { ticket } = (request.data ?? {}) as { ticket?: unknown };
  if (typeof ticket !== "string" || ticket.length === 0 || ticket.length > 300) {
    throw new HttpsError("invalid-argument", "bad ticket");
  }
  try {
    const result = await mergeInto(getFirestore(), accounts, uid, ticket);
    logger.info("completeMerge", { uid, ...result });
    return result;
  } catch (e) {
    logger.error("completeMerge failed", { uid, error: `${e}` });
    throw new HttpsError("unavailable", "try again later");
  }
});

/**
 * When the caller's account was created. Refuses the still-valid token of an
 * account deleted since: its data must not come back.
 */
async function accountCreation(uid: string): Promise<Date> {
  try {
    return new Date((await getAuth().getUser(uid)).metadata.creationTime);
  } catch (e) {
    if (isMissingUser(e)) throw new HttpsError("unauthenticated", "no such account");
    logger.error("account lookup failed", { uid, error: `${e}` });
    throw new HttpsError("unavailable", "try again later");
  }
}

/** Progress sync: the device's progress in, the account's best out. */
export const syncProgress = onCall(async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "sign-in required");
  const snapshot = parseSnapshot(request.data);
  if (!snapshot) throw new HttpsError("invalid-argument", "bad progress payload");
  await accountCreation(uid);
  try {
    return await syncSnapshot(getFirestore(), uid, snapshot);
  } catch (e) {
    logger.error("syncProgress failed", { uid, error: `${e}` });
    throw new HttpsError("unavailable", "try again later");
  }
});

/** Wallet sync: the device's new lines in, the account's new lines out. */
export const syncLedger = onCall(async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "sign-in required");
  const { lines, cursor } = (request.data ?? {}) as { lines?: unknown; cursor?: unknown };
  if (
    !Array.isArray(lines) ||
    lines.length > MAX_LINES ||
    !Number.isSafeInteger(cursor) ||
    (cursor as number) < 0
  ) {
    throw new HttpsError("invalid-argument", "bad sync payload");
  }
  const parsed = lines.map(parseLine);
  if (parsed.includes(null)) throw new HttpsError("invalid-argument", "bad ledger line");
  const accountCreatedAt = await accountCreation(uid);
  try {
    const result = await syncLines(
      getFirestore(),
      uid,
      { lines: parsed as ClientLine[], cursor: cursor as number },
      { now: new Date(), accountCreatedAt },
    );
    const held = Object.keys(result.held).length;
    if (held > 0) logger.warn("syncLedger held lines", { uid, held: result.held });
    return result;
  } catch (e) {
    logger.error("syncLedger failed", { uid, error: `${e}` });
    throw new HttpsError("unavailable", "try again later");
  }
});

/** App Store Server Notifications V2: refunds and revocations. */
export const appStoreNotifications = onRequest(async (req, res) => {
  if (req.method !== "POST") {
    res.status(405).end();
    return;
  }
  const signedPayload = (req.body as { signedPayload?: unknown })?.signedPayload;
  const v = getVerifier();
  if (typeof signedPayload !== "string" || !v) {
    res.status(400).end();
    return;
  }
  try {
    const n = await v.verifyNotification(signedPayload);
    if (
      (n.notificationType === "REFUND" || n.notificationType === "REVOKE") &&
      n.transaction
    ) {
      const outcome = await reverseTransaction(
        getFirestore(),
        n.transaction.transactionId,
        n.notificationType,
      );
      logger.info("notification", {
        type: n.notificationType,
        transactionId: n.transaction.transactionId,
        outcome,
      });
    }
    res.status(200).end();
  } catch (e) {
    if (e instanceof InvalidTransactionError) {
      res.status(400).end();
      return;
    }
    logger.error("notification failed", { error: `${e}` });
    res.status(500).end(); // Apple retries
  }
});
