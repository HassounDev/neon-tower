# NEON TOWER — Phase 4 plan: Accounts, cloud sync & backend security

Status: **approved 2026-12-07** (P4-D1 – P4-D8, §9); step 4.1 in progress.
Phase 3 was accepted on 2026-12-07.

**Goal:** purchased currency and player progress stay accessible after a
reinstall or a device change, without weakening server-side guarantees.

**Priorities** (the owner's order):

1. Sign in with Apple.
2. Safe migration from anonymous accounts.
3. Cloud wallet sync.
4. Cloud progress sync.
5. App Check and backend security.

Missions and loyalty features come after them (P4-D8).

**Constraints that stay in force:**

- No production Firebase deployment and no production purchases without
  explicit approval.
- Flutter 3.38.10.
- iOS only.
- `feature/ads` stays separate.

---

## 0. Starting point

| Area | Today |
|---|---|
| Account | Firebase **anonymous** account, created at launch (`FirebaseAnonymousAuthService`). It is lost on reinstall. |
| Purchases | Server-credited. Firestore: `iapTransactions/{tx}` (uid, grant), `users/{uid}/ledger/purchase:{tx}`, `users/{uid}/wallet/current`. `appAccountToken = UUIDv5(uid)`. |
| Earned currency and spends | **Local only**: Drift ledger (deterministic ids for one-time rewards, random ids for runs, spends and exchanges). |
| Progress | **Local only** (SharedPreferences): level stars, Infinity best score, player stats, equipped skin, daily-reward state, settings. |
| Rules | The client can only *read* its own `users/{uid}/**`. Every write goes through Cloud Functions. |
| Packages | `firebase_auth` 7.0.1 links Apple natively (`linkWithProvider(AppleAuthProvider())`), so **no extra package** is needed. `firebase_app_check` **0.5.1** is compatible (firebase_core ^5.1.0, Flutter ≥ 3.27). |

**Risk today (R4):** an anonymous player who reinstalls loses everything,
including purchased Gems. The server still holds the purchase, but under a
uid that nobody can sign in to any more.

---

## 1. Sign in with Apple (step 4.1)

**Flow:**

- The app starts anonymous, as today; playing never requires an account.
- **Settings › Account** has a *Sign in with Apple* button. It calls
  `currentUser.linkWithProvider(AppleAuthProvider())`.
- **The uid does not change.** All server data and the purchase
  `appAccountToken` stay valid, so the common case needs no migration at all.
- The app asks to link (never blocks) at three moments:
  - right after the **first purchase** is credited;
  - after **10 completed levels**;
  - when the player opens the Account screen.
- The Account screen shows:
  - the status (Guest / Signed in with Apple, with the relay email if shared);
  - *Sign out*, only when signed in; it returns to a fresh anonymous account
    and clears the local cache after confirming. **It ships with step 4.4**
    (after wallet and progress sync): before that, clearing the device would
    lose data that is not yet in the cloud;
  - *Delete account* (step 4.6).

**Apple and Firebase setup** (needs the owner, §8):

- App ID `com.allcomp.neontower` gets the **Sign in with Apple** capability.
- `ios/Runner/Runner.entitlements` gets `com.apple.developer.applesignin`.
- The Codemagic provisioning profile is regenerated.
- The Apple provider is enabled in Firebase Auth (dev; prod later). A native
  iOS app needs no Service ID.

**Account deletion** (App Store Guideline 5.1.1(v): an app that lets users
create accounts must let them delete them in the app):

- A callable `deleteAccount` deletes `users/{uid}/**` and the Auth user.
- It anonymises `iapTransactions` (the uid is replaced by a deletion marker,
  and the transaction id is kept for refund handling).
- For Apple-linked accounts it **revokes the Apple token**. That revocation
  needs a **Sign in with Apple key (.p8)** stored in Secret Manager (P4-D5).

*Written 2026-12-25 (step 4.6), not deployed.* Offered to guests too. The
server revokes the Apple token, sets `uid: null` on the purchase records,
deletes `users/{uid}` and then the Auth user; every step can be repeated. If
Apple refuses the revocation, the account is still deleted and the app tells
the player how to remove the access in the iPhone's settings. The app clears
the iPhone only after the server confirmed, then starts a new guest.

Before the first deployment (dev), the owner:

1. creates a key with *Sign in with Apple* in the Apple Developer account
   (Keys), for the App ID `com.allcomp.neontower`, and downloads the `.p8`;
2. stores it, without opening it here:
   `firebase functions:secrets:set APPLE_SIGN_IN_KEY --project neon-tower-dev --data-file <path to the .p8>`;
3. gives the key ID and the team ID when `firebase deploy` asks for
   `APPLE_SIGN_IN_KEY_ID` and `APPLE_TEAM_ID` (identifiers, not secrets).

Deploying all functions fails until the secret exists. Until `deleteAccount`
is deployed, the button answers "could not be deleted, try again" and changes
nothing.

---

## 2. Safe migration from anonymous accounts (step 4.2)

| Case | What happens |
|---|---|
| A. Anonymous player links Apple for the first time | `linkWithProvider`: same uid, nothing to move. |
| B. Fresh install or new device: anonymous uid **N** (new, maybe some progress), the Apple ID is already linked to uid **E** | Linking fails with `credential-already-in-use`. The app (1) calls `prepareMerge` as **N**, and the server stores a one-time merge ticket (30 days, single use); (2) signs in with Apple as **E**; (3) calls `completeMerge(ticket)` as **E**. The server merges N into E (§3 rules) inside a transaction, then deletes N. |
| C. Reinstall of a signed-in player | Same as B. N is usually empty, so this is a restore. |
| D. Anonymous player who reinstalls **without ever linking** | Not recoverable automatically. Mitigated by the link prompts in §1. A support path (manual re-attribution from an Apple receipt) is documented for later, not built. |

**Merge rules** (idempotent, nothing lost, nothing duplicated):

- **Ledger:** union by entry id. One-time ids (`level:…`, `daily:…`,
  `milestone:…`, `purchase:…`) present on both sides count **once**.
- **Purchases:** `iapTransactions.uid` N → E.
- **Progress:**
  - level stars: maximum per level;
  - best score: maximum;
  - stats: sum of counters, maximum of records;
  - equipped skin: the target's choice wins;
  - daily-reward streak: the target's.

Before switching account, the client keeps the local data until
`completeMerge` succeeds. If any step fails, the player stays on **N** with
everything intact.

*Written and deployed to `neon-tower-dev` on 2026-12-26; to test on an
iPhone.* What differs from the plan above:

- **Ticket: 30 days instead of 5 minutes.** Once the app has switched to
  **E**, nobody can sign in as **N** again. A connection lost at that moment
  with a 5-minute ticket would strand N's purchases. The app saves the ticket
  *before* switching and retries at start-up and on return to the app. The
  secret is random (256 bits), stored only as a hash, single use, and
  replaced by any newer ticket.
- **After the switch there is no way back to N.** Failures before it leave
  the player on N; failures after it leave them on E with the merge pending
  and the iPhone's data untouched.
- **Purchases N left unfinished** carry N's `appAccountToken`. The record
  `accountMerges/{N}` stays after the merge so that `verifyPurchase` credits
  them to E. While a merge is pending the app verifies no purchase, so the
  App Store keeps them.
- Deleting E also deletes these records; it waits for a pending merge.

`completeMerge` moves what the server has: ledger lines, wallet and
purchases, and since step 4.4 the progress. Coins earned and
Gems spent reach the server with step 4.3.

Deploy together: `prepareMerge`, `completeMerge`, `verifyPurchase`. Until
`APPLE_SIGN_IN_KEY` exists, `firebase deploy` fails even with `--only`: it
reads every function first. The first deployment was made from a temporary
copy of `functions/` without the `deleteAccount` export.

---

## 3. Cloud wallet sync (step 4.3)

**Model:** Firestore `users/{uid}/ledger` becomes the **authoritative,
append-only** ledger. The local Drift ledger is the offline cache plus an
outbox.

- **Entries are immutable and keyed by id**, so syncing is a set union: no
  conflicts and no double counting.
- **Upload:** a callable `syncLedger(entries[])` takes up to 200 entries,
  batched. The server checks each entry:
  - the kind is allowed from a client (run reward, level star or first
    clear, milestone, daily reward, spend, exchange; **never** `purchase:` or
    `refund:`);
  - deterministic ids match their kind and the catalogue (the level exists,
    the star count is valid, the milestone is known, the date is plausible);
  - amounts fit the server copy of `EconomyConfig`, within **caps** (P4-D4):
    for example run rewards per day, Gems from fixed sources only, and an
    exchange rate equal to the configured one;
  - spends and exchanges never make the balance negative.

  Accepted entries are written with the server time. Rejected entries come
  back with a reason; the client removes them locally and adjusts the
  balance.
- **Download:** the client reads `users/{uid}/ledger` entries it doesn't
  have (purchases, refunds, other devices) with Firestore reads, ordered by
  server time with an incremental cursor, and inserts them locally.
- **Balance:** the sum of the ledger, as today. `wallet/current` stays a
  server-maintained summary for checks.
- **Triggers:** at start-up (after sign-in), after each completed run
  (debounced to 30 s), when the app goes to the background, and when a
  purchase is credited.
- **Offline:** play continues normally and the outbox empties on the next
  sync.
- **Migration of existing local data:** the first sync of an existing
  install uploads the whole local ledger once, as a *legacy import*. It is
  checked by the same rules, with a one-time relaxed daily cap: local history
  predates the caps, and the TestFlight testers' data is small.
- **Drift:** schema version 2 adds `syncedAt` and `origin` (local or server)
  to `ledger_entries`, with a migration test.

*Written and deployed to `neon-tower-dev` on 2026-12-26; to test on an
iPhone.* Server: `ledger_sync.ts`,
`ledger_rules.ts`, `economy.json`. App: `WalletSync`, `LedgerSyncStore`. What
differs from the plan above:

- **One call does both directions.** `syncLedger(lines, cursor)` takes the new
  lines and returns those the device is missing, so the app needs no Firestore
  SDK. The cursor is a revision number that every line gets in its
  transaction, not a time: nothing can be skipped or read twice.
- **Lines the server doesn't accept are held, not removed.** They stay on the
  iPhone and are sent again; the player never sees Coins disappear because the
  server is behind the app or a cap is reached. They are not in the cloud
  until accepted, so held Coins cannot be used on another device.
- **Caps grow with the account's age** (server time): 5,000 run Coins per day
  plus 3 days of grace, 3,000 per run, one 5-Gem daily reward per week. Days
  played offline are therefore never lost, changing the iPhone's date doesn't
  help, and no special rule is needed for the first upload of old history.
- **Economy changes: server first.** Add the new economy to `economy.json`
  (keep the old one), deploy, then publish it in Remote Config. The same goes
  for new levels and skins: deploy before releasing the app.
- **Refunds** take back the Coins, the Gems and the pack's item (unless the
  player also bought it in the game). The balance can become negative, which
  only blocks spending.
