# NEON TOWER — Architecture

Derived from Muslim Prayer's actual architecture
(MUSLIM_PRAYER_ARCHITECTURE_ANALYSIS.md). Phases 1–2 are implemented (§12
summarises what exists); sections about the wallet, backend and purchases
are still the plan for Phases 3–5.

## 1. Principles

1. Feature-first, Presentation / Domain / Data, layers only where they do work.
2. **Core gameplay is pure Dart** and runs with no Firebase, no network, no
   StoreKit, no audio. It is deterministic and unit-tested.
3. Local-first: everything playable offline; the backend adds sync,
   verification and remote configuration.
4. Every SDK sits behind an interface with a `Noop`/local fallback (Muslim
   Prayer pattern).
5. No dependency without a concrete need.

## 2. Folder structure

```
lib/
├── main.dart                    # prefs, ProviderContainer overrides, background Firebase, IAP listener
├── app/
│   ├── app.dart                 # MaterialApp.router, theme, l10n
│   ├── app_lifecycle_observer.dart  # pause game, flush sync outbox, refresh config
│   └── router/ app_router.dart, app_routes.dart
├── core/                        # pure cross-cutting, no SDKs, never imports features
│   ├── environment/             # AppEnvironment (dev/prod) — same as Muslim Prayer
│   ├── errors/                  # AppException base, Result/outcome helpers
│   ├── time/                    # clockProvider
│   ├── random/                  # seeded RNG provider (deterministic tests)
│   ├── l10n/                    # context.l10n
│   └── config/                  # GameConfig (defaults, validation, parse) — RC-agnostic
├── shared/                      # shared Flutter UI, never imports features
│   ├── theme/                   # neon palette, typography, glow effects
│   └── widgets/                 # NeonButton, currency chip, state views
├── infrastructure/              # SDK adapters + their DI; never imports features
│   ├── firebase/                # FirebaseInitializer, status, providers
│   ├── auth/                    # AuthService (+ Firebase anonymous, Noop)
│   ├── analytics/ diagnostics/ remote_config/  # Muslim Prayer trio pattern
│   ├── backend/                 # BackendApi interface → Cloud Functions adapter, Noop
│   ├── storage/                 # sharedPreferencesProvider, Drift AppDatabase
│   ├── store/                   # StoreKitGateway (in_app_purchase wrapper), Noop
│   ├── audio/                   # SoundService (+ package adapter, Noop)
│   └── haptics/                 # HapticsService (Flutter HapticFeedback, Noop)
├── features/
│   ├── gameplay/                # stacking engine + game screen (see §5)
│   ├── levels/                  # level definitions, progress, unlocks
│   ├── infinity/                # endless mode rules, best score
│   ├── wallet/                  # balances, ledger, conversion
│   ├── shop/                    # catalog (coins/gems items, IAP packs display)
│   ├── purchases/               # IAP flow orchestration, pending state
│   ├── rewards/                 # end-of-run rewards, daily reward
│   ├── missions/                # daily/weekly missions, progress
│   ├── inventory/               # owned cosmetics/boosters, equipped skin
│   ├── profile/                 # stats, account link status
│   └── settings/                # sound, haptics, language, privacy consent
└── l10n/                        # ARB files (en template, fr)
```

### Dependency rules (enforced by `test/architecture/import_rules_test.dart`)

| From | May import | Must not import |
|---|---|---|
| `features/*/domain` | Dart SDK, `core/` pure Dart files | Flutter, Riverpod, packages, `data`, `presentation`, `infrastructure` |
| `features/*/data` | own `domain`, `core`, `infrastructure` interfaces, storage packages | `presentation` |
| `features/*/presentation` | own `domain`/`data` (DI wiring), other features' **providers**, `core`, `shared`, Flutter | other features' `data` |
| `features/gameplay/**` (all layers) | — | `infrastructure/firebase`, `infrastructure/backend`, `infrastructure/store`, any Firebase/IAP package |
| `infrastructure` | `core`, packages | `features`, `shared` |
| `core`, `shared` | Flutter, packages (shared only) | `features`, `infrastructure` |
| `app` | everything | — |

**Shared engine domain (Phase 2):** `features/gameplay/domain` is pure Dart and
is the one feature domain other features may import (levels, Infinity Mode,
profile, later rewards and missions build on `GameRules`, `GameEvent` and
`RunResult`). Every other cross-feature dependency still goes through
presentation providers. **Phase 3:** `features/wallet/domain` is the second
shared domain (rewards, shop, purchases and inventory credit or debit through
`WalletService` / `LedgerRepository`).

