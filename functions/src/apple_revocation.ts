import { createPrivateKey, sign } from "node:crypto";

import { BUNDLE_ID } from "./catalog";

/** Sign in with Apple key (docs/PHASE4_PLAN.md, P4-D5). */
export interface AppleKey {
  teamId: string;
  keyId: string;
  /** Content of the .p8 file. */
  privateKey: string;
}

const APPLE = "https://appleid.apple.com";

const base64url = (value: object): string =>
  Buffer.from(JSON.stringify(value)).toString("base64url");

/** The short-lived ES256 token that authenticates this server to Apple. */
export function clientSecret(key: AppleKey, now: Date = new Date()): string {
  const issuedAt = Math.floor(now.getTime() / 1000);
  const content = [
    base64url({ alg: "ES256", kid: key.keyId }),
    base64url({
      iss: key.teamId,
      iat: issuedAt,
      exp: issuedAt + 300,
      aud: APPLE,
      sub: BUNDLE_ID,
    }),
  ].join(".");
  const signature = sign("sha256", Buffer.from(content), {
    key: createPrivateKey(key.privateKey),
    dsaEncoding: "ieee-p1363",
  });
  return `${content}.${signature.toString("base64url")}`;
}

/**
 * Revokes the player's Sign in with Apple tokens. [authorizationCode] comes
 * from a fresh Apple sign-in in the app (single use, valid 5 minutes).
 * Throws when Apple refuses or cannot be reached; errors never contain the
 * code, a token or the key.
 */
export async function revokeAppleAccess(
  key: AppleKey,
  authorizationCode: string,
  request: typeof fetch = fetch,
): Promise<void> {
  const secret = clientSecret(key);
  const post = async (path: string, fields: Record<string, string>) => {
    const response = await request(`${APPLE}${path}`, {
      method: "POST",
      body: new URLSearchParams({
        client_id: BUNDLE_ID,
        client_secret: secret,
        ...fields,
      }),
      signal: AbortSignal.timeout(8000),
    });
    if (!response.ok) throw new Error(`Apple ${path}: HTTP ${response.status}`);
    return response;
  };

  const tokens = (await (
    await post("/auth/token", {
      grant_type: "authorization_code",
      code: authorizationCode,
    })
  ).json()) as { refresh_token?: unknown };
  if (typeof tokens.refresh_token !== "string") {
    throw new Error("Apple /auth/token: no refresh token");
  }
  await post("/auth/revoke", {
    token: tokens.refresh_token,
    token_type_hint: "refresh_token",
  });
}
