/** Pure checks, no emulator needed. */
import { strict as assert } from "node:assert";
import { X509Certificate } from "node:crypto";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { describe, it } from "node:test";

import { BUNDLE_ID, grantFor, productIds } from "../src/catalog";
import { AppleTransactionVerifier } from "../src/apple_verifier";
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

describe("Apple root certificates", () => {
  const dir = join(__dirname, "..", "..", "certs");
  const expected: Record<string, string> = {
    "AppleIncRootCertificate.cer":
      "B0:B1:73:0E:CB:C7:FF:45:05:14:2C:49:F1:29:5E:6E:DA:6B:CA:ED:7E:2C:68:C5:BE:91:B5:A1:10:01:F0:24",
    "AppleRootCA-G2.cer":
      "C2:B9:B0:42:DD:57:83:0E:7D:11:7D:AC:55:AC:8A:E1:94:07:D3:8E:41:D8:8F:32:15:BC:3A:89:04:44:A0:50",
    "AppleRootCA-G3.cer":
      "63:34:3A:BF:B8:9A:6A:03:EB:B5:7E:9B:3F:5F:A7:BE:7C:4F:5C:75:6F:30:17:B3:A8:C4:88:C3:65:3E:91:79",
  };

  for (const [file, fingerprint] of Object.entries(expected)) {
    it(`${file} is Apple's self-signed root`, () => {
      const cert = new X509Certificate(readFileSync(join(dir, file)));
      assert.equal(cert.fingerprint256, fingerprint);
      assert.match(cert.subject, /O=Apple Inc\./);
      assert.equal(cert.subject, cert.issuer);
      assert.ok(cert.verify(cert.publicKey), "self-signature valid");
    });
  }

  it("the production verifier can be built from them", () => {
    const verifier = new AppleTransactionVerifier({
      rootCertificates: Object.keys(expected).map((f) => readFileSync(join(dir, f))),
      bundleId: "com.allcomp.neontower",
      appAppleId: 6843640434,
    });
    assert.ok(verifier);
  });
});