Gameplay emits domain events (`RunFinished`, `PerfectStack`, …); sound,
haptics, rewards and missions subscribe in their presentation/providers. That
keeps the engine free of side effects.

## 3. Feature responsibilities

| Feature | Domain | Data | Presentation |
|---|---|---|---|
| gameplay | `StackSimulation`, `Block`, `OverlapCalculator`, `ScoreCalculator`, `DifficultyCurve`, `Camera`, `ParticleSystem`, `GameEvent` | none (pure) | `GameScreen`, `StackPainter`, `GameLoop` (Ticker), `GameController`, HUD |
| levels | `LevelDefinition`, `LevelGoal`, `LevelProgress`, `LevelRepository` | bundled JSON levels + RC overrides; prefs/Drift progress | level map, level-complete sheet |
| infinity | `InfinityRules` (difficulty unbounded), `BestScoreRepository` | prefs | mode entry, results |
| wallet | `Wallet`, `Currency`, `WalletTransaction`, `LedgerRepository`, `WalletService` (apply, convert 10 gems → 1000 coins, invariants) | Drift ledger + outbox; `RemoteWalletSync` via `BackendApi` | `walletProvider`, balance chips, conversion dialog |
| shop | `ShopItem`, `Price` (coins/gems/IAP), `ShopCatalogRepository` | RC catalog + bundled defaults | shop screens |
| purchases | `IapProduct`, `PurchaseState`, `PurchaseCoordinator` (orchestrates gateway → verify → complete) | uses `StoreKitGateway` + `BackendApi` | purchase sheet, pending/restoring UI |
| rewards | `RewardPolicy` (coins per run, perfect bonus, caps), `DailyRewardCalendar` | prefs + ledger | run results, daily reward |
| missions | `Mission`, `MissionProgress`, `MissionEvaluator` (consumes `GameEvent`s) | Drift/prefs + RC definitions | missions list |
| inventory | `InventoryItem`, `Equipped`, `InventoryRepository` | Drift (+ server mirror) | locker / skins |
| profile | `PlayerStats`, account status | prefs + Firestore profile | profile screen |
| settings | `GameSettings` (sound, haptics, language, consent) | `SharedPrefsSettingsRepository` | settings screens |

## 4. Data flows

### 4.1 A run (offline-capable)

```
tap ─► GameController.drop() ─► StackSimulation.drop() ─► GameEvent(s)
Ticker ─► GameLoop.tick(dt) ─► StackSimulation.step(fixed dt) ─► GameSnapshot ─► StackPainter (repaint)
RunFinished ─► RewardPolicy.compute ─► WalletService.credit(local, pending) ─► Drift ledger + outbox
            └► MissionEvaluator ─► MissionProgress   └► BestScoreRepository / LevelProgress
```

### 4.2 Sync (online)

```
outbox (pending ledger entries) ─► BackendApi.claimRewards(batch, idempotency keys)
  ─► Cloud Function validates (caps, plausibility) ─► Firestore ledger + wallet
  ─► response: authoritative balances ─► local ledger entries confirmed/rejected ─► walletProvider
```

### 4.3 IAP

See IAP_ARCHITECTURE.md. Summary: StoreKit → `PurchaseCoordinator` →
`verifyPurchase` function (idempotent on transactionId) → credit → only then
`completePurchase`.

## 5. Game engine design

### 5.1 Is CustomPainter + Ticker sufficient? — Yes for v1.

The scene is one 2D view: a moving block, a stack of rectangles (only the
visible top ~15 are drawn), a falling cut-off piece, a camera offset and up to a
few hundred particles. That is well inside what Flutter's Canvas renders at
60/120 fps on iOS (Impeller is the default iOS renderer on Flutter 3.38).

- Use a `Ticker` (`SingleTickerProviderStateMixin` / `createTicker`) as the game
  loop rather than a bounded `AnimationController`: a stacking game runs an
  open-ended loop; `AnimationController` stays useful for UI tweens (menus,
  score pop, result sheet).
- Fixed-timestep simulation (e.g. 1/120 s with an accumulator) so physics is
  identical at 60 Hz and 120 Hz (ProMotion) and deterministic in tests.
