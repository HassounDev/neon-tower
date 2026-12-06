import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { setGlobalOptions } from "firebase-functions/v2";
import { HttpsError, onCall, onRequest } from "firebase-functions/v2/https";
import * as logger from "firebase-functions/logger";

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
