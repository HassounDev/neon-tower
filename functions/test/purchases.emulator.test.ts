/**
 * Purchase crediting against the Firestore emulator, with a fake Apple
 * verifier (no Apple credential, no real purchase).
 * Run: npm run test:emulator
 */
import { strict as assert } from "node:assert";
import { after, before, beforeEach, describe, it } from "node:test";

import { deleteApp, initializeApp } from "firebase-admin/app";
import { Firestore, getFirestore } from "firebase-admin/firestore";

import {
  accountTokenFor,
  creditedPurchases,
  reverseTransaction,
  verifyAndCredit,
} from "../src/purchases";
import {
  InvalidTransactionError,
  TransactionVerifier,
  VerifiedNotification,
  VerifiedTransaction,
} from "../src/verifier";

const GEMS = "com.allcomp.neontower.gems.small";
const STARTER = "com.allcomp.neontower.bundle.starter";

/** "Signed" transactions are JSON; "bad" ones fail verification. */
class FakeVerifier implements TransactionVerifier {
  async verifyTransaction(signed: string): Promise<VerifiedTransaction> {
    if (signed === "bad") throw new InvalidTransactionError("bad");
    if (signed === "network") throw new Error("Apple unreachable");
    return JSON.parse(signed) as VerifiedTransaction;
  }

  async verifyNotification(): Promise<VerifiedNotification> {
    throw new Error("unused");
  }
}

const signed = (
  uid: string,
  transactionId: string,
  overrides: Partial<VerifiedTransaction> = {},
): string =>
  JSON.stringify({
    transactionId,
    originalTransactionId: transactionId,
    productId: GEMS,
    bundleId: "com.allcomp.neontower",
    type: "Consumable",
    appAccountToken: accountTokenFor(uid),
    environment: "Sandbox",
    ...overrides,
  } satisfies VerifiedTransaction);

