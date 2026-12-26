import { FieldValue, Firestore } from "firebase-admin/firestore";
import { v5 as uuidv5 } from "uuid";

import { MERGES, guestsMergedInto } from "./account_merge";
import { BUNDLE_ID, Grant, grantFor } from "./catalog";
import {
  InvalidTransactionError,
  TransactionVerifier,
  VerifiedTransaction,
} from "./verifier";

/**
 * Namespace of the StoreKit appAccountToken: token = UUIDv5(uid, namespace).
 * The app derives the same token from the signed-in uid (step 3.6), so a
 * transaction can only be credited to the account that made it.
 * Never change it: existing transactions carry tokens derived from it.
 */
export const ACCOUNT_TOKEN_NAMESPACE = "3072322c-ead0-44a7-8b64-cc6718c0eb9f";

export const accountTokenFor = (uid: string): string =>
  uuidv5(uid, ACCOUNT_TOKEN_NAMESPACE);

export interface CreditedGrant extends Grant {
  transactionId: string;
  productId: string;
}

export type VerifyResult =
  | { status: "credited"; grant: CreditedGrant; replay: boolean }
  | { status: "rejected"; reason: string };

/**
 * Verifies an App Store transaction and credits it once
 * (docs/IAP_ARCHITECTURE.md §4, docs/PHASE3_PLAN.md §7):
 *
 * 1. Apple's signature, bundle id, consumable type, known product, not
 *    revoked, transaction id as claimed, appAccountToken of the caller;
 * 2. in ONE Firestore transaction: the transaction document is created only
 *    if absent, the ledger line and the wallet change are written with it.
 *    A replay (same transaction) returns the stored grant; concurrent calls
 *    cannot both credit.
 *
 * Throws only for transient failures (the caller maps them to
 * "unavailable" so the app retries later).
 */
export async function verifyAndCredit(
  db: Firestore,
  verifier: TransactionVerifier,
  uid: string,
  request: { transactionId: string; signedTransaction: string },
  now: () => Date = () => new Date(),
): Promise<VerifyResult> {
  let tx: VerifiedTransaction;
  try {
    tx = await verifier.verifyTransaction(request.signedTransaction);
  } catch (e) {
    if (e instanceof InvalidTransactionError) {
      return { status: "rejected", reason: "invalid signature" };
    }
    throw e;
  }

  // A purchase started as a guest that was merged into this account since.
  const guests =
    tx.appAccountToken === accountTokenFor(uid) ? [] : await guestsMergedInto(db, uid);
  const rejection = check(tx, uid, request.transactionId, guests);
  if (rejection) return { status: "rejected", reason: rejection };
  const grant = grantFor(tx.productId)!;

  const txRef = db.collection("iapTransactions").doc(tx.transactionId);
  const userRef = db.collection("users").doc(uid);
  const ledgerRef = userRef.collection("ledger").doc(`purchase:${tx.transactionId}`);
  const walletRef = userRef.collection("wallet").doc("current");

  return db.runTransaction(async (t) => {
    // A late call of a guest merged meanwhile: retried as the Apple account.
    const merge = await t.get(db.collection(MERGES).doc(uid));
    if (merge.data()?.status === "merged") throw new Error("account was merged");
    const existing = await t.get(txRef);
    const credited: CreditedGrant = {
      transactionId: tx.transactionId,
      productId: tx.productId,
      ...grant,
    };
    if (existing.exists) {
      const data = existing.data()!;
      if (data.uid !== uid) {
        return { status: "rejected", reason: "transaction of another account" };
      }
      if (data.status !== "credited") {
        return { status: "rejected", reason: `transaction ${data.status}` };
      }
      return { status: "credited", grant: data.grant as CreditedGrant, replay: true };
    }
    const at = now();
    t.create(txRef, {
      uid,
      productId: tx.productId,
      originalTransactionId: tx.originalTransactionId,
      environment: tx.environment,
      grant: credited,
      status: "credited",
      creditedAt: at,
    });
    t.create(ledgerRef, {
      kind: "purchase",
      coinsDelta: grant.coins,
      gemsDelta: grant.gems,
      items: grant.items,
      sourceRef: tx.productId,
      createdAt: at,
    });
    t.set(
      walletRef,
      {
        coins: FieldValue.increment(grant.coins),
        gems: FieldValue.increment(grant.gems),
        revision: FieldValue.increment(1),
        updatedAt: at,
      },
      { merge: true },
    );
    t.set(userRef, { lastSeenAt: at }, { merge: true });
    return { status: "credited", grant: credited, replay: false };
  });
}

/**
 * Why the transaction cannot be credited to [uid], or null. [mergedGuests]
 * are the guest accounts merged into it: their purchases are its own.
 */
export function check(
  tx: VerifiedTransaction,
  uid: string,
  claimedTransactionId: string,
  mergedGuests: readonly string[] = [],
): string | null {
  if (tx.transactionId !== claimedTransactionId) return "transaction id mismatch";
  if (tx.bundleId !== BUNDLE_ID) return "wrong app";
  if (tx.type !== "Consumable") return "not a consumable";
  if (!grantFor(tx.productId)) return "unknown product";
  if (tx.revocationDate) return "revoked";
  if (![uid, ...mergedGuests].some((u) => tx.appAccountToken === accountTokenFor(u))) {
    return "other account";
  }
  return null;
}

/** Purchases credited to [uid] (reconciliation on the device). */
export async function creditedPurchases(
  db: Firestore,
  uid: string,
): Promise<CreditedGrant[]> {
  const snapshot = await db
    .collection("iapTransactions")
    .where("uid", "==", uid)
    .where("status", "==", "credited")
    .get();
  return snapshot.docs.map((d) => d.data().grant as CreditedGrant);
}

/**
 * Refund / revocation from App Store Server Notifications: marks the
 * transaction and appends a reversing ledger line once. The wallet may go
 * negative (policy decided with Phase 4 sync; spending is blocked by it).
 */
export async function reverseTransaction(
  db: Firestore,
  transactionId: string,
  reason: string,
  now: () => Date = () => new Date(),
): Promise<"reversed" | "unknown" | "already"> {
  const txRef = db.collection("iapTransactions").doc(transactionId);
  return db.runTransaction(async (t) => {
    const snap = await t.get(txRef);
    if (!snap.exists) return "unknown";
    const data = snap.data()!;
    if (data.status !== "credited") return "already";
    const at = now();
    t.update(txRef, { status: "reversed", reversedAt: at, reverseReason: reason });
    // The player deleted the account: no wallet left to correct.
    if (data.uid === null) return "reversed";
    const grant = data.grant as CreditedGrant;
    const userRef = db.collection("users").doc(data.uid as string);
    t.create(userRef.collection("ledger").doc(`refund:${transactionId}`), {
      kind: "refund",
      coinsDelta: -grant.coins,
      gemsDelta: -grant.gems,
      items: grant.items,
      sourceRef: grant.productId,
      createdAt: at,
    });
    t.set(
      userRef.collection("wallet").doc("current"),
      {
        coins: FieldValue.increment(-grant.coins),
        gems: FieldValue.increment(-grant.gems),
        revision: FieldValue.increment(1),
        updatedAt: at,
      },
      { merge: true },
    );
    return "reversed";
  });
}
