import { createHash, randomBytes, timingSafeEqual } from "node:crypto";

import { FieldValue, Firestore } from "firebase-admin/firestore";

import { AccountDirectory } from "./account";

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

export interface LedgerLine {
  id: string;
  coinsDelta: number;
  gemsDelta: number;
}

/**
 * Which guest lines the target receives: the union by id. A line both
 * accounts have (a one-time reward) counts once.
 */
export function planLedgerMerge<T extends LedgerLine>(
  guest: readonly T[],
  targetIds: ReadonlySet<string>,
): { moved: T[]; coins: number; gems: number } {
  const moved = guest.filter((line) => !targetIds.has(line.id));
  return {
    moved,
    coins: moved.reduce((sum, line) => sum + line.coinsDelta, 0),
    gems: moved.reduce((sum, line) => sum + line.gemsDelta, 0),
  };
}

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
    const { moved, coins, gems } = planLedgerMerge(
      guestLedger.docs.map((d) => ({
        id: d.id,
        coinsDelta: (d.data().coinsDelta as number | undefined) ?? 0,
        gemsDelta: (d.data().gemsDelta as number | undefined) ?? 0,
        data: d.data(),
      })),
      new Set(targetLines.filter((d) => d.exists).map((d) => d.id)),
    );

    const at = now();
    for (const line of moved) {
      t.create(targetRef.collection("ledger").doc(line.id), line.data);
    }
    for (const purchase of purchases.docs) t.update(purchase.ref, { uid });
    if (moved.length > 0) {
      t.set(
        targetRef.collection("wallet").doc("current"),
        {
          coins: FieldValue.increment(coins),
          gems: FieldValue.increment(gems),
          revision: FieldValue.increment(1),
          updatedAt: at,
        },
        { merge: true },
      );
    }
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
