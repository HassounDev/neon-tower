/** Purchases of merged guests, no emulator needed. */
import { strict as assert } from "node:assert";
import { describe, it } from "node:test";

import { BUNDLE_ID } from "../src/catalog";
import { accountTokenFor, check } from "../src/purchases";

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