- `CustomPainter(repaint: snapshotNotifier)` inside a `RepaintBoundary`: the
  painter repaints every frame without rebuilding widgets; the HUD is a separate
  widget that rebuilds only when score changes (`select`).
- Particles: pooled, struct-of-arrays in pure Dart; drawn with
  `canvas.drawRawPoints` / `drawVertices` (one draw call), glow via a cached
  `MaskFilter.blur` or pre-rendered sprite with `drawAtlas`.

### 5.2 Flame comparison (concrete reasons only)

Flame (usable: 1.35.1) would provide a game loop, components, effects and
particles. It is **not recommended** for v1 because: (a) the mechanics need no
physics engine, collision broad-phase or sprite sheets; (b) its component tree
would duplicate state Riverpod already owns; (c) it adds a dependency on the
pinned SDK. Revisit only if device profiling on TestFlight shows the Canvas
approach cannot hold 60 fps, or if later levels need many interacting objects.

### 5.3 Core algorithms (pure Dart)

- **Overlap**: 1D per axis (2D view → x only; a 2.5D/isometric look would use
  x and z alternately). `overlap = [max(a.l, b.l), min(a.r, b.r)]`; width ≤ 0 →
  game over; remainder becomes the falling piece.
- **Perfect stack**: `|offset| ≤ tolerance` (tolerance from config, e.g. 3% of
  width, min/max in logical px). Snaps exactly onto the block; combo counter;
  optional width regrowth after N perfect combos.
- **Score**: base per block + perfect bonus × combo multiplier (config driven).
- **Difficulty**: speed = f(height) with caps, from `GameConfig` (Remote Config
  overridable, validated, defaults bundled).
- **Camera**: target = top of stack − margin; critically damped spring.
- Every function takes `GameConfig` + seeded RNG → reproducible tests and replays
  (a replay = seed + tap timestamps, usable later for server-side score checks).

### 5.4 As implemented (Phase 2)

| Piece | File | Notes |
|---|---|---|
| Rules | `gameplay/domain/game_rules.dart` | World 100 units wide, block 8 units high; speed = base + perBlock × height, capped; perfect tolerance in units; regrowth every 3 consecutive perfects |
| Engine | `gameplay/domain/stack_simulation.dart` | `tap()` / `step(dt)` only; phases ready → playing → failed / completed; emits `GameEvent`s; `result` → `RunResult` |
| Fixed step | `gameplay/domain/fixed_timestep.dart` | 120 Hz steps, max 8 per frame |
| Loop + effects | `gameplay/presentation/game_controller.dart` | Simulation + particles + flash; `repaint` ticks per frame, `hud` changes on events only |
| Rendering | `gameplay/presentation/stack_painter.dart` | Draws only on-screen blocks; blur glow on the top 12 |
| Widget | `gameplay/presentation/game_view.dart` | `Ticker` (muted while paused), tap input, HUD, pause and auto-pause |
| Feedback | `gameplay/presentation/game_feedback.dart` | Events → `SoundService` / `HapticsService`, gated by Settings |

The state-management plan below (§7) was simplified when implemented: the
run lives in a plain `GameController` owned by `GameView` (not a Riverpod
notifier), because it changes 120 times a second; Riverpod holds what
outlives a run (settings, level progress, best score, statistics).

## 6. Dependency injection

Same as Muslim Prayer: manual Riverpod `Provider<Interface>`; SDK-backed
providers switch from `Noop` to real adapters when `firebaseStatusProvider` is
available; `main()` overrides `sharedPreferencesProvider`,
`appEnvironmentProvider`, `firebaseInitializerProvider`; tests override every
platform seam via `test/helpers/test_app.dart`.

## 7. State management

- `flutter_riverpod 3.3.2`, no code generation.
- `GameController extends Notifier<GameSessionState>` (phase: ready / playing /
  paused / over; score; combo). The per-frame snapshot is **not** Riverpod
  state: it lives in a `ValueNotifier<GameSnapshot>` owned by the game widget to
  avoid 120 provider notifications per second.
- `WalletController` exposes balances derived from the ledger.
- Async: `AsyncValue` + shared state views.

## 8. Navigation

