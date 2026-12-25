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
import { revokeAppleAccess } from "./apple_revocation";
import { AppleTransactionVerifier } from "./apple_verifier";
import { BUNDLE_ID } from "./catalog";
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