describe("verifyAndCredit (Firestore emulator)", () => {
  const app = initializeApp({ projectId: "demo-neon-tower" }, "purchases-test");
  let db: Firestore;
  const verifier = new FakeVerifier();

  before(() => {
    assert.ok(
      process.env.FIRESTORE_EMULATOR_HOST,
      "run through `npm run test:emulator`",
    );
    db = getFirestore(app);
  });
  after(() => deleteApp(app));
  beforeEach(async () => {
    await fetch(
      `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/demo-neon-tower/databases/(default)/documents`,
      { method: "DELETE" },
    );
  });

  const wallet = async (uid: string) =>
    (await db.doc(`users/${uid}/wallet/current`).get()).data() ?? {};

  it("credits a verified purchase once: transaction, ledger, wallet", async () => {
    const result = await verifyAndCredit(db, verifier, "alice", {
      transactionId: "t1",
      signedTransaction: signed("alice", "t1"),
    });
    assert.equal(result.status, "credited");
    assert.deepEqual((await wallet("alice")).gems, 50);
    const ledger = await db.doc("users/alice/ledger/purchase:t1").get();
    assert.equal(ledger.data()?.gemsDelta, 50);
    const tx = await db.doc("iapTransactions/t1").get();
    assert.equal(tx.data()?.uid, "alice");
    assert.equal(tx.data()?.environment, "Sandbox");
  });

  it("a replay returns the stored grant and pays nothing more", async () => {
    const request = { transactionId: "t2", signedTransaction: signed("alice", "t2") };
    await verifyAndCredit(db, verifier, "alice", request);
    const replay = await verifyAndCredit(db, verifier, "alice", request);
    assert.equal(replay.status, "credited");
    assert.equal(replay.status === "credited" && replay.replay, true);
    assert.equal((await wallet("alice")).gems, 50);
  });

  it("concurrent duplicates credit exactly once", async () => {
    const request = { transactionId: "t3", signedTransaction: signed("bob", "t3") };
    const results = await Promise.all(
      Array.from({ length: 5 }, () => verifyAndCredit(db, verifier, "bob", request)),
    );
    assert.ok(results.every((r) => r.status === "credited"));
    assert.equal(results.filter((r) => r.status === "credited" && !r.replay).length, 1);
    assert.equal((await wallet("bob")).gems, 50);
  });

  it("bundles grant coins, gems and items", async () => {
    await verifyAndCredit(db, verifier, "carol", {
      transactionId: "t4",
      signedTransaction: signed("carol", "t4", { productId: STARTER }),
    });
    const w = await wallet("carol");
    assert.equal(w.coins, 10000);
    assert.equal(w.gems, 60);
    const ledger = await db.doc("users/carol/ledger/purchase:t4").get();
    assert.deepEqual(ledger.data()?.items, ["skin.sunset"]);
  });

  for (const [name, overrides, claimed] of [
    ["wrong app", { bundleId: "com.other.app" }, "r1"],
    ["not a consumable", { type: "Non-Consumable" }, "r2"],
    ["unknown product", { productId: "com.allcomp.neontower.free.money" }, "r3"],
    ["revoked", { revocationDate: 1 }, "r4"],
    ["other account", { appAccountToken: accountTokenFor("mallory") }, "r5"],
    ["transaction id mismatch", {}, "claimed-other"],
  ] as const) {
    it(`rejects: ${name}`, async () => {
      const id = name === "transaction id mismatch" ? "r6" : claimed;
      const result = await verifyAndCredit(db, verifier, "alice", {
        transactionId: claimed,
        signedTransaction: signed("alice", id, overrides),
      });
      assert.deepEqual(result, { status: "rejected", reason: name });
      assert.equal((await wallet("alice")).gems, undefined);
    });
  }

  it("rejects an invalid signature; transient errors throw (retry later)", async () => {
    assert.deepEqual(
      await verifyAndCredit(db, verifier, "alice", {
        transactionId: "x",
        signedTransaction: "bad",
      }),
      { status: "rejected", reason: "invalid signature" },
    );
    await assert.rejects(
      verifyAndCredit(db, verifier, "alice", {
        transactionId: "x",
        signedTransaction: "network",
      }),
    );
  });

  it("a transaction credited to one account cannot be claimed by another", async () => {
    await verifyAndCredit(db, verifier, "alice", {
      transactionId: "t5",
      signedTransaction: signed("alice", "t5"),
    });
    // Even with a transaction carrying bob's token (forged ids), the stored
    // owner wins.
    const result = await verifyAndCredit(db, verifier, "bob", {
      transactionId: "t5",
      signedTransaction: signed("bob", "t5"),
    });
    assert.deepEqual(result, {
      status: "rejected",
      reason: "transaction of another account",
    });
    assert.equal((await wallet("bob")).gems, undefined);
  });

  it("lists only the caller's credited purchases", async () => {
    for (const [uid, id] of [["dave", "l1"], ["dave", "l2"], ["erin", "l3"]]) {
      await verifyAndCredit(db, verifier, uid, {
        transactionId: id,
        signedTransaction: signed(uid, id),
      });
    }
    const list = await creditedPurchases(db, "dave");
    assert.deepEqual(list.map((g) => g.transactionId).sort(), ["l1", "l2"]);
  });

  it("refunds reverse once; replays after a refund are rejected", async () => {
    const request = { transactionId: "t6", signedTransaction: signed("frank", "t6") };
    await verifyAndCredit(db, verifier, "frank", request);
    assert.equal(await reverseTransaction(db, "t6", "REFUND"), "reversed");
    assert.equal(await reverseTransaction(db, "t6", "REFUND"), "already");
    assert.equal(await reverseTransaction(db, "nope", "REFUND"), "unknown");
    assert.equal((await wallet("frank")).gems, 0);
    const refund = await db.doc("users/frank/ledger/refund:t6").get();
    assert.equal(refund.data()?.gemsDelta, -50);
    assert.deepEqual(await verifyAndCredit(db, verifier, "frank", request), {
      status: "rejected",
      reason: "transaction reversed",
    });
    assert.deepEqual(await creditedPurchases(db, "frank"), []);
  });
});
