import { DocumentData, Firestore, Timestamp } from "firebase-admin/firestore";

import { MERGES } from "./account_merge";
import { appendLines, ledgerOf, readWallet } from "./ledger";
import { ClientLine, Context, judge } from "./ledger_rules";

export const PAGE = 500;

export interface SyncedLine extends ClientLine {
  items: string[];
}

export interface SyncResult {
  uid: string;
  /** Lines not accepted now, with the reason: the device keeps them. */
  held: Record<string, string>;
  /** Lines after the device's cursor, oldest first. */
  lines: SyncedLine[];
  cursor: number;
  more: boolean;
}

const millis = (value: unknown): number =>
  value instanceof Timestamp ? value.toMillis() : 0;

/**
 * Wallet sync (docs/PHASE4_PLAN.md §3): adds the device's new lines to the
 * account's ledger, then returns what the device doesn't have yet. A line
 * already there counts as accepted, so every call can be repeated.
 */
export async function syncLedger(
  db: Firestore,
  uid: string,
  request: { lines: readonly ClientLine[]; cursor: number },
  context: Context,
): Promise<SyncResult> {
  // A repeated id counts once.
  const sent = [...new Map(request.lines.map((l) => [l.id, l])).values()];
  let held: Record<string, string> = {};
  if (sent.length > 0) {
    held = await db.runTransaction(async (t) => {
      const merge = await t.get(db.collection(MERGES).doc(uid));
      if (merge.data()?.status === "merged") throw new Error("account was merged");
      const wallet = await readWallet(t, db, uid);
      const stored = await t.getAll(...sent.map((l) => ledgerOf(db, uid).doc(l.id)));
      const known = new Set(stored.filter((d) => d.exists).map((d) => d.id));
      const result = judge(
        sent.filter((l) => !known.has(l.id)),
        wallet,
        context,
      );
      appendLines(
        t,
        db,
        uid,
        wallet,
        result.accepted.map((l) => ({
          id: l.id,
          data: {
            kind: l.kind,
            coinsDelta: l.coinsDelta,
            gemsDelta: l.gemsDelta,
            items: l.id.startsWith("item:") ? [l.id.slice("item:".length)] : [],
            sourceRef: l.sourceRef,
            createdAt: new Date(Math.min(Math.max(l.createdAt, 0), context.now.getTime())),
          },
        })),
        context.now,
      );
      t.set(db.collection("users").doc(uid), { lastSeenAt: context.now }, { merge: true });
      return result.held;
    });
  }

  const page = await ledgerOf(db, uid)
    .where("rev", ">", request.cursor)
    .orderBy("rev")
    .limit(PAGE)
    .get();
  const toLine = (id: string, d: DocumentData): SyncedLine => ({
    id,
    kind: d.kind as string,
    coinsDelta: (d.coinsDelta as number | undefined) ?? 0,
    gemsDelta: (d.gemsDelta as number | undefined) ?? 0,
    items: (d.items as string[] | undefined) ?? [],
    sourceRef: (d.sourceRef as string | undefined) ?? "",
    createdAt: millis(d.createdAt),
  });
  return {
    uid,
    held,
    lines: page.docs.map((d) => toLine(d.id, d.data())),
    cursor: page.empty ? request.cursor : (page.docs[page.size - 1].data().rev as number),
    more: page.size === PAGE,
  };
}
