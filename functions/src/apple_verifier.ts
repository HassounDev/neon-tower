import {
  Environment,
  SignedDataVerifier,
  VerificationException,
} from "@apple/app-store-server-library";

import {
  InvalidTransactionError,
  TransactionVerifier,
  VerifiedNotification,
  VerifiedTransaction,
} from "./verifier";

/**
 * Production verifier: checks Apple's JWS signature chain against Apple's
 * root certificates with Apple's official library. No network call and no
 * private key are needed for this check; the root certificates (public, from
 * apple.com/certificateauthority) are supplied at deployment (step 3.7).
 *
 * Sandbox transactions (TestFlight, App Review) are verified with a sandbox
 * verifier; the caller records the environment.
 */
export class AppleTransactionVerifier implements TransactionVerifier {
  private readonly verifiers: SignedDataVerifier[];

  constructor(options: {
    rootCertificates: Buffer[];
    bundleId: string;
    /** Required by Apple's library for production verification. */
    appAppleId?: number;
  }) {
    const online = true; // check revocation (OCSP) of the certificate chain
    this.verifiers = [
      new SignedDataVerifier(
        options.rootCertificates,
        online,
        Environment.PRODUCTION,
        options.bundleId,
        options.appAppleId,
      ),
      new SignedDataVerifier(
        options.rootCertificates,
        online,
        Environment.SANDBOX,
        options.bundleId,
      ),
    ];
  }

  async verifyTransaction(signed: string): Promise<VerifiedTransaction> {
    const decoded = await this.firstValid((v) =>
      v.verifyAndDecodeTransaction(signed),
    );
    return toVerified(decoded);
  }

  async verifyNotification(signed: string): Promise<VerifiedNotification> {
    const decoded = await this.firstValid((v) =>
      v.verifyAndDecodeNotification(signed),
    );
    const signedTransaction = decoded.data?.signedTransactionInfo;
    return {
      notificationType: String(decoded.notificationType ?? ""),
      subtype: decoded.subtype ? String(decoded.subtype) : undefined,
      transaction: signedTransaction
        ? await this.verifyTransaction(signedTransaction)
        : undefined,
    };
  }

  private async firstValid<T>(
    verify: (v: SignedDataVerifier) => Promise<T>,
  ): Promise<T> {
    let lastError: unknown;
    for (const verifier of this.verifiers) {
      try {
        return await verify(verifier);
      } catch (e) {
        lastError = e;
        if (!(e instanceof VerificationException)) throw e;
      }
    }
    throw new InvalidTransactionError(`invalid signed data: ${lastError}`);
  }
}

function toVerified(t: {
  transactionId?: string;
  originalTransactionId?: string;
  productId?: string;
  bundleId?: string;
  type?: unknown;
  appAccountToken?: string;
  environment?: unknown;
  revocationDate?: number;
}): VerifiedTransaction {
  if (!t.transactionId || !t.productId || !t.bundleId) {
    throw new InvalidTransactionError("incomplete transaction");
  }
  return {
    transactionId: t.transactionId,
    originalTransactionId: t.originalTransactionId ?? t.transactionId,
    productId: t.productId,
    bundleId: t.bundleId,
    type: String(t.type ?? ""),
    appAccountToken: t.appAccountToken,
    environment: String(t.environment ?? ""),
    revocationDate: t.revocationDate,
  };
}