- `origin` was not needed: purchases and refunds are recognised by their kind.

Not checked by the server: that a level or an Infinity score was really
reached (see the end of §4).

---

## 4. Cloud progress sync (step 4.4)

- The progress document `users/{uid}/progress/current` holds:
  - `levels: {id: stars}`;
  - `infinityBest`;
  - `stats` (runs, perfects, best combo, highest tower…);
  - `equippedSkin`;
  - `dailyReward` (last claim date, streak);
  - `updatedAt`.

  Settings (sound, haptics, language) stay **on the device**.
- **Upload:** a callable `syncProgress(snapshot)`. The server merges it with
  the stored document using the §2 rules (maximum per field, never
  decreasing) and validates it:
  - level ids are in the catalogue and stars are 0–3;
  - a level is only counted if the previous one is cleared;
  - the best score stays within a plausibility cap.
- **Download:** at start-up and after merge or restore. The client applies
  the same merge, so the result is identical in any order.
- **Triggers:** the same as the wallet.
- The owned skins already live in the ledger (`item:` entries), so wallet
  sync covers the inventory.

*Written and deployed to `neon-tower-dev` on 2026-12-26; to test on an
iPhone.* Server: `progress.ts`. App:
`cloud_sync.dart` (runs after each wallet sync). Details the plan left open:

- **Statistics are stored per installation** (`stats.{device}`), and the app
  shows the sum. A plain sum would count again at every sync; a maximum would
  lose what was played on a second iPhone. The device id is random, made by
  the app, and new after a sign-out or a reinstall.
- **Equipped skin:** a restored account keeps its own; after that the last
  choice of the player wins.
- **Daily reward:** the latest claim counts; when the other one was made the
  day before, its streak continues.
- **Limits:** levels after a gap, an Infinity score above 10,000 and a claim
  dated in the future are ignored by the server and stay on the iPhone.
- **Sign out** (linked accounts only) first saves everything and refuses when
  offline. If the server still holds wallet lines, the player is asked again,
  because those would be lost.
- **Purchases of another account:** when the server answers `other account`
  the app no longer finishes the transaction. The App Store delivers it again
  once the player is back in the account that paid.

Progress is reported by the app, like the ledger: the server checks that it is
possible, not that it was played. App Check (step 4.5) is what keeps modified
apps out.

---

## 5. App Check and backend security (step 4.5)

- **App Check:**
  - `firebase_app_check` 0.5.1 with **App Attest** (DeviceCheck fallback on
    unsupported devices);
  - debug provider only in debug builds;
  - App Attest capability and entitlement, with the profile regenerated;
  - the app registered in Firebase App Check (dev).
- **Rollout:** first *monitor* (metrics only) on dev during TestFlight, then
  **enforce** on every callable (`enforceAppCheck: true`) and on Firestore
  reads. The `appStoreNotifications` HTTP endpoint is authenticated by
  Apple's signature, not App Check.
