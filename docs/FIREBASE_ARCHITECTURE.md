# NEON TOWER — Firebase Architecture [Proposed]

Philosophy copied from Muslim Prayer: Firebase is **optional at runtime**. The
game starts, plays, earns and spends locally without configuration or network.
No Firebase project has been created.

## 1. Projects and configuration

**Created 2026-12-06 (A1):** `neon-tower-dev` and `neon-tower-prod`, Spark
(free) plan, Gemini in Firebase **off**, Google Analytics **off** (Phase 5,
consent-gated). Each has the iOS app `com.allcomp.neontower` (App Store ID
6843640434, nicknames "NEON TOWER (dev)" / "NEON TOWER (prod)"), **Anonymous**
sign-in enabled with auto clean-up **off** (clean-up would delete the
accounts that own purchases), and Remote Config with an empty template (the
app's defaults apply). `.firebaserc` aliases: `dev`, `prod`; the default stays
`demo-neon-tower` so an alias-less command never touches a real project. The
Google account is now at its project limit. **Blaze** enabled on
`neon-tower-dev` (2026-12-06) with a €25/month budget alert; prod stays on
Spark until release preparation.

Original plan:

| Environment | Proposed project | Used by |
|---|---|---|
| development | `neon-tower-dev` | debug builds, TestFlight sandbox builds |
| production | `neon-tower-prod` | release builds |

- iOS app in each project with the NEON TOWER bundle ID.
- `ios/Firebase/{dev,prod}/GoogleService-Info.plist`, git-ignored, copied by an
  `ios/scripts/firebase_config.sh` build phase (same as Muslim Prayer);
  `--dart-define=APP_ENV=dev|prod` + `FIREBASE_ENV` override.
- **Cloud Functions and Secret Manager require the Blaze (pay-as-you-go) plan.**
  Muslim Prayer runs on Spark; NEON TOWER's server-side verification cannot.
  Set a budget alert. (Decision required.)
- Proposed region: `europe-west1` (functions + Firestore), to confirm.

## 2. Adapters (in `lib/infrastructure/`)

| Interface | Firebase adapter | Fallback | Package (max on 3.38) |
|---|---|---|---|
| `FirebaseInitializer` / `firebaseStatusProvider` | `Firebase.initializeApp` | status `unavailable` | firebase_core 5.1.0 |
| `AuthService` (`currentUserId`, `ensureSignedIn()`) | anonymous sign-in | `LocalAuthService` (local UUID, no backend) | firebase_auth 7.0.1 |
| `BackendApi` (`claimRewards`, `verifyPurchase`, `convertGems`, `buyItem`, `fetchWallet`) | `FirebaseFunctions.httpsCallable` | `NoopBackendApi` → `BackendUnavailable` | cloud_functions 7.0.1 |
| `CloudProfileStore` (read-only mirrors: wallet, inventory, profile) | Firestore snapshots | empty stream | cloud_firestore 7.1.0 |
| `RemoteConfigService` | Muslim Prayer adapter | `Noop` | firebase_remote_config 7.0.1 |
| `AnalyticsService` (consent + whitelist) | Muslim Prayer adapter | `Noop` | firebase_analytics 13.0.1 |
| `CrashReportingService` (optional, consent) | Muslim Prayer adapter | `Noop` | firebase_crashlytics 6.0.1 |

The client **never writes** economy data to Firestore directly; it calls
Functions. Firestore is used client-side only to read mirrors (and
non-economic progress if wanted).

## 3. Authentication

- Anonymous auth on first launch with network (background, non-blocking).
- `appAccountToken` for StoreKit = UUID stored with the user (links Apple
  transactions to the Firebase uid).
- **Known limitation**: anonymous accounts are lost on app deletion / new
  device → server balance unreachable. Plan: optional **Sign in with Apple**
  account linking in a later phase (Firebase `linkWithCredential`).
  Until then, state it in the shop/FAQ.

## 4. Firestore data model

```
users/{uid}                       profile: createdAt, lastSeenAt, appVersion, linkedProviders
users/{uid}/wallet/current        coins, gems, revision, updatedAt              (functions only)
users/{uid}/ledger/{entryId}      type, coinsDelta, gemsDelta, source, sourceRef,
                                  clientEntryId, status, createdAt, balanceAfter (functions only)
users/{uid}/inventory/{itemId}    acquiredAt, source, equipped                   (functions only)
users/{uid}/progress/main         levelStars, bestInfinityScore, updatedAt       (client, validated)
iapTransactions/{transactionId}   uid, productId, originalTransactionId, environment,
                                  grant, status (credited|refunded|revoked), at  (functions only)
claims/{uid}_{clientEntryId}      idempotency marker for reward claims          (functions only)
```

- Ledger entries are append-only; balance changes happen only inside a
  Firestore transaction that writes the entry + updates `wallet/current` with a
  `revision` check → traceable, auditable, no lost updates.
- Idempotency: deterministic document IDs (`transactionId`,
  `{uid}_{clientEntryId}`); a replay returns the stored result.

### Security rules (outline)

```
match /users/{uid} {
  allow read: if request.auth.uid == uid;
  allow create, update: if request.auth.uid == uid && onlyProfileFields();
  match /wallet/{d}     { allow read: if request.auth.uid == uid; allow write: if false; }
  match /ledger/{d}     { allow read: if request.auth.uid == uid; allow write: if false; }
  match /inventory/{d}  { allow read: if request.auth.uid == uid; allow write: if false; }
  match /progress/{d}   { allow read, write: if request.auth.uid == uid && validProgress(); }
}
match /iapTransactions/{t} { allow read, write: if false; }
match /claims/{c}          { allow read, write: if false; }
```

Admin SDK in Functions bypasses rules; rules are tested in the emulator (CI).

## 5. Cloud Functions (TypeScript, `functions/`)

| Callable | Purpose | Guards |
|---|---|---|
| `claimRewards` | apply a batch of offline-earned coin entries | auth required; per-entry idempotency; per-run and per-day caps from server config; plausibility (score → coins); rejects excess |
| `convertGems` | 10 gems → 1,000 coins (rate from server config) | multiples of 10; sufficient gems; transactional |
| `buyItem` | spend coins/gems on a catalog item | price from server catalog, not client |
| `verifyPurchase` | verify StoreKit transaction, credit grant | see IAP_ARCHITECTURE.md |
| `deleteAccount` | delete the caller's data and account, revoke Apple access, unlink purchase records | see PHASE4_PLAN.md §1 |
| `appStoreNotifications` (HTTPS) | App Store Server Notifications V2 (refunds, revocations) | verifies Apple's signed payload |

Enable **App Check** (App Attest on iOS) on callables before launch — reduces
calls from non-genuine clients. [Not tested]

## 6. Remote Config

Single JSON parameter (Muslim Prayer pattern: defaults → last valid → fetched &
validated) holding `GameConfig`: difficulty curve, perfect tolerance, reward
rates (display + client estimate), mission definitions, shop display catalog,
promotion windows, `gemsToCoinsRate` (display), feature flags (e.g.
`iapEnabled`). **Server-side economy values used for crediting live in
Functions config/Firestore admin docs, not in Remote Config** — the client copy
is for display only.

## 7. Analytics

Same consent-first model as Muslim Prayer (off until granted, whitelist of
events). Candidate events: `run_end` (mode, height bucket), `level_complete`
(level id), `shop_view`, `purchase_verified` (product id). Analytics never
uses the IDFA and is independent of ads consent. The ATT prompt, if
approved, belongs to the ads workstream (ADS_PLAN.md §5). Privacy label must
be updated accordingly. [Manual]

## 8. Offline behaviour

| Situation | Behaviour |
|---|---|
| No Firebase config | Local-only mode: local ledger, IAP shop hidden (`iapEnabled=false`) because purchases cannot be verified. |
| Offline, Firebase configured | Play normally; rewards stored as `pending` in Drift outbox; spend allowed against local balance; outbox flushed on resume/connectivity. |
| Server rejects entries (caps) | Local entries marked `rejected`, balance recomputed from server state. |
| Purchase while offline | StoreKit cannot complete without network anyway; unfinished transactions are re-delivered at next launch and verified then. |
| Firestore cache | SDK offline persistence on (iOS default) for read mirrors only. |

## 9. Security considerations

- Client balances are a **cache**; the server ledger is authoritative once synced.
- Offline-earned coins on a modified device can be inflated locally, but cannot
  pass the server caps; gems are credited **only** by the server (IAP or
  server-validated mission claims).
- No service-account keys, Firebase CLI tokens or Apple `.p8` files in the repo
  or CI logs; Apple keys in **Secret Manager**, accessed by Functions only.
- Least privilege: Functions use the default runtime SA with only Firestore and
  Secret Manager accessor roles.
