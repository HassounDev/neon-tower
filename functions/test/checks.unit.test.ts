/** Pure checks, no emulator needed. */
import { strict as assert } from "node:assert";
import { describe, it } from "node:test";

import { BUNDLE_ID, grantFor, productIds } from "../src/catalog";
import { accountTokenFor, check } from "../src/purchases";
import { VerifiedTransaction } from "../src/verifier";

const tx = (overrides: Partial<VerifiedTransaction> = {}): VerifiedTransaction => ({
  transactionId: "t1",
  originalTransactionId: "t1",
  productId: "com.allcomp.neontower.gems.small",
  bundleId: BUNDLE_ID,
  type: "Consumable",
  appAccountToken: accountTokenFor("alice"),
  environment: "Sandbox",
  ...overrides,
});

describe("account token", () => {
  it("is a stable UUID v5 per uid", () => {
    assert.match(
      accountTokenFor("alice"),
      /^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/,
    );
    assert.equal(accountTokenFor("alice"), accountTokenFor("alice"));
    assert.notEqual(accountTokenFor("alice"), accountTokenFor("bob"));
  });
});

describe("check", () => {
  it("accepts a valid consumable of this app for its owner", () => {
    assert.equal(check(tx(), "alice", "t1"), null);
  });

  for (const [reason, overrides, uid, claimed] of [
    ["transaction id mismatch", {}, "alice", "t2"],
    ["wrong app", { bundleId: "com.other" }, "alice", "t1"],
    ["not a consumable", { type: "Auto-Renewable Subscription" }, "alice", "t1"],
    ["unknown product", { productId: "x" }, "alice", "t1"],
    ["revoked", { revocationDate: 123 }, "alice", "t1"],
    ["other account", {}, "bob", "t1"],
    ["other account", { appAccountToken: undefined }, "alice", "t1"],
  ] as const) {
    it(`rejects: ${reason}`, () => {
      assert.equal(check(tx(overrides), uid, claimed), reason);
    });
  }
});

describe("catalog", () => {
  it("every product grants something, nothing negative", () => {
    assert.ok(productIds().length > 0);
    for (const id of productIds()) {
      const g = grantFor(id)!;
      assert.ok(id.startsWith(`${BUNDLE_ID}.`), id);
      assert.ok(g.coins >= 0 && g.gems >= 0 && g.coins + g.gems > 0, id);
    }
    assert.equal(grantFor("toString"), undefined, "no prototype lookups");
  });
});