- **Functions hardening:**
  - input schemas;
  - per-uid rate limits (Firestore counters);
  - maximum batch sizes;
  - no PII in logs;
  - `maxInstances` caps (a cost guard);
  - region europe-west1;
  - only Admin SDK writes.
- **Rules:** remain read-only for clients. New collections (`progress`,
  `accountMerges`, `rateLimits`) are closed or owner-read, with emulator
  tests.
- **Review:** a written security review (`docs/SECURITY_REVIEW.md`) covering
  threats (balance tampering, replay, account takeover through merge,
  ticket theft, notification forgery, App Check bypass) and the
  mitigations, tests and remaining risks.

---

## 6. Steps and deliverables

| Step | Scope | Needs the owner |
|---|---|---|
| **4.1** Accounts | Account screen, link prompts, `AccountService` (fake in tests), entitlements, sign-out | Capability on the App ID, Apple provider in Firebase dev (I fill in the forms; you confirm) |
| **4.2** Migration (on dev, to test) | `prepareMerge` / `completeMerge`, merge engine (pure, unit-tested), client flow with rollback | — |
| **4.3** Wallet sync (on dev, to test) | Drift v2 + migration, outbox, `syncLedger`, server validation + caps, download cursor, legacy import | — |
| **4.4** Progress sync and sign-out (on dev, to test) | Progress repositories behind a sync layer, `syncProgress`, merge | — |
| **4.5** Security | App Check (monitor, then enforce), function hardening, rules, security review | App Attest capability, App Check registration |
| **4.6** Account deletion (code ready, to deploy and test) | `deleteAccount`, Apple token revocation | Sign in with Apple key (.p8) → Secret Manager (P4-D5) |
| **4.7** TestFlight + report | Builds on `main`; test matrix §7; Phase 4 report | Tests on your iPhone |

Every server change is deployed to **neon-tower-dev only**. Each step ends
with analyze, the Flutter tests, the functions unit tests and the emulator
tests (in CI), and small commits.

---

## 7. TestFlight test matrix (Phase 4)

1. Guest play: no prompt blocks the game.
2. Link Apple: the Account screen shows "Signed in"; same balance and
   progress.
3. Delete the app, reinstall, sign in: wallet, purchased Gems, stars, best
   score and skins all restored.
4. Second device (or simulated: fresh install with progress, then sign in):
   merge with no loss and no duplicates.
5. Offline: play several runs, reconnect: synced once.
6. A purchase while signed in on device 1 appears on device 2.
7. Sign out: back to a fresh guest. Sign back in: data back.
8. Delete account: data removed, the Apple token revoked; a new guest
   account starts.
9. App Check: the build works with enforcement on. Diagnostics show the token
   status.

These map to ACC-1 – ACC-7 and IAP-3 in `RELEASE_CHECKLIST.md`.

---

## 8. External setup and costs

| Item | Who | Cost |
|---|---|---|
| Sign in with Apple capability + App Attest capability on the App ID; profile regenerated in Codemagic | Me in the browser; you confirm | Free |
| Firebase Auth Apple provider (dev) | Me; you confirm | Free |
| Firebase App Check registration (dev) | Me; you confirm | Free (App Attest is free) |
| Sign in with Apple **key (.p8)** for token revocation | **You** create it and paste it into Secret Manager (credential) | Secret Manager: within the free tier (6 active versions); otherwise cents per month |
| Extra Cloud Functions / Firestore usage | — | Small at test volume; the €25 budget alert stays |
| Production project, Blaze on prod, prod deploy | Later, with **explicit approval** | — |

---

## 9. Decisions to approve

| # | Decision | Recommendation |
|---|---|---|
| **P4-D1** | Sign-in providers | **Sign in with Apple only**, optional. Guest play stays possible. |
| **P4-D2** | Account conflict (case B) | **Merge** into the existing Apple account (union ledger, maximum progress). Never discard data. |
| **P4-D3** | Sync architecture | Server-authoritative append-only ledger and progress document, written **only through Cloud Functions** (client rules stay read-only). |
| **P4-D4** | Anti-cheat caps | Configurable server caps on earned currency per day, and Gems only from fixed sources. Starting values are derived from `EconomyConfig` (about 3× normal daily play) and tuned in Phase 5. |
| **P4-D5** | Account deletion with Apple token revocation | Build it now (required for App Review). This needs your Sign in with Apple key in Secret Manager. |
| **P4-D6** | App Check | App Attest, *monitor* during TestFlight, then *enforce* before the Phase 4 report. |
| **P4-D7** | Link prompts | After the first purchase, after 10 levels, and in Settings. Never blocking, at most once per week. |
| **P4-D8** | Scope | Missions and loyalty features move to after 4.1–4.7 (Phase 4b, or Phase 5). The daily reward already exists (Phase 3). |