`go_router 17.5.0`, `appRouterProvider`, `AppRoutes` constants. Implemented:
`/` (home), `/play/infinity`, `/levels`, `/levels/:id` (locked or unknown ids
return to the map), `/profile`, `/settings`; `/shop`, `/missions`, `/inventory`
are placeholders until Phases 3–4. Planned: `/shop/:tab`,
`/missions`, `/inventory`, `/profile`, `/settings/*`. Game routes are full screen;
no tab shell unless the Phase 1 UX requires it. A first-run redirect is
added only if onboarding exists.

## 9. Local persistence

- `shared_preferences` (implemented): `settings.*`, `levels.stars` (JSON
  `{levelId: stars}`), `infinity.best`, `profile.stats` (JSON). Corrupted or
  wrongly typed values read as defaults (tested).
- Drift (`drift 2.35.4`, same toolchain as Muslim Prayer): `ledger_entries`,
  `sync_outbox`, `inventory_items`, `mission_progress`, `processed_transactions`
  — needs transactions and migrations.
- Schema versioned with migration tests from day one.

## 10. Backend integration

Through `BackendApi` (interface) → `CloudFunctionsBackendApi` (adapter) or
`NoopBackendApi` (offline / no Firebase: calls return "unavailable", outbox
keeps entries). See FIREBASE_ARCHITECTURE.md.

## 11. Testing strategy

| Level | Scope | Tooling |
|---|---|---|
| Unit (pure Dart) | simulation, overlap, scoring, difficulty, wallet invariants, reward caps, mission evaluation, config validation | `flutter test`, fixed seeds, table-driven |
| Repository | Drift (in-memory), prefs (mock values) | as Muslim Prayer |
| Widget | screens with `testApp()` and fakes; game screen pumped with a fake clock | `flutter_test` |
| Golden | `StackPainter` rendering at key states | `matchesGoldenFile` (macOS-generated goldens; CI ubuntu font differences handled by tagging goldens and running them only on macOS CI) |
| Architecture | import rules | plain Dart test scanning `lib/` |
| Functions | wallet/IAP logic, rules | Node test runner + Firebase emulators |
| Device | feel, perf, IAP sandbox | TestFlight builds (manual checklist) |

No mocking package (Muslim Prayer uses hand-written fakes); add `mocktail` only
if fakes become unwieldy.

## 12. Implemented so far (Phases 1–2)

```
lib/
├── app/            app.dart, router/ (home, levels, level, infinity, profile, settings, placeholders)
├── core/           environment, time (clock), l10n
├── shared/         theme (neon palette, glow, spacing, typography), widgets (NeonButton,
│                   NeonBackground, ResultPanel, StarRow, state views, PlaceholderScreen)
├── infrastructure/ storage (prefs), haptics (Flutter), audio (audioplayers + generated
│                   WAVs), analytics + remote config (mock adapters)
└── features/
    ├── gameplay/   domain: engine · presentation: controller, painter, view, feedback
    ├── levels/     domain: definition, catalog, progress · data: 30 bundled levels, prefs
    │               · presentation: level map, level play
    ├── infinity/   domain: rules, best-score repo · data: prefs · presentation: screen
    ├── profile/    domain: stats · data: prefs · presentation: profile screen
    ├── home/       presentation: main menu
    └── settings/   sound, haptics, language
```

## 13. Phase 3 additions (steps 3.1–3.5)

```
lib/infrastructure/
├── database/   AppDatabase (Drift): ledger_entries, processed_purchases, inventory_items
├── store/      StoreGateway → in_app_purchase (StoreKit 2)
├── backend/    BackendApi → NoBackendApi until step 3.6 (Cloud Functions callable)
└── auth/       AccountIdentity (appAccountToken; uid-derived from 3.6)
lib/features/
├── wallet/     domain (shared): Balance, LedgerEntry, WalletService, EconomyConfig
├── rewards/    RewardPolicy, DailyRewardCalendar, daily reward sheet
├── inventory/  skins, Locker, equipped skin
├── purchases/  PurchaseCoordinator (data), events (domain), controller
└── shop/       ShopCatalog, promotions, shop screen
functions/      verifyPurchase, listPurchases, appStoreNotifications, deleteAccount (+ tests)
firestore.rules clients read own data only; all writes by Functions
```

Key rule: **purchased currency is credited only after server verification**
(`PurchaseCoordinator` → `BackendApi.verifyPurchase` → Firestore transaction
keyed by the Apple transaction id), and the App Store transaction is
finished only after crediting or a definitive rejection.
