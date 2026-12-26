/**
 * Guest → Apple account merge against the Firestore emulator.
 * Run: npm run test:emulator
 */
import { strict as assert } from "node:assert";
import { after, before, beforeEach, describe, it } from "node:test";

import { deleteApp, initializeApp } from "firebase-admin/app";
import { Firestore, getFirestore } from "firebase-admin/firestore";

import { AccountDirectory, deleteAccount } from "../src/account";
import { TICKET_LIFETIME_MS, completeMerge, prepareMerge } from "../src/account_merge";
import {
  accountTokenFor,
  creditedPurchases,
  reverseTransaction,
  verifyAndCredit,
} from "../src/purchases";
import { TransactionVerifier, VerifiedNotification, VerifiedTransaction } from "../src/verifier";

// Its own project: test files run at the same time and clear their data.
const PROJECT = "demo-neon-tower-merge";
const GEMS = "com.allcomp.neontower.gems.small";

class FakeDirectory implements AccountDirectory {
  readonly deleted: string[] = [];
  readonly linked = new Set(["apple", "other-apple"]);
  failDelete = false;

  async isAppleLinked(uid: string): Promise<boolean | null> {
    return this.deleted.includes(uid) ? null : this.linked.has(uid);
  }

  async delete(uid: string): Promise<void> {
    if (this.failDelete) throw new Error("directory down");
    this.deleted.push(uid);
  }
}

const verifier: TransactionVerifier = {
  verifyTransaction: async (signed) => JSON.parse(signed) as VerifiedTransaction,
  verifyNotification: async (): Promise<VerifiedNotification> => {
    throw new Error("unused");
  },
};

