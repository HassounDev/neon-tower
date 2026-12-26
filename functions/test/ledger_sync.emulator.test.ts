/** Wallet sync against the Firestore emulator. Run: npm run test:emulator */
import { strict as assert } from "node:assert";
import { after, before, beforeEach, describe, it } from "node:test";

import { deleteApp, initializeApp } from "firebase-admin/app";
import { Firestore, getFirestore } from "firebase-admin/firestore";

import { completeMerge, prepareMerge } from "../src/account_merge";
import { ClientLine } from "../src/ledger_rules";
import { PAGE, syncLedger } from "../src/ledger_sync";
import { accountTokenFor, reverseTransaction, verifyAndCredit } from "../src/purchases";
import { TransactionVerifier, VerifiedTransaction } from "../src/verifier";

// Its own project: test files run at the same time and clear their data.
const PROJECT = "demo-neon-tower-sync";
const verifier: TransactionVerifier = {
  verifyTransaction: async (signed) => JSON.parse(signed) as VerifiedTransaction,
  verifyNotification: async () => {
    throw new Error("unused");
  },
};

describe("syncLedger (Firestore emulator)", () => {
  const app = initializeApp({ projectId: PROJECT }, "sync-test");
  let db: Firestore;
  before(() => {
    assert.ok(process.env.FIRESTORE_EMULATOR_HOST, "run through `npm run test:emulator`");
    db = getFirestore(app);
  });
  after(() => deleteApp(app));
  beforeEach(async () => {
    await fetch(
      `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`,
      { method: "DELETE" },
    );
  });

  const now = new Date();
  const line = (
    id: string, kind: string, coinsDelta: number, gemsDelta = 0, sourceRef = "infinity",
  ): ClientLine => ({ id, kind, coinsDelta, gemsDelta, sourceRef, createdAt: now.getTime() });
  const run = (id: string, coins = 10) => line(`run:${id}`, "reward", coins);
  const sync = (uid: string, lines: ClientLine[], cursor = 0) =>
    syncLedger(db, uid, { lines, cursor }, { now, accountCreatedAt: now });
  const wallet = async (uid: string) =>
    (await db.doc(`users/${uid}/wallet/current`).get()).data() ?? {};
  const buy = (uid: string, id: string) =>
    verifyAndCredit(db, verifier, uid, {
      transactionId: id,
      signedTransaction: JSON.stringify({
        transactionId: id, originalTransactionId: id,
        productId: "com.allcomp.neontower.bundle.starter",
        bundleId: "com.allcomp.neontower", type: "Consumable",
        appAccountToken: accountTokenFor(uid), environment: "Sandbox",
      } satisfies VerifiedTransaction),
    });

  it("adds lines once, however often they are sent", async () => {
    const lines = [run("a"), run("b"), run("b"), line("level:w1-l01:first", "reward", 50)];
    const first = await sync("alice", lines);
    assert.deepEqual(first.lines.map((l) => l.id), ["run:a", "run:b", "level:w1-l01:first"]);
    assert.equal(first.cursor, 3);
    assert.equal(first.more, false);
    const again = await sync("alice", lines, first.cursor);
    assert.deepEqual(again, { uid: "alice", held: {}, lines: [], cursor: 3, more: false });
    const w = await wallet("alice");
    assert.deepEqual([w.coins, w.runCoins, w.revision], [70, 20, 3]);
  });

  it("two phones at the same time: nothing lost, nothing twice", async () => {
    await Promise.all([
      sync("alice", [run("a"), line("level:w1-l01:first", "reward", 50)]),
      sync("alice", [run("b"), line("level:w1-l01:first", "reward", 50)]),
    ]);
    const all = await sync("alice", []);
    assert.equal(all.lines.length, 3);
    assert.equal(new Set(all.lines.map((l) => l.id)).size, 3);
    assert.equal((await wallet("alice")).coins, 70);
  });

  it("purchases and refunds reach the phone; purchased Gems can be spent", async () => {
    await buy("alice", "t1");
    const one = await sync("alice", [line("item:skin.prism", "spend", 0, -60, "skin.prism")]);
    assert.deepEqual(one.held, {});
    assert.deepEqual(one.lines.map((l) => [l.id, l.items]), [
      ["purchase:t1", ["skin.sunset"]],
      ["item:skin.prism", ["skin.prism"]],
    ]);
    await reverseTransaction(db, "t1", "REFUND");
    const two = await sync("alice", [], one.cursor);
    assert.deepEqual(two.lines.map((l) => [l.id, l.gemsDelta]), [["refund:t1", -60]]);
    assert.equal((await wallet("alice")).gems, -60);
  });

  it("held lines are not written and are accepted once they are valid", async () => {
    const item = line("item:skin.sunset", "spend", -2000, 0, "skin.sunset");
    const forged = line("purchase:fake", "purchase", 0, 500);
    const first = await sync("alice", [item, forged, run("a")]);
    assert.deepEqual(first.held, { "item:skin.sunset": "funds", "purchase:fake": "unknown" });
    assert.equal((await wallet("alice")).coins, 10);
    const later = await sync("alice", [run("b", 2000), item], first.cursor);
    assert.deepEqual(later.held, {});
    assert.equal((await wallet("alice")).coins, 10);
  });

  it("a long history arrives in pages", async () => {
    const lines = Array.from({ length: PAGE + 20 }, (_, i) => run(`${i}`, 1));
    for (let i = 0; i < lines.length; i += 200) await sync("alice", lines.slice(i, i + 200));
    const one = await sync("alice", []);
    assert.deepEqual([one.lines.length, one.more], [PAGE, true]);
    const two = await sync("alice", [], one.cursor);
    assert.deepEqual([two.lines.length, two.more], [20, false]);
  });

  it("after a merge the account has both histories, numbered again", async () => {
    const directory = { isAppleLinked: async () => false, delete: async () => {} };
    const shared = line("level:w1-l01:first", "reward", 50);
    await sync("apple", [run("a"), shared]);
    await sync("guest", [run("g"), shared]);
    await completeMerge(db, directory, "apple", (await prepareMerge(db, "guest"))!);
    const news = await sync("apple", [], 2);
    assert.deepEqual(news.lines.map((l) => l.id), ["run:g"]);
    assert.equal(news.cursor, 3);
    const w = await wallet("apple");
    assert.deepEqual([w.coins, w.runCoins], [70, 20]);
    await assert.rejects(sync("guest", [run("late")]), "the merged guest gets nothing");
  });
});
