/** Sign in with Apple revocation with a fake Apple, no emulator needed. */
import { strict as assert } from "node:assert";
import { generateKeyPairSync, verify } from "node:crypto";
import { describe, it } from "node:test";

import { clientSecret, revokeAppleAccess } from "../src/apple_revocation";
import { BUNDLE_ID } from "../src/catalog";

const pair = generateKeyPairSync("ec", { namedCurve: "P-256" });
const key = {
  teamId: "TEAM",
  keyId: "KEY",
  privateKey: pair.privateKey.export({ type: "pkcs8", format: "pem" }) as string,
};

/** Fake Apple: records the calls, answers with [statuses] in order. */
const fakeApple = (statuses: number[], body: object = { refresh_token: "r1" }) => {
  const calls: { url: string; fields: Record<string, string> }[] = [];
  const request = (async (url: string, init: { body: URLSearchParams }) => {
    calls.push({ url, fields: Object.fromEntries(init.body) });
    return new Response(JSON.stringify(body), { status: statuses.shift() ?? 200 });
  }) as unknown as typeof fetch;
  return { calls, request };
};

describe("clientSecret", () => {
  it("is an ES256 token for this app, valid 5 minutes", () => {
    const [header, claims, signature] = clientSecret(key, new Date(1000_000)).split(".");
    const decode = (part: string) =>
      JSON.parse(Buffer.from(part, "base64url").toString()) as unknown;
    assert.deepEqual(decode(header), { alg: "ES256", kid: "KEY" });
    assert.deepEqual(decode(claims), {
      iss: "TEAM",
      iat: 1000,
      exp: 1300,
      aud: "https://appleid.apple.com",
      sub: BUNDLE_ID,
    });
    assert.ok(
      verify(
        "sha256",
        Buffer.from(`${header}.${claims}`),
        { key: pair.publicKey, dsaEncoding: "ieee-p1363" },
        Buffer.from(signature, "base64url"),
      ),
    );
  });
});

describe("revokeAppleAccess", () => {
  it("exchanges the code, then revokes the refresh token", async () => {
    const apple = fakeApple([200, 200]);
    await revokeAppleAccess(key, "code1", apple.request);
    assert.deepEqual(
      apple.calls.map((c) => c.url),
      ["https://appleid.apple.com/auth/token", "https://appleid.apple.com/auth/revoke"],
    );
    assert.equal(apple.calls[0].fields.code, "code1");
    assert.equal(apple.calls[0].fields.client_id, BUNDLE_ID);
    assert.equal(apple.calls[1].fields.token, "r1");
  });

  it("throws when Apple refuses, without leaking the code", async () => {
    for (const statuses of [[400], [200, 500]]) {
      await assert.rejects(
        revokeAppleAccess(key, "secret-code", fakeApple(statuses).request),
        (e: Error) => /HTTP/.test(e.message) && !e.message.includes("secret-code"),
      );
    }
    await assert.rejects(revokeAppleAccess(key, "c", fakeApple([200], {}).request));
  });
});
