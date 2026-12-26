/** Pure merge rules, no emulator needed. */
import { strict as assert } from "node:assert";
import { describe, it } from "node:test";

import { planLedgerMerge } from "../src/account_merge";
import { BUNDLE_ID } from "../src/catalog";
import { accountTokenFor, check } from "../src/purchases";

const line = (id: string, coinsDelta: number, gemsDelta = 0) => ({ id, coinsDelta, gemsDelta });

describe("planLedgerMerge", () => {
  it("moves the union; a line on both sides counts once", () => {
    const plan = planLedgerMerge(
      [line("level:w1-l01:first", 50), line("run:a", 7), line("purchase:t1", 0, 50), line("spend:b", -5)],
      new Set(["level:w1-l01:first", "run:z"]),
    );
    assert.deepEqual(plan.moved.map((l) => l.id), ["run:a", "purchase:t1", "spend:b"]);
    assert.equal(plan.coins, 2);
    assert.equal(plan.gems, 50);
  });

  it("an empty guest changes nothing", () => {
    assert.deepEqual(planLedgerMerge([], new Set(["run:z"])), { moved: [], coins: 0, gems: 0 });
  });
});

describe("check with merged guests", () => {
  const tx = {
    transactionId: "t1",
    originalTransactionId: "t1",
    productId: `${BUNDLE_ID}.gems.small`,
    bundleId: BUNDLE_ID,
    type: "Consumable",
    appAccountToken: accountTokenFor("guest"),
    environment: "Sandbox",
  };

  it("accepts a purchase started by a guest merged into the account only", () => {
    assert.equal(check(tx, "apple", "t1", ["guest"]), null);
    assert.equal(check(tx, "apple", "t1", ["someone"]), "other account");
    assert.equal(check(tx, "apple", "t1"), "other account");
  });
});
