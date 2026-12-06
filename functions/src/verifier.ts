/**
 * Apple transaction verification, behind an interface so tests use a fake
 * and no Apple credential is needed to develop (docs/PHASE3_PLAN.md §7).
 */

/** The fields of a verified StoreKit 2 transaction that matter here. */
export interface VerifiedTransaction {
  transactionId: string;
  originalTransactionId: string;
  productId: string;
  bundleId: string;
  /** "Consumable", "Non-Consumable", … */
  type: string;
  appAccountToken?: string;
  /** "Production" | "Sandbox" | "Xcode" … */
  environment: string;
  revocationDate?: number;
}

/** A verified App Store Server Notification V2. */
export interface VerifiedNotification {
  notificationType: string;
  subtype?: string;
  transaction?: VerifiedTransaction;
}

/** The signature / payload is not genuine or not for this app. */
export class InvalidTransactionError extends Error {}

export interface TransactionVerifier {
  /** Verifies a StoreKit 2 signed transaction (JWS). */
  verifyTransaction(signedTransaction: string): Promise<VerifiedTransaction>;

  /** Verifies a signed App Store Server Notification V2 payload. */
  verifyNotification(signedPayload: string): Promise<VerifiedNotification>;
}
