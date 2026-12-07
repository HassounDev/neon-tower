# Phase 3 — Economy & Monetization: implementation plan

Status: **D1–D4 approved 2026-12-06; steps 3.1–3.5 authorised.** A1–A8
remain pending: no Firebase project, Blaze, real App Store product
or purchase credential until you approve them. Builds on
IAP_ARCHITECTURE.md and FIREBASE_ARCHITECTURE.md; nothing here changes the
approved architecture.

Legend: **[Free]** can be built and tested without any account change ·
**[Approval]** needs your explicit go-ahead (paid service, real products,
credentials).

## 0. Implementation status (steps 3.1–3.5, 2026-12-06)

| Step | Status | Where |
|---|---|---|
| 3.1 Wallet | ✅ Drift ledger (drift 2.31.0 / sqlite3 2.9.4), balances = sum of ledger, idempotent ids, atomic debits, exchange, wallet screen | `lib/features/wallet`, `lib/infrastructure/database` |
| 3.2 Rewards | ✅ Runs, levels, stars, milestones, 7-day daily reward; result panels show earnings | `lib/features/rewards` |
| 3.3 Sinks | ✅ 7 skins + Locker; Second Chance (engine `revive()`, fairness rules enforced) | `lib/features/inventory`, `gameplay` |
| 3.4 Shop & purchases | ✅ StoreKit 2 gateway, `PurchaseCoordinator` (server-verified crediting, unfinished on transient failure, reconciliation), shop with packs / bundles / promotions (visibility), fakes | `lib/features/shop`, `lib/features/purchases`, `lib/infrastructure/{store,backend,auth}` |
| 3.6 Firebase client | ✅ firebase_core 5.1.0, firebase_auth 7.0.1, cloud_functions 7.0.1, firebase_remote_config 7.0.1 (iOS SDK pinned 12.19.0 like Muslim Prayer); background `FirebaseInitializer`; anonymous sign-in; `appAccountToken` = UUIDv5(uid) (tested equal to the server); Remote Config for `economy_config`, `shop_promotions`, `purchases_enabled`; `FunctionsBackendApi`; "Firebase config" Xcode build phase | `lib/infrastructure/{firebase,auth,backend,remote_config}`, `ios/scripts/firebase_config.sh` |
| 3.7 Server online (dev) | ✅ 2026-12-06: Firestore `(default)` Standard in europe-west1 (production rules, no paid backups); rules + indexes deployed; `verifyPurchase`, `listPurchases`, `appStoreNotifications` deployed (Node 22, 2nd gen, europe-west1; image cleanup policy 1 day). Verified live: unauthenticated calls → 401, client Firestore read → 403, notification GET → 405 / forged → 400, signed-in forged transaction → `rejected: invalid signature`, `listPurchases` → empty. Notifications URL: `https://europe-west1-neon-tower-dev.cloudfunctions.net/appStoreNotifications` | `firebase deploy --project dev` |
| 3.8 Real purchases (Sandbox) | ✅ 2026-12-07: Paid Applications Agreement active; 9 consumables created (France EUR, 175 regions, EN/FR, review notes + screenshot); Sandbox notifications URL set; dev Remote Config `purchases_enabled = "true"`. TestFlight test (owner's iPhone, existing build): Starter Bundle bought → App Store notification received (200) → `verifyPurchase` credited once (Firestore `iapTransactions/2000001276161235`, environment Sandbox, 10,000 Coins + 60 Gems + skin.sunset) → wallet credited in the app. Not exercised on device: cancel, other packs, refund/revocation, reinstall reconciliation (covered by unit/emulator tests) | App Store Connect, Firebase console |
| 3.5 Backend | ✅ Functions `verifyPurchase`, `listPurchases`, `appStoreNotifications`; `firestore.rules`; unit tests (local) + Firestore-emulator crediting / rules tests (GitHub Actions `functions.yml`) | `functions/`, `firestore.rules` |

Notes:

- Purchases stay **off** until the Remote Config switch `purchases_enabled`
  is set to `true` (after steps 3.7–3.8): until then the backend is
  `NoBackendApi`, packs show "Unavailable" and nothing can be credited.
- `appAccountToken`: `UUIDv5(uid, namespace)` on both sides (app and
  `functions/src/purchases.ts`, kept equal by a test). Without an account the
  app uses a per-install UUID, but purchases are disabled then.
- Apple root certificates (public files from apple.com/certificateauthority)
  are needed in `functions/certs/` at 3.7; without them the function refuses
  to verify (fail-safe).
- `npm audit --omit=dev`: 8 *moderate* findings, all one advisory (`uuid`
  < 11.1.1, missing buffer bounds check when a `buf` argument is passed) in
  Google's transitive client libraries; our direct `uuid` is 11.1.1 and no
  code path passes a buffer. npm's suggested fix downgrades firebase-admin to
  10.x, so it is not applied; re-check when firebase-admin updates.
- The Firestore emulator in firebase-tools 15 needs **Java 21**; this Mac has
  Java 17, so emulator tests run in GitHub Actions (A8 below).

## 1. Starting point (code reviewed)

| Existing piece | Used by Phase 3 for |
|---|---|
| `gameplay/domain` `RunResult`, `GameEvent` (perfect, combo, height, completed) | Reward computation after each run |
| `levels` `LevelProgress.withResult` / `LevelProgressController.record` (returns "improved") | First-completion and new-star rewards |
| `infinity` `BestScoreController.record` (returns "new best") | Infinity milestones |
| `LevelPlayScreen` / `InfinityScreen` `_onFinished` | Single place to grant run rewards and show them on the result panel |
| `core/time/clockProvider` | Daily reward days, deterministic tests |
| `infrastructure/remote_config` (interface + Noop) | Exchange rate, promotions, reward tuning, configurable remotely |
| `app_router` placeholders `/shop`, `/inventory` | Real Shop and Locker screens |
| `test/helpers/test_app.dart` fakes pattern | `FakeStoreGateway`, `FakeBackendApi`, in-memory Drift |

Package constraints on the pinned Flutter 3.38.10 (checked on pub.dev today):
**drift 2.31.0 + sqlite3 2.9.4** (newer drift requires sqlite3 3.x, which the
pinned SDK cannot resolve; this is Muslim Prayer's proven pair), drift_dev
2.31.0, build_runner 2.15.1, in_app_purchase 3.3.1 /
in_app_purchase_storekit 0.4.13 (StoreKit 2), firebase_core 5.1.0,
firebase_auth 7.0.1, cloud_functions 7.0.1, firebase_remote_config 7.0.1.

## 2. Architecture

```
lib/
├── infrastructure/
│   ├── database/        AppDatabase (Drift): ledger + processed purchases + inventory
│   ├── firebase/        FirebaseInitializer + status (Muslim Prayer pattern; optional)
│   ├── auth/            AuthService: Firebase anonymous | Noop (no backend)
│   ├── backend/         BackendApi: Cloud Functions callable | Fake | Noop
│   ├── remote_config/   + FirebaseRemoteConfigService adapter
│   └── store/           StoreGateway: in_app_purchase (StoreKit 2) | Fake
└── features/
    ├── wallet/          domain: Currency, Balance, LedgerEntry, WalletRules, EconomyConfig
    │                    data: DriftLedgerRepository · presentation: wallet chips, history, exchange
    ├── rewards/         domain: RewardPolicy (runs, levels, milestones), DailyRewardCalendar
    │                    data: prefs (daily state, claimed milestones) · presentation: reward toasts, daily sheet
    ├── shop/            domain: ShopCatalog, ShopItem, Promotion · data: bundled + Remote Config
    │                    presentation: shop screen (packs, bundles, offers, items)
    ├── purchases/       domain: PurchaseCoordinator, PurchaseState · presentation: purchase sheet / pending UI
    └── inventory/       domain: owned skins & boosters · presentation: Locker (equip skin)
functions/               TypeScript Cloud Functions + Firestore rules + emulator tests
```

Rules kept: domains are pure Dart; every SDK behind an interface with a fake;
the gameplay engine stays free of economy code (rewards react to
`RunResult`). One adaptation: `wallet/domain` becomes the second shared
domain (shop, rewards, purchases and inventory credit or debit through it);
the import-rules test is extended accordingly.

## 3. Wallet

### Data model (Drift, schema v1)

```
ledger_entries
  id            TEXT PK   -- UUID v4, or a deterministic key (see idempotency)
  kind          TEXT      -- reward | daily | milestone | purchase | spend | exchange | refund | adjustment
  coins_delta   INTEGER   -- signed
  gems_delta    INTEGER   -- signed
  source_ref    TEXT      -- levelId, runId, productId, transactionId, itemId…
  status        TEXT      -- confirmed | pending (purchases awaiting server) | reversed
  created_at    DATETIME
processed_purchases
  transaction_id TEXT PK  -- Apple transaction id, credited once
  product_id     TEXT
  credited_at    DATETIME
inventory_items
  item_id TEXT PK, acquired_at DATETIME, source TEXT
```

- **Balance = sum of confirmed entries**, computed in SQL, so balances can
  never drift from the history (traceable, auditable).
- **Idempotency:** entries that must happen once use a deterministic id:
  `purchase:<transactionId>`, `level:<levelId>:first`,
  `level:<levelId>:star<n>`, `milestone:<id>`, `daily:<yyyy-mm-dd>`. An
  insert with an existing id is a no-op, so a double tap, a retry or a
  re-delivered StoreKit transaction cannot pay twice.
- **Spend / exchange** run in one Drift transaction: check balance → insert →
  commit; a balance can never go negative (domain rule + test).
- **Exchange:** Gems → Coins only, in multiples of 10 Gems; rate from
  `EconomyConfig.coinsPerGem` (default 100, i.e. 10 Gems = 1,000 Coins),
  overridable by Remote Config within validated bounds (50–500).
- **History screen:** latest entries with icon, label and signed amounts.

### Security honesty

- **Purchased currency** is only credited after the server has verified the
  Apple transaction (§6); the client never credits on StoreKit's word alone.
- **Earned currency** (rewards, daily) is local in Phase 3, so a modified
  device could inflate its own local balance. Phase 4 moves the wallet to the
  server (Firestore ledger written only by Functions, caps and plausibility
  checks), which closes this. Nothing purchasable with real money is exposed
  by this gap, because purchases never depend on the local balance.

## 4. Game economy (proposed numbers, all in `EconomyConfig`)

| Source | Coins | Gems |
|---|---|---|
| Every run (Infinity or level) | 1 per block + 2 per Perfect | — |
| Level completed the first time | 50 × world number | — |
| Each new star on a level | 25 | — |
| First 3 stars on a level | — | 2 (max 60 over 30 levels) |
| Infinity best score milestones 25 / 50 / 100 / 200 | 250 / 500 / 1,000 / 2,000 | 0 / 5 / 10 / 20 |
| Total stars milestones 30 / 60 / 90 | 500 / 1,000 / 2,000 | 5 / 10 / 20 |
| Daily reward (7-day cycle, missing a day restarts it) | 100, 150, 200, 250, 300, 400 | day 7: 5 |
| Exchange | +1,000 | −10 |

Rarity check: a typical 30-block run earns about 50 Coins. Over the whole
level catalog and milestones a non-paying player earns about 165 Gems in
total, versus tens of thousands of Coins. Gems stay rare, as required.

**No paywall:** every level and mode stays free and is unlocked by playing.
Currency only buys optional items (§5); balancing is revisited with data in
Phase 5.

## 5. What currency buys (sinks): approved (D2)

Without sinks currency has no purpose. Proposal for Phase 3, all optional:

| Item | Price | Effect |
|---|---|---|
| **Tower skins** (block palettes and glow styles, e.g. Sunset, Ice, Toxic, Gold) | 2,000–8,000 Coins | Cosmetic; equipped in the Locker; applied by the painter |
| **Premium skins** (animated gradient, prism) | 60–150 Gems | Cosmetic |
| **Second Chance** (once per run (updated 2026-12-07: up to 3 per run, progressive price, docs/GAMEPLAY.md), after a miss: the missed block is removed and play continues) | 300 Coins or 3 Gems | Never needed to finish a level; capped at one use per run |

The engine stays deterministic: Second Chance is a new engine action
(`revive()`), unit-tested like the rest.

Fairness rules (approved conditions): at most one Second Chance per run;
never required to complete a level; **a run that used it is marked
`revived` and cannot earn 2–3 stars, raise the Infinity best score or unlock
milestones** (it still completes a level for unlocking, with 1 star, and
pays the normal per-block run coins). 300 Coins = 3 Gems at the default
exchange rate.

## 6. Apple In-App Purchases

### Product identifiers (approved, D3 2026-12-06; created in App Store Connect at step 3.8)

| Product ID | Type | Grant (server-side table) | Suggested price |
|---|---|---|---|
| `com.allcomp.neontower.coins.small` | Consumable | 5,000 Coins | 0.99 |
| `com.allcomp.neontower.coins.medium` | Consumable | 15,000 Coins | 2.99 |
| `com.allcomp.neontower.coins.large` | Consumable | 40,000 Coins | 6.99 |
| `com.allcomp.neontower.gems.small` | Consumable | 50 Gems | 1.99 |
| `com.allcomp.neontower.gems.medium` | Consumable | 150 Gems | 4.99 |
| `com.allcomp.neontower.gems.large` | Consumable | 400 Gems | 9.99 |
| `com.allcomp.neontower.bundle.starter` | Consumable | 10,000 Coins + 60 Gems + "Sunset" skin | 2.99 |
| `com.allcomp.neontower.bundle.mega` | Consumable | 60,000 Coins + 500 Gems | 19.99 |
| `com.allcomp.neontower.promo.weekend` | Consumable | 20,000 Coins + 100 Gems | 4.99 |

- **Prices are never hardcoded:** the app displays StoreKit's localized
  `price` string; the "suggested price" column is only your input for App
  Store Connect price points.
- **Grants are never decided by the client:** they live in the server table
  (Cloud Functions); the app's copy is display-only and kept in sync by a
  test that compares both tables.
- **Promotions** (the promo product, or the starter bundle's visibility) are
  enabled by Remote Config windows (`start`, `end`, `productId`, optional
  `badge`); the server refuses a promo product outside its window only if
  you want strict enforcement (decision; default: Apple decides availability,
  visibility only).
- **Starter bundle once per account:** hidden after purchase; the server
  records it.

### Client flow (`features/purchases`)

```
app start → StoreGateway.purchaseUpdates subscribed (before UI) ─┐
Shop tap → buy(productId, appAccountToken = hash(uid))            │
purchaseUpdates:                                                  ▼
  pending   → "Waiting for approval" (Ask to Buy); nothing credited
  canceled / error → message; completePurchase only if StoreKit requires it
  purchased / restored →
     already in processed_purchases? → completePurchase (idempotent)
     else BackendApi.verifyPurchase(transactionId, jws)
        ok      → ledger entry `purchase:<txId>` (+ items) → completePurchase
        retry   → leave unfinished (StoreKit re-delivers at next launch)
        invalid → completePurchase, record failure (never credited)
```

### Restoration and reconciliation

- Consumables are not restorable through StoreKit's restore API. NEON TOWER
  reconciles instead: (1) unfinished transactions are re-delivered at every
  launch and processed as above; (2) at launch (online) the app fetches the
  server's credited purchases for this account and inserts any missing
  `purchase:<txId>` entry. This covers crashes, offline gaps and
  data loss on the same account.
- **Known limit until Phase 4:** an anonymous account is lost on app deletion
  or a new phone. Sign in with Apple (Phase 4) fixes it. Until then, the shop
  shows a short notice.

## 7. Backend (Firebase, region `europe-west1`)

### Cloud Functions (TypeScript, Node 22 runtime)

| Function | Kind | Behaviour |
|---|---|---|
| `verifyPurchase` | callable, auth required | Verifies the transaction with the App Store Server API (`@apple/app-store-server-library`: signed JWS checked against Apple's root certificates, or *Get Transaction Info* by id); checks bundle id, product id in the server catalog, `appAccountToken` = caller, not revoked; in one Firestore transaction creates `iapTransactions/{transactionId}` if absent, appends `users/{uid}/ledger/purchase:<txId>`, updates `users/{uid}/wallet/current`; replays return the stored grant |
| `listPurchases` | callable, auth required | The caller's credited transactions (reconciliation) |
| `appStoreNotifications` | HTTPS | App Store Server Notifications V2 (signed); `REFUND` / `REVOKE` → reversal entry, transaction flagged |

The Apple verifier sits behind an interface: emulator tests use a fake
verifier with fixture transactions, so **no real purchase and no Apple
credential is needed to develop and test**. Sandbox and production
transactions are both accepted (TestFlight and App Review use Sandbox) and
stored with their `environment`.

### Firestore data and rules

```
iapTransactions/{transactionId}   uid, productId, environment, grant, status, creditedAt   (functions only)
users/{uid}/wallet/current        coins, gems (server-credited purchases in Phase 3), revision
users/{uid}/ledger/{entryId}      kind, coinsDelta, gemsDelta, sourceRef, createdAt
users/{uid}                       createdAt, lastSeenAt
```

```
match /users/{uid} {
  allow read: if request.auth != null && request.auth.uid == uid;
  allow write: if false;                          // Phase 3: nothing client-written
  match /{sub=**} { allow read: if request.auth.uid == uid; allow write: if false; }
}
match /iapTransactions/{id} { allow read, write: if false; }
```

Rules and functions are tested in the Firebase Emulator Suite (local, free).

### Client Firebase (optional at runtime, Muslim Prayer pattern)

Firebase starts in the background; without configuration or network the
game is fully playable and the shop shows packs as "unavailable" (packs can
only be bought when the server can verify them). Anonymous auth on first
launch with network.

## 8. Testing

| Level | What |
|---|---|
| Unit | Wallet rules (no negative balance, exchange multiples / rate bounds, idempotent ids), reward policy tables, daily calendar (streak, reset, clock changes), promotion windows, catalog parity client/server |
| Drift | In-memory database: balances, transactions, duplicate inserts, migration test from v1 |
| Purchase flow | `FakeStoreGateway` + `FakeBackendApi`: success, cancel, pending → approved/declined, verify retry (left unfinished), invalid, duplicate delivery, app killed before completion, reconciliation |
| Widget | Shop (localized fake prices, unavailable offline), purchase sheet states, wallet chips, history, exchange dialog, daily reward sheet, result panel rewards, Locker |
| Functions | Emulator: verifyPurchase (valid, wrong bundle, unknown product, other user's token, replay, concurrent duplicates), refunds, rules deny every client write |
| Device (after approvals) | TestFlight + Sandbox account: the full IAP test matrix (IAP_ARCHITECTURE.md §5) |

No real purchase is ever made during development.

## 9. Delivery order

| Step | Scope | Needs |
|---|---|---|
| 3.1 | Drift database + wallet domain + ledger + history + exchange | [Free] |
| 3.2 | Rewards from runs, levels, milestones; daily reward; result panel shows earnings | [Free] |
| 3.3 | Sinks (skins, Second Chance) + Locker + Shop with in-game items | [Free], decision §5 |
| 3.4 | Store gateway + purchase coordinator + shop packs/bundles/promotions with fakes | [Free] |
| 3.5 | Cloud Functions + rules + emulator tests (`functions/`, `functions.yml` CI) | [Free] (local emulator) |
| 3.6 | Firebase client foundation (initializer, anonymous auth, Remote Config, callable client) | Firebase projects [Approval: free Spark projects] |
| 3.7 | Deploy functions, Secret Manager for the Apple key | **Blaze** [Approval] + In-App Purchase key [Credential] |
| 3.8 | App Store Connect products, Sandbox testers, Server Notifications URL; TestFlight Sandbox test matrix | Paid Applications Agreement + products [Approval] |

Steps 3.1–3.5 deliver a TestFlight build with the full local economy (packs
shown as unavailable) without any approval beyond this plan.

## 10. What needs you

| # | Item | Type | When |
|---|---|---|---|
| D1 | Plan and economy numbers (§4) | ✅ Approved 2026-12-06 (baseline; stays configurable) | — |
| D2 | Sinks (§5): skins + Second Chance | ✅ Approved 2026-12-06 | — |
| D3 | Product ids, grants and price points (§6) | ✅ Approved 2026-12-06, as proposed | — |
| D4 | Promotions | ✅ Approved 2026-12-06: visibility only (Remote Config windows hide/show promo packs; the server credits any valid Apple transaction, so a purchase made as a window closes is never refused after payment) | — |
| A1 | ✅ Projects created 2026-12-06 (see FIREBASE_ARCHITECTURE.md §1); remaining: the two plists into Codemagic `neon_tower_firebase` | Create Firebase projects `neon-tower-dev` / `neon-tower-prod` (free Spark plan), enable Anonymous Auth and Remote Config, add the iOS app, send me nothing secret: the plist files go into Codemagic variables | Manual + approval | Before 3.6 |
| A2 | ✅ `neon-tower-dev` on Blaze (billing account "Mon compte de facturation", EUR), budget alert €25/month at 50/90/100 % — 2026-12-06; prod later | **Enable Blaze** on both projects (required to deploy Cloud Functions and use Secret Manager), with a budget alert | Paid service | Before 3.7 |
| A3 ✅ Active 2026-12-07 | Paid Applications Agreement, banking and tax in App Store Connect | Financial (you only) | Before 3.8 |
| A4 ✅ 9 products created 2026-12-07 (review screenshot uploaded; replace with a priced Shop before App Review) | Create the IAP products in App Store Connect (I can fill the forms in the browser once D3 is approved; you confirm each) | Real products | 3.8 |
| A5 | Not needed for 3.7: verification uses Apple's public root certificates (`functions/certs/`); a key is only required to call the App Store Server API, which the app does not use yet | In-App Purchase key (.p8) + key id + issuer id → Secret Manager (you paste it) | Credential | 3.7 |
| A6 ✅ 2026-12-07 | Sandbox tester Apple Account(s) | Account creation (you) | 3.8 |
| A8 | Java 21 (e.g. Temurin 21) on the Mac to run the Firestore emulator tests locally; until then they run only in GitHub Actions | Tool install | Optional |
| A7 | Node.js 22 on the Mac for the Functions emulator to match the Node 22 runtime (Node 20.19.4 installed; 20 is end-of-life). Alternative: keep Node 20 locally, emulator warns but runs | Tool install | Before 3.5 |
