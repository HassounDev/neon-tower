/**
 * Firestore security rules (emulator): clients read only their own data and
 * can write nothing.
 */
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { after, before, describe, it } from "node:test";

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  RulesTestEnvironment,
} from "@firebase/rules-unit-testing";
import { doc, getDoc, setDoc, updateDoc } from "firebase/firestore";

describe("firestore.rules", () => {
  let env: RulesTestEnvironment;

  before(async () => {
    const [host, port] = process.env.FIRESTORE_EMULATOR_HOST!.split(":");
    env = await initializeTestEnvironment({
      projectId: "demo-neon-tower-rules",
      firestore: {
        rules: readFileSync(join(__dirname, "..", "..", "..", "firestore.rules"), "utf8"),
        host,
        port: Number(port),
      },
    });
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "users/alice"), { lastSeenAt: 1 });
      await setDoc(doc(db, "users/alice/wallet/current"), { coins: 1, gems: 1 });
      await setDoc(doc(db, "users/alice/ledger/purchase:t1"), { gemsDelta: 1 });
      await setDoc(doc(db, "iapTransactions/t1"), { uid: "alice" });
      await setDoc(doc(db, "accountMerges/alice"), { status: "open" });
    });
  });
  after(() => env.cleanup());

  it("owners read their profile, wallet and ledger", async () => {
    const db = env.authenticatedContext("alice").firestore();
    await assertSucceeds(getDoc(doc(db, "users/alice")));
    await assertSucceeds(getDoc(doc(db, "users/alice/wallet/current")));
    await assertSucceeds(getDoc(doc(db, "users/alice/ledger/purchase:t1")));
  });

  it("nobody reads someone else's data or the transactions", async () => {
    const bob = env.authenticatedContext("bob").firestore();
    const anon = env.unauthenticatedContext().firestore();
    for (const db of [bob, anon]) {
      await assertFails(getDoc(doc(db, "users/alice/wallet/current")));
      await assertFails(getDoc(doc(db, "users/alice/ledger/purchase:t1")));
    }
    await assertFails(getDoc(doc(env.authenticatedContext("alice").firestore(), "iapTransactions/t1")));
    await assertFails(getDoc(doc(env.authenticatedContext("alice").firestore(), "accountMerges/alice")));
  });

  it("clients cannot write balances, ledger lines or transactions", async () => {
    const db = env.authenticatedContext("alice").firestore();
    await assertFails(updateDoc(doc(db, "users/alice/wallet/current"), { gems: 999999 }));
    await assertFails(setDoc(doc(db, "users/alice/ledger/fake"), { gemsDelta: 999 }));
    await assertFails(setDoc(doc(db, "users/alice"), { lastSeenAt: 2 }));
    await assertFails(setDoc(doc(db, "iapTransactions/t9"), { uid: "alice" }));
    await assertFails(setDoc(doc(db, "accountMerges/alice"), { status: "merged", into: "alice" }));
    await assertFails(setDoc(doc(db, "anything/else"), { x: 1 }));
  });
});
