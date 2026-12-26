/** Progress sync against the Firestore emulator. Run: npm run test:emulator */
import { strict as assert } from "node:assert";
import { after, before, beforeEach, describe, it } from "node:test";

import { deleteApp, initializeApp } from "firebase-admin/app";
import { Firestore, getFirestore } from "firebase-admin/firestore";

import { deleteAccount } from "../src/account";
import { completeMerge, prepareMerge } from "../src/account_merge";
import { Snapshot, syncProgress } from "../src/progress";

// Its own project: test files run at the same time and clear their data.
const PROJECT = "demo-neon-tower-progress";
const A = "a".repeat(32);
const B = "b".repeat(32);

describe("syncProgress (Firestore emulator)", () => {
  const app = initializeApp({ projectId: PROJECT }, "progress-test");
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

  const send = (uid: string, device: string, runs: number, s: Partial<Snapshot> = {}) =>
    syncProgress(db, uid, {
      device, levels: {}, infinityBest: 0, equippedSkin: "skin.neon", skinChanged: false, daily: null,
      stats: { runs, blocks: runs, perfects: 0, bestCombo: runs, playTimeMs: 0 }, ...s,
    });
  const doc = (uid: string) => db.doc(`users/${uid}/progress/current`).get();
  const directory = { isAppleLinked: async () => false, delete: async () => {} };

  it("two phones see each other's progress, repeated calls change nothing", async () => {
    await send("alice", A, 5, { levels: { "w1-l01": 3 }, infinityBest: 30 });
    const b = await send("alice", B, 2, { levels: { "w1-l01": 1, "w1-l02": 2 } });
    assert.deepEqual(b.levels, { "w1-l01": 3, "w1-l02": 2 });
    assert.equal(b.infinityBest, 30);
    assert.equal(b.otherStats.runs, 5);
    const before = (await doc("alice")).updateTime;
    assert.deepEqual(await send("alice", B, 2), b);
    assert.ok((await doc("alice")).updateTime!.isEqual(before!), "nothing written");
    assert.equal((await send("alice", A, 5)).otherStats.runs, 2);
  });

  it("at the same time: nothing lost", async () => {
    await Promise.all([
      send("alice", A, 5, { levels: { "w1-l01": 1 } }),
      send("alice", B, 2, { infinityBest: 9 }),
    ]);
    const all = await send("alice", "c".repeat(32), 0);
    assert.deepEqual([all.otherStats.runs, all.levels, all.infinityBest], [7, { "w1-l01": 1 }, 9]);
  });

  it("a merge combines both progresses; the phone's next sync adds nothing twice", async () => {
    await send("apple", A, 5, { levels: { "w1-l01": 3 }, equippedSkin: "skin.ice" });
    await send("guest", B, 2, { levels: { "w1-l01": 1, "w1-l02": 1 }, equippedSkin: "skin.gold" });
    await completeMerge(db, directory, "apple", (await prepareMerge(db, "guest"))!);
    const b = await send("apple", B, 2);
    assert.deepEqual(b.levels, { "w1-l01": 3, "w1-l02": 1 });
    assert.equal(b.equippedSkin, "skin.ice");
    assert.equal(b.otherStats.runs, 5);
    assert.equal((await doc("guest")).exists, false);
    await assert.rejects(send("guest", B, 3), "the merged guest gets nothing");
  });

  it("a guest without progress changes nothing; deletion removes it", async () => {
    await send("apple", A, 5);
    await completeMerge(db, directory, "apple", (await prepareMerge(db, "guest"))!);
    assert.equal((await send("apple", B, 0)).otherStats.runs, 5);
    await deleteAccount(db, directory, "apple", { revoke: async () => {} });
    assert.equal((await doc("apple")).exists, false);
  });
});
