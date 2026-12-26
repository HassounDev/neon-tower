import { DocumentData, Firestore, Transaction } from "firebase-admin/firestore";

/**
 * The server ledger `users/{uid}/ledger/{id}`: append-only, one line per id.
 * Every line gets the next revision of the wallet (`rev`), so a device asks
 * for "everything after revision n" and never misses or repeats a line.
 */
export interface Wallet {
  coins: number;
  gems: number;
  revision: number;
  /** Lifetime totals compared with the caps (ledger_rules.ts). */
  runCoins: number;
  dailyGems: number;
}

export const isRun = (id: string): boolean => id.startsWith("run:");
export const isDaily = (id: string): boolean => id.startsWith("daily:");

const walletRef = (db: Firestore, uid: string) =>
  db.collection("users").doc(uid).collection("wallet").doc("current");

export const ledgerOf = (db: Firestore, uid: string) =>
  db.collection("users").doc(uid).collection("ledger");

/** Read inside the transaction, before any write. */
export async function readWallet(
  t: Transaction,
  db: Firestore,
  uid: string,
): Promise<Wallet> {
  const data = (await t.get(walletRef(db, uid))).data() ?? {};
  const read = (key: string) => (data[key] as number | undefined) ?? 0;
  return {
    coins: read("coins"),
    gems: read("gems"),
    revision: read("revision"),
    runCoins: read("runCoins"),
    dailyGems: read("dailyGems"),
  };
}

/** Adds one line to the totals of [wallet]. */
export function addToWallet(
  wallet: Wallet,
  line: { id: string; coinsDelta: number; gemsDelta: number },
): void {
  wallet.coins += line.coinsDelta;
  wallet.gems += line.gemsDelta;
  if (isRun(line.id)) wallet.runCoins += line.coinsDelta;
  if (isDaily(line.id)) wallet.dailyGems += line.gemsDelta;
}

/**
 * Appends lines the account doesn't have and updates its wallet, in the
 * caller's transaction. [wallet] comes from [readWallet] in the same one.
 */
export function appendLines(
  t: Transaction,
  db: Firestore,
  uid: string,
  wallet: Wallet,
  lines: readonly { id: string; data: DocumentData }[],
  at: Date,
): void {
  if (lines.length === 0) return;
  const next = { ...wallet };
  for (const { id, data } of lines) {
    next.revision++;
    addToWallet(next, {
      id,
      coinsDelta: (data.coinsDelta as number | undefined) ?? 0,
      gemsDelta: (data.gemsDelta as number | undefined) ?? 0,
    });
    t.create(ledgerOf(db, uid).doc(id), { ...data, rev: next.revision });
  }
  t.set(walletRef(db, uid), { ...next, updatedAt: at }, { merge: true });
}
