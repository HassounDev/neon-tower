/**
 * Account deletion against the Firestore emulator, with a fake sign-in
 * directory and a fake Apple. Run: npm run test:emulator
 */
import { strict as assert } from "node:assert";
import { after, before, beforeEach, describe, it } from "node:test";

import { deleteApp, initializeApp } from "firebase-admin/app";
import { Firestore, getFirestore } from "firebase-admin/firestore";

import { AccountDirectory, deleteAccount } from "../src/account";
import { creditedPurchases, reverseTransaction } from "../src/purchases";

// Its own project: test files run at the same time and clear their data.
const PROJECT = "demo-neon-tower-account";

class FakeDirectory implements AccountDirectory {
  readonly deleted: string[] = [];
  failDelete = false;

  constructor(private readonly linked: boolean | null) {}

  async isAppleLinked(): Promise<boolean | null> {
    return this.linked;
  }

  async delete(uid: string): Promise<void> {
    if (this.failDelete) throw new Error("directory down");
    this.deleted.push(uid);
  }
}

describe("deleteAccount (Firestore emulator)", () => {
  const app = initializeApp({ projectId: PROJECT }, "account-test");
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
    for (const uid of ["alice", "bob"]) {
      await db.doc(`users/${uid}`).set({ lastSeenAt: 1 });
      await db.doc(`users/${uid}/wallet/current`).set({ gems: 50 });
      await db.doc(`users/${uid}/ledger/purchase:${uid}1`).set({ gemsDelta: 50 });
      await db.doc(`iapTransactions/${uid}1`).set({
        uid,
        status: "credited",
        grant: { transactionId: `${uid}1`, productId: "p", coins: 0, gems: 50, items: [] },
      });
    }
  });

  const revoked: string[] = [];
  const revoke = async (code: string) => void revoked.push(code);
  const exists = async (path: string) => (await db.doc(path).get()).exists;

  it("guest: data gone, purchase record kept without identity, others untouched", async () => {
    const directory = new FakeDirectory(false);
    assert.deepEqual(await deleteAccount(db, directory, "alice", { revoke }), {
      status: "deleted",
      appleAccess: "none",
    });
    assert.equal(await exists("users/alice"), false);
    assert.equal(await exists("users/alice/wallet/current"), false);
    assert.equal(await exists("users/alice/ledger/purchase:alice1"), false);
    const record = (await db.doc("iapTransactions/alice1").get()).data();
    assert.equal(record?.uid, null);
    assert.equal(record?.status, "credited");
    assert.deepEqual(await creditedPurchases(db, "alice"), []);
    assert.deepEqual(directory.deleted, ["alice"]);
    assert.equal(await exists("users/bob/wallet/current"), true);
    assert.equal((await creditedPurchases(db, "bob")).length, 1);
  });

  it("Apple account: needs a fresh Apple sign-in, then revokes", async () => {
    const directory = new FakeDirectory(true);
    assert.deepEqual(await deleteAccount(db, directory, "alice", { revoke }), {
      status: "apple-sign-in-required",
    });
    assert.equal(await exists("users/alice"), true);
    assert.deepEqual(directory.deleted, []);
    const result = await deleteAccount(db, directory, "alice", {
      authorizationCode: "c1",
      revoke,
    });
    assert.deepEqual(result, { status: "deleted", appleAccess: "revoked" });
    assert.deepEqual(revoked, ["c1"]);
  });

  it("a failed revocation still deletes, and says so", async () => {
    const errors: unknown[] = [];
    const result = await deleteAccount(
      db,
      new FakeDirectory(true),
      "alice",
      { authorizationCode: "c", revoke: () => Promise.reject(new Error("Apple down")) },
      (e) => errors.push(e),
    );
    assert.deepEqual(result, { status: "deleted", appleAccess: "not-revoked" });
    assert.equal(errors.length, 1);
    assert.equal(await exists("users/alice"), false);
  });

  it("can be repeated after a failure and after success", async () => {
    const directory = new FakeDirectory(false);
    directory.failDelete = true;
    await assert.rejects(deleteAccount(db, directory, "alice", { revoke }));
    directory.failDelete = false;
    assert.equal((await deleteAccount(db, directory, "alice", { revoke })).status, "deleted");
    const gone = await deleteAccount(db, new FakeDirectory(null), "alice", { revoke });
    assert.equal(gone.status, "deleted");
  });

  it("a refund after deletion marks the record and recreates nothing", async () => {
    await deleteAccount(db, new FakeDirectory(false), "alice", { revoke });
    assert.equal(await reverseTransaction(db, "alice1", "REFUND"), "reversed");
    assert.equal((await db.doc("iapTransactions/alice1").get()).data()?.status, "reversed");
    assert.equal((await db.collection("users").get()).size, 1);
    assert.equal((await db.collectionGroup("ledger").get()).size, 1);
  });
});
