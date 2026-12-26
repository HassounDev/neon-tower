/** Progress rules, no emulator needed. */
import { strict as assert } from "node:assert";
import { describe, it } from "node:test";

import {
  Progress, Snapshot, Stats, emptyProgress, levelOrder, mergeDaily, mergeProgress, othersOf,
  parseSnapshot, withSnapshot,
} from "../src/progress";

const now = new Date("2026-12-26T12:00:00Z");
const A = "a".repeat(32);
const B = "b".repeat(32);
const stats = (runs: number, bestCombo = 0): Stats => ({
  runs, blocks: runs * 10, perfects: runs, bestCombo, playTimeMs: runs * 1000,
});
const snapshot = (s: Partial<Snapshot> = {}): Snapshot => ({
  device: A, levels: {}, infinityBest: 0, stats: stats(0), equippedSkin: "skin.neon",
  skinChanged: false, daily: null, ...s,
});
const progress = (p: Partial<Progress> = {}): Progress => ({ ...emptyProgress(), ...p });

describe("mergeProgress", () => {
  it("keeps the best of each side, in any order", () => {
    const a = progress({
      levels: { "w1-l01": 3, "w1-l02": 1 }, infinityBest: 40, stats: { [A]: stats(5, 4) },
    });
    const b = progress({
      levels: { "w1-l01": 1, "w1-l02": 2, "w1-l03": 1 }, infinityBest: 70, stats: { [B]: stats(2, 9) },
    });
    const merged = mergeProgress(a, b);
    assert.deepEqual(merged.levels, { "w1-l01": 3, "w1-l02": 2, "w1-l03": 1 });
    assert.equal(merged.infinityBest, 70);
    assert.deepEqual(mergeProgress(b, a), merged);
    assert.deepEqual(mergeProgress(merged, b), merged, "repeating changes nothing");
    assert.deepEqual(othersOf(merged, "none"), stats(7, 9));
    assert.deepEqual(othersOf(merged, A), stats(2, 9));
  });

  it("ignores unknown levels and levels after a gap", () => {
    const merged = mergeProgress(
      progress(),
      progress({ levels: { "w1-l01": 1, "w1-l03": 3, "w9-l01": 3 } }),
    );
    assert.deepEqual(merged.levels, { "w1-l01": 1 });
    const all = Object.fromEntries(levelOrder.map((id) => [id, 3]));
    assert.equal(levelOrder.length, 30);
    assert.deepEqual(mergeProgress(progress(), progress({ levels: all })).levels, all);
  });

  it("the account's skin wins, the guest's fills a gap", () => {
    const ice = progress({ equippedSkin: "skin.ice" });
    const gold = progress({ equippedSkin: "skin.gold" });
    assert.equal(mergeProgress(ice, gold).equippedSkin, "skin.ice");
    assert.equal(mergeProgress(progress(), gold).equippedSkin, "skin.gold");
  });
});

describe("mergeDaily", () => {
  const d = (lastClaim: string, streak: number) => ({ lastClaim, streak });
  for (const [name, a, b, expected] of [
    ["latest claim", d("2026-12-20", 5), d("2026-12-26", 1), d("2026-12-26", 1)],
    ["streak continues over two iPhones", d("2026-12-25", 4), d("2026-12-26", 1), d("2026-12-26", 5)],
    ["new week after day 7", d("2026-12-25", 7), d("2026-12-26", 1), d("2026-12-26", 1)],
    ["same day: longest streak", d("2026-12-26", 1), d("2026-12-26", 5), d("2026-12-26", 5)],
    ["over a month end", d("2026-11-30", 2), d("2026-12-01", 1), d("2026-12-01", 3)],
    ["only one", null, d("2026-12-26", 2), d("2026-12-26", 2)],
    ["none", null, null, null],
  ] as const) {
    it(name, () => {
      assert.deepEqual(mergeDaily(a, b), expected);
      assert.deepEqual(mergeDaily(b, a), expected);
    });
  }
});

describe("withSnapshot", () => {
  it("skin: only a choice of the player replaces the account's", () => {
    const stored = progress({ equippedSkin: "skin.ice" });
    const send = (s: Partial<Snapshot>) => withSnapshot(stored, snapshot(s), now).equippedSkin;
    assert.equal(send({ equippedSkin: "skin.gold" }), "skin.ice");
    assert.equal(send({ equippedSkin: "skin.gold", skinChanged: true }), "skin.gold");
    assert.equal(send({ skinChanged: true }), "skin.neon");
    assert.equal(send({ equippedSkin: "skin.fake", skinChanged: true }), "skin.ice");
  });

  it("ignores an impossible score and a claim from the future", () => {
    const stored = progress({ infinityBest: 50, daily: { lastClaim: "2026-12-25", streak: 2 } });
    const next = withSnapshot(
      stored,
      snapshot({ infinityBest: 10_001, daily: { lastClaim: "2027-01-05", streak: 1 } }),
      now,
    );
    assert.equal(next.infinityBest, 50);
    assert.deepEqual(next.daily, stored.daily);
  });

  it("a device only raises its own counters", () => {
    const one = withSnapshot(progress(), snapshot({ stats: stats(5) }), now);
    const same = withSnapshot(one, snapshot({ stats: stats(5) }), now);
    assert.deepEqual(same, one);
    const lower = withSnapshot(one, snapshot({ stats: stats(1) }), now);
    assert.deepEqual(lower.stats[A], stats(5));
  });
});

describe("parseSnapshot", () => {
  it("keeps a good one and refuses bad shapes", () => {
    const good = snapshot({ levels: { "w1-l01": 2 }, daily: { lastClaim: "2026-12-26", streak: 1 } });
    assert.deepEqual(parseSnapshot({ ...good, extra: 1 }), good);
    assert.deepEqual(parseSnapshot(JSON.parse(JSON.stringify(good))), good);
    for (const bad of [
      null, "x", [], {}, { ...good, device: "x" }, { ...good, levels: [] },
      { ...good, levels: { "w1-l01": 4 } }, { ...good, infinityBest: -1 },
      { ...good, stats: { runs: 1 } }, { ...good, equippedSkin: 1 }, { ...good, skinChanged: null },
      { ...good, daily: { lastClaim: "2026-12-26", streak: 8 } },
    ]) {
      assert.equal(parseSnapshot(bad), null, JSON.stringify(bad));
    }
  });
});
