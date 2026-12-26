import { createHash, randomBytes, timingSafeEqual } from "node:crypto";

import { Firestore } from "firebase-admin/firestore";

import { AccountDirectory } from "./account";
import { appendLines, readWallet } from "./ledger";
import { mergeProgress, progressRef, readProgress } from "./progress";

/**
 * Merges a guest account into the Apple account the player already has
 * (reinstall or new iPhone, docs/PHASE4_PLAN.md §2).
 *
 * `accountMerges/{guestUid}` holds the whole life of a merge:
 * - `open`: the guest asked for it; only the hash of the secret is stored;
 * - `merged` into `into`: done. It stays, because App Store transactions
 *   started by the guest still carry the guest's token and must be credited
 *   to the Apple account.
 */
export const MERGES = "accountMerges";

/**
 * Long on purpose: once the app has switched to the Apple account nobody can
 * sign in as the guest again, so an expired ticket would strand its data. The
 * secret is random (256 bits), single use, and kept on the guest's iPhone.
 */
export const TICKET_LIFETIME_MS = 30 * 24 * 60 * 60 * 1000;

const hash = (secret: string): Buffer =>
  createHash("sha256").update(secret).digest();

/** Guest accounts merged into [uid]. */
export async function guestsMergedInto(db: Firestore, uid: string): Promise<string[]> {
  const merges = await db.collection(MERGES).where("into", "==", uid).get();
  return merges.docs.map((d) => d.id);
}

/**
 * Creates the guest's ticket; a new one replaces the previous one. Null when
 * the guest was already merged.
 */
export async function prepareMerge(
  db: Firestore,
  guestUid: string,
  now: () => Date = () => new Date(),
): Promise<string | null> {
  const secret = randomBytes(32).toString("base64url");
  const ref = db.collection(MERGES).doc(guestUid);
  return db.runTransaction(async (t) => {
    if ((await t.get(ref)).data()?.status === "merged") return null;
    t.set(ref, {
      status: "open",
      secretHash: hash(secret).toString("hex"),
      expiresAt: new Date(now().getTime() + TICKET_LIFETIME_MS),
    });
    return `${guestUid}.${secret}`;
  });
}

export type MergeResult =
  | { status: "merged" }
  | { status: "rejected"; reason: string };

/**
 * Moves everything the guest has on the server to [uid], once, in ONE
 * Firestore transaction, then deletes the guest. Repeating the call with the
 * same ticket finishes an interrupted clean-up and never adds anything twice.
 *
 * The caller must have checked that [uid] is signed in with Apple. Throws only
 * for transient failures (the app keeps the ticket and tries again).
 */
export async function completeMerge(
  db: Firestore,
  directory: AccountDirectory,
  uid: string,
  ticket: string,
  now: () => Date = () => new Date(),
): Promise<MergeResult> {
  const reject = (reason: string): MergeResult => ({ status: "rejected", reason });
  const dot = ticket.lastIndexOf(".");
  const guestUid = ticket.slice(0, dot);
  if (dot <= 0 || guestUid.includes("/")) return reject("bad ticket");
  if (guestUid === uid) return reject("same account");
  // A guest who linked an Apple ID since then is an account of its own.
  if (await directory.isAppleLinked(guestUid)) return reject("not a guest");

  const mergeRef = db.collection(MERGES).doc(guestUid);
  const guestRef = db.collection("users").doc(guestUid);
  const targetRef = db.collection("users").doc(uid);

  const result = await db.runTransaction(async (t): Promise<MergeResult> => {
    const merge = (await t.get(mergeRef)).data();
    if (
      !merge ||
      !timingSafeEqual(
        Buffer.from(merge.secretHash as string, "hex"),
        hash(ticket.slice(dot + 1)),
      )
    ) {
      return reject("unknown ticket");
    }
    if (merge.status === "merged") {
      return merge.into === uid ? { status: "merged" } : reject("ticket already used");
    }
    if (merge.expiresAt.toMillis() < now().getTime()) return reject("ticket expired");

    const guestLedger = await t.get(guestRef.collection("ledger"));
    const purchases = await t.get(
      db.collection("iapTransactions").where("uid", "==", guestUid),
    );
    const targetLines = guestLedger.empty
      ? []
      : await t.getAll(
          ...guestLedger.docs.map((d) => targetRef.collection("ledger").doc(d.id)),
        );
    // The union by id: a one-time reward both accounts have counts once.
    const known = new Set(targetLines.filter((d) => d.exists).map((d) => d.id));
    const moved = guestLedger.docs
      .filter((d) => !known.has(d.id))
      .map((d) => ({ id: d.id, data: d.data() }));
    const wallet = await readWallet(t, db, uid);
    const guestProgress = await t.get(progressRef(db, guestUid));
    const progress = await t.get(progressRef(db, uid));

    const at = now();
    appendLines(t, db, uid, wallet, moved, at);
    if (guestProgress.exists) {
      const merged = mergeProgress(
        readProgress(progress.data()),
        readProgress(guestProgress.data()),
      );
      t.set(progressRef(db, uid), { ...merged, updatedAt: at });
    }
    for (const purchase of purchases.docs) t.update(purchase.ref, { uid });
    t.set(targetRef, { lastSeenAt: at }, { merge: true });
    t.update(mergeRef, { status: "merged", into: uid, mergedAt: at });
    return { status: "merged" };
  });

  if (result.status === "merged") {
    await db.recursiveDelete(guestRef);
    await directory.delete(guestUid);
  }
  return result;
}
