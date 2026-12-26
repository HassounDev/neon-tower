import { Firestore } from "firebase-admin/firestore";

import { MERGES, guestsMergedInto } from "./account_merge";

/** The sign-in side of an account, behind an interface for the tests. */
export interface AccountDirectory {
  /** Whether the account is linked to Apple; null when it no longer exists. */
  isAppleLinked(uid: string): Promise<boolean | null>;

  /** Deletes the sign-in account. Deleting a missing account succeeds. */
  delete(uid: string): Promise<void>;
}

export type DeleteAccountResult =
  | { status: "deleted"; appleAccess: "none" | "revoked" | "not-revoked" }
  | { status: "apple-sign-in-required" };

/**
 * Deletes a player's account (App Store Guideline 5.1.1(v),
 * docs/PHASE4_PLAN.md §1):
 *
 * 1. revokes the Sign in with Apple tokens of a linked account;
 * 2. unlinks the purchase records from the player: they are kept, without
 *    identity, for refunds and accounting, and can never be credited again;
 * 3. deletes `users/{uid}` and everything below it, and the traces of guest
 *    accounts merged into it;
 * 4. deletes the sign-in account, last: every step can be repeated, so a
 *    failure is fixed by trying again.
 *
 * A failed revocation doesn't keep the player's data: the account is deleted
 * and the app explains how to remove the access in the iPhone's settings.
 */
export async function deleteAccount(
  db: Firestore,
  directory: AccountDirectory,
  uid: string,
  apple: { authorizationCode?: string; revoke: (code: string) => Promise<void> },
  onRevokeError: (error: unknown) => void = () => {},
  now: () => Date = () => new Date(),
): Promise<DeleteAccountResult> {
  let appleAccess: "none" | "revoked" | "not-revoked" = "none";
  if (await directory.isAppleLinked(uid)) {
    if (!apple.authorizationCode) return { status: "apple-sign-in-required" };
    try {
      await apple.revoke(apple.authorizationCode);
      appleAccess = "revoked";
    } catch (e) {
      onRevokeError(e);
      appleAccess = "not-revoked";
    }
  }

  const mine = db.collection("iapTransactions").where("uid", "==", uid).limit(400);
  for (let page = await mine.get(); !page.empty; page = await mine.get()) {
    const batch = db.batch();
    for (const doc of page.docs) {
      batch.update(doc.ref, { uid: null, accountDeletedAt: now() });
    }
    await batch.commit();
  }

  await db.recursiveDelete(db.collection("users").doc(uid));
  for (const id of [uid, ...(await guestsMergedInto(db, uid))]) {
    await db.collection(MERGES).doc(id).delete();
  }
  await directory.delete(uid);
  return { status: "deleted", appleAccess };
}
