/** What the server accepts from the app, no emulator needed. */
import { strict as assert } from "node:assert";
import { describe, it } from "node:test";

import { Wallet } from "../src/ledger";
import { ClientLine, holdReason, judge, parseLine } from "../src/ledger_rules";

const now = new Date("2026-12-26T12:00:00Z");
const daysAgo = (n: number) => new Date(now.getTime() - n * 86_400_000);
const context = { now, accountCreatedAt: daysAgo(10) };
const wallet = (w: Partial<Wallet> = {}): Wallet => ({
  coins: 0, gems: 0, revision: 0, runCoins: 0, dailyGems: 0, ...w,
});
const line = (
  id: string, kind: string, coinsDelta: number, gemsDelta = 0, sourceRef = "x",
): ClientLine => ({ id, kind, coinsDelta, gemsDelta, sourceRef, createdAt: now.getTime() });
const rich = wallet({ coins: 100_000, gems: 1000 });

describe("holdReason", () => {
  const accepted: ClientLine[] = [
    line("run:ab12", "reward", 42, 0, "infinity"),
    line("run:ab12", "reward", 42, 0, "w3-l10"),
    line("level:w1-l01:first", "reward", 50),
    line("level:w3-l10:first", "reward", 150),
    line("level:w2-l05:star2", "reward", 25),
    line("level:w2-l05:3stars", "reward", 0, 2),
    line("milestone:infinity:50", "milestone", 500, 5),
    line("milestone:stars:90", "milestone", 2000, 20),
    line("daily:2026-12-26", "daily", 100, 0, "day1"),
    line("daily:2026-12-25", "daily", 0, 5, "day7"),
    line("exchange:ab", "exchange", 1000, -10),
    line("spend:ab", "spend", -1200, 0, "second-chance"),
    line("spend:ab", "spend", 0, -12, "second-chance"),
    line("item:skin.gold", "spend", -8000),
    line("item:skin.void", "spend", 0, -150),
  ];
  for (const l of accepted) {
    it(`accepts ${l.id} ${l.coinsDelta}/${l.gemsDelta} ${l.sourceRef}`, () =>
      assert.equal(holdReason(l, rich, context), null));
  }

  const refused: [string, ClientLine][] = [
    ["unknown", line("purchase:t1", "purchase", 0, 50)],
    ["unknown", line("refund:t1", "refund", 0, 50)],
    ["unknown", line("adjustment:x", "adjustment", 100)],
    ["unknown", line("run:ab", "reward", 10, 5, "infinity")],
    ["unknown", line("run:ab", "reward", -10, 0, "infinity")],
    ["unknown", line("run:ab", "reward", 10, 0, "w9-l01")],
    ["run cap", line("run:ab", "reward", 3001, 0, "infinity")],
    ["unknown", line("level:w1-l11:first", "reward", 50)],
    ["unknown", line("level:w1-l00:first", "reward", 50)],
    ["unknown", line("level:w1-l01:first", "reward", 51)],
    ["unknown", line("level:w1-l01:first", "milestone", 50)],
    ["unknown", line("level:w1-l01:star4", "reward", 25)],
    ["unknown", line("level:w1-l01:first:again", "reward", 50)],
    ["unknown", line("milestone:infinity:51", "milestone", 500, 5)],
    ["unknown", line("daily:2026-12-26", "daily", 0, 5, "day1")],
    ["date", line("daily:2026-12-28", "daily", 100, 0, "day1")],
    ["date", line("daily:2026-02-30", "daily", 100, 0, "day1")],
    ["date", line("daily:2026-11-01", "daily", 100, 0, "day1")],
    ["unknown", line("exchange:ab", "exchange", 1001, -10)],
    ["unknown", line("exchange:ab", "exchange", 500, -5)],
    ["unknown", line("exchange:ab", "exchange", -1000, 10)],
    ["unknown", line("spend:ab", "spend", -1, 0, "second-chance")],
    ["unknown", line("spend:ab", "spend", -300, 0, "other")],
    ["unknown", line("item:skin.gold", "spend", -1)],
    ["unknown", line("item:constructor", "spend", 0)],
  ];
  for (const [reason, l] of refused) {
    it(`holds ${l.id} ${l.coinsDelta}/${l.gemsDelta} ${l.sourceRef}: ${reason}`, () =>
      assert.equal(holdReason(l, rich, context), reason));
  }

  it("spending never goes below zero", () => {
    const poor = wallet({ coins: 299, gems: 9 });
    assert.equal(holdReason(line("spend:a", "spend", -300, 0, "second-chance"), poor, context), "funds");
    assert.equal(holdReason(line("exchange:a", "exchange", 1000, -10), poor, context), "funds");
  });

  it("caps grow with the age of the account: held lines pass later", () => {
    const run = line("run:ab", "reward", 100, 0, "infinity");
    const full = wallet({ runCoins: 65_000 }); // (10 + 3 days) × 5,000
    assert.equal(holdReason(run, full, context), "daily cap");
    assert.equal(holdReason(run, full, { now, accountCreatedAt: daysAgo(11) }), null);
    const gems = line("daily:2026-12-26", "daily", 0, 5, "day7");
    assert.equal(holdReason(gems, wallet({ dailyGems: 5 }), context), "daily cap");
    assert.equal(holdReason(gems, wallet({ dailyGems: 5 }), { now, accountCreatedAt: daysAgo(12) }), null);
  });
});

describe("judge", () => {
  it("earns then spends in order; one held line doesn't block the others", () => {
    const { accepted, held } = judge(
      [
        line("item:skin.sunset", "spend", -2000),
        line("milestone:infinity:200", "milestone", 2000, 20),
        line("bogus:1", "reward", 5),
        line("exchange:a", "exchange", 1000, -10),
        line("item:skin.ice", "spend", -3000),
      ],
      wallet(),
      context,
    );
    assert.deepEqual(accepted.map((l) => l.id), ["milestone:infinity:200", "exchange:a", "item:skin.ice"]);
    assert.deepEqual(held, { "item:skin.sunset": "funds", "bogus:1": "unknown" });
  });
});

describe("parseLine", () => {
  it("keeps a good line and refuses bad shapes", () => {
    const good = line("run:ab", "reward", 1, 0, "infinity");
    assert.deepEqual(parseLine({ ...good, extra: 1 }), good);
    for (const bad of [
      null, "x", {}, { ...good, id: "a/b:c" }, { ...good, id: "run:../x" }, { ...good, id: "noprefix" },
      { ...good, coinsDelta: 1.5 }, { ...good, coinsDelta: "1" }, { ...good, gemsDelta: 1e9 },
      { ...good, sourceRef: "" }, { ...good, createdAt: null },
    ]) {
      assert.equal(parseLine(bad), null, JSON.stringify(bad));
    }
  });
});