describe("account merge (Firestore emulator)", () => {
  const app = initializeApp({ projectId: PROJECT }, "merge-test");
  let db: Firestore;
  let directory: FakeDirectory;

  before(() => {
    assert.ok(process.env.FIRESTORE_EMULATOR_HOST, "run through `npm run test:emulator`");
    db = getFirestore(app);
  });
  after(() => deleteApp(app));
  beforeEach(async () => {
    directory = new FakeDirectory();
    await fetch(
      `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`,
      { method: "DELETE" },
    );
  });

  /** A purchase made by [owner], sent to the server by [caller]. */
  const buy = (caller: string, id: string, owner = caller) =>
    verifyAndCredit(db, verifier, caller, {
      transactionId: id,
      signedTransaction: JSON.stringify({
        transactionId: id,
        originalTransactionId: id,
        productId: GEMS,
        bundleId: "com.allcomp.neontower",
        type: "Consumable",
        appAccountToken: accountTokenFor(owner),
        environment: "Sandbox",
      } satisfies VerifiedTransaction),
    });
  const gems = async (uid: string) =>
    (await db.doc(`users/${uid}/wallet/current`).get()).data()?.gems;
  const exists = async (path: string) => (await db.doc(path).get()).exists;
  const ticketOf = async (uid: string) => (await prepareMerge(db, uid))!;

  it("moves purchases, ledger and wallet once, then deletes the guest", async () => {
    await buy("apple", "a1");
    await buy("guest", "g1");
    const ticket = await ticketOf("guest");
    for (let i = 0; i < 2; i++) {
      assert.deepEqual(await completeMerge(db, directory, "apple", ticket), { status: "merged" });
    }
    assert.equal(await gems("apple"), 100);
    assert.deepEqual(
      (await creditedPurchases(db, "apple")).map((g) => g.transactionId).sort(),
      ["a1", "g1"],
    );
    assert.equal(await exists("users/apple/ledger/purchase:g1"), true);
    assert.equal(await exists("users/guest"), false);
    assert.equal(await exists("users/guest/ledger/purchase:g1"), false);
    assert.ok(directory.deleted.includes("guest"));
  });

  it("a one-time reward both accounts have counts once", async () => {
    for (const uid of ["apple", "guest"]) {
      await db.doc(`users/${uid}/ledger/level:w1-l01:first`).set({ coinsDelta: 50, gemsDelta: 0 });
      await db.doc(`users/${uid}/wallet/current`).set({ coins: 50, gems: 0 });
    }
    await db.doc("users/guest/ledger/run:x").set({ coinsDelta: 7, gemsDelta: 0 });
    await completeMerge(db, directory, "apple", await ticketOf("guest"));
    assert.equal((await db.doc("users/apple/wallet/current").get()).data()?.coins, 57);
  });

  it("restores into an account without anything on the server", async () => {
    await completeMerge(db, directory, "apple", await ticketOf("guest"));
    assert.equal(await exists("users/apple"), true);
    assert.equal(await exists("users/apple/wallet/current"), false);
  });

  it("moves more lines than a batch holds", async () => {
    const writer = db.bulkWriter();
    for (let i = 0; i < 600; i++) {
      void writer.set(db.doc(`users/guest/ledger/run:${i}`), { coinsDelta: 1, gemsDelta: 0 });
    }
    await writer.close();
    await completeMerge(db, directory, "apple", await ticketOf("guest"));
    assert.equal((await db.doc("users/apple/wallet/current").get()).data()?.coins, 600);
  });

  it("concurrent calls merge once", async () => {
    await buy("guest", "g1");
    const ticket = await ticketOf("guest");
    await Promise.all([1, 2, 3].map(() => completeMerge(db, directory, "apple", ticket)));
    assert.equal(await gems("apple"), 50);
  });

  it("an interrupted clean-up is finished by the retry, nothing added twice", async () => {
    await buy("guest", "g1");
    const ticket = await ticketOf("guest");
    directory.failDelete = true;
    await assert.rejects(completeMerge(db, directory, "apple", ticket));
    directory.failDelete = false;
    assert.deepEqual(await completeMerge(db, directory, "apple", ticket), { status: "merged" });
    assert.equal(await gems("apple"), 50);
    assert.deepEqual(directory.deleted, ["guest"]);
  });

  it("refuses wrong, replaced, expired, reused and foreign tickets", async () => {
    await buy("guest", "g1");
    const old = await ticketOf("guest");
    const ticket = await ticketOf("guest");
    const reason = async (uid: string, value: string, now?: () => Date) => {
      const r = await completeMerge(db, directory, uid, value, now);
      return r.status === "rejected" ? r.reason : r.status;
    };
    assert.equal(await reason("apple", "nonsense"), "bad ticket");
    assert.equal(await reason("apple", "a/b.c"), "bad ticket");
    assert.equal(await reason("apple", "guest.guess"), "unknown ticket");
    assert.equal(await reason("apple", "nobody.guess"), "unknown ticket");
    assert.equal(await reason("apple", old), "unknown ticket");
    assert.equal(await reason("guest", ticket), "same account");
    const late = () => new Date(Date.now() + TICKET_LIFETIME_MS + 60_000);
    assert.equal(await reason("apple", ticket, late), "ticket expired");
    directory.linked.add("guest");
    assert.equal(await reason("apple", ticket), "not a guest");
    directory.linked.delete("guest");
    assert.equal(await gems("guest"), 50, "untouched by the refusals");
    assert.equal(await reason("apple", ticket), "merged");
    assert.equal(await reason("other-apple", ticket), "ticket already used");
    assert.equal(await prepareMerge(db, "guest"), null);
  });

  it("a purchase the guest left unfinished is credited to the Apple account", async () => {
    await completeMerge(db, directory, "apple", await ticketOf("guest"));
    await assert.rejects(buy("guest", "late"), "the merged guest gets nothing");
    assert.equal((await buy("apple", "late", "guest")).status, "credited");
    assert.equal((await buy("other-apple", "late2", "guest")).status, "rejected");
    assert.equal(await gems("apple"), 50);
  });

  it("a refund after the merge reaches the Apple account", async () => {
    await buy("guest", "g1");
    await completeMerge(db, directory, "apple", await ticketOf("guest"));
    assert.equal(await reverseTransaction(db, "g1", "REFUND"), "reversed");
    assert.equal(await gems("apple"), 0);
  });

  it("deleting the Apple account removes the traces of its guests", async () => {
    await completeMerge(db, directory, "apple", await ticketOf("guest"));
    await ticketOf("bystander");
    await deleteAccount(db, directory, "apple", {
      authorizationCode: "c",
      revoke: async () => {},
    });
    assert.equal(await exists("accountMerges/guest"), false);
    assert.equal(await exists("accountMerges/bystander"), true);
  });
});
