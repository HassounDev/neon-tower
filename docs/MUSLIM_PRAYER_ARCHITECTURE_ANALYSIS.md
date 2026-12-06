# Muslim Prayer — Architecture Analysis

Source inspected (read-only): `~/Desktop/muslim-prayer`, remote
`github.com/HassounDev/muslim-prayer`, HEAD `fde34d7`. 175 Dart files in `lib/`,
~70 test files. Files actually read are cited inline.

## 1. Project structure [Verified]

```
lib/
├── main.dart              # bootstrap: prefs, ProviderContainer overrides, Firebase in background
├── app/                   # composition only: app.dart, router/, shell/, lifecycle refresher
├── core/                  # cross-feature, never imports features/*
│   ├── analytics/         # AnalyticsService interface + Firebase adapter + Noop
│   ├── database/          # Drift AppDatabase (shared user DB, migrations)
│   ├── diagnostics/       # CrashReportingService + Firebase adapter + Noop
│   ├── environment/       # AppEnvironment (dev/prod from build mode or --dart-define)
│   ├── firebase/          # FirebaseInitializer + all Firebase DI providers
│   ├── l10n/ links/ privacy/ remote_config/ storage/ theme/ time/ ui/ widgets/
├── features/<feature>/
│   ├── domain/            # pure Dart: entities, value objects, repository interfaces, services
│   ├── data/              # implementations: shared_prefs_*, drift_*, SDK adapters
│   └── presentation/      # screens, widgets, <feature>_providers.dart, controllers
└── l10n/                  # ARB (6 languages) + generated AppLocalizations
```

Layers are added only when needed: `home` and `more` are presentation-only,
`onboarding` is flat (`onboarding_providers.dart`, `onboarding_screen.dart`).
Documented rule (`docs/ARCHITECTURE.md`): "add a layer only when it has
something to do."

## 2. Layer rules (from `docs/ARCHITECTURE.md`, confirmed in code)

| Layer | May depend on | Must not depend on |
|---|---|---|
| domain | Dart SDK only | Flutter, Riverpod, packages, data, presentation |
| data | domain, core, storage/network packages | presentation |
| presentation | domain, data (only to wire providers), core, Flutter | other features' data |
| core | Flutter, packages | any features/* |
| app | everything | — |

- Repositories are `abstract interface class` in `domain`
  (`settings/domain/settings_repository.dart`, `location/domain/location_repository.dart`).
- Implementations are named after their backing store:
  `SharedPrefsSettingsRepository`, `DriftTimetableRepository`,
  `SqliteQuranRepository`, `JustAudioQuranEngine`.
- Domain services hold rules (`LocationService`, `PrayerScheduleManager`,
  `PrayerSourceResolver` — pure, unit-tested without Flutter).
- Use cases are **optional**; no single-call wrappers.
- Packages are confined to `data/` (e.g. `adhan_dart`, `timezone` only in
  `prayer_times/data`).

## 3. Dependency injection & Riverpod [Verified]

- `flutter_riverpod ^3.3.2`, **manual providers, no code generation**.
- `Provider<Interface>` for dependencies, declared next to the implementation
  (`settingsRepositoryProvider` in `data/`) or in `<feature>_providers.dart`
  under a `// --- Dependencies ---` banner (`location_providers.dart`).
- `NotifierProvider` + `<Thing>Controller extends Notifier<T>` for mutable
  state; `build()` loads synchronously from the repository; mutations update
  `state` then persist (`SettingsController._update`).
- `FutureProvider` / `.autoDispose.family` for async reads.
- `sharedPreferencesProvider` throws unless overridden: injected in `main()`
  with `overrideWithValue` so first-frame state is synchronous.
- `main()` builds a `ProviderContainer` and passes it to
  `UncontrolledProviderScope` so non-widget code (error handlers, post-frame
  refresh) can read providers.
- Testability seams as providers: `clockProvider`, `clockTickingProvider`,
  `externalLinkOpenerProvider`, platform data sources.

## 4. Navigation (GoRouter) [Verified]

`app/router/app_router.dart`: `go_router ^17.5.0`, one `GoRouter` in
`appRouterProvider` (created once, disposed via `ref.onDispose`),
`StatefulShellRoute.indexedStack` for tabs, full-screen routes with
`parentNavigatorKey: _rootNavigatorKey`, onboarding `redirect` driven by a
`ValueNotifier` bridged from a provider (`refreshListenable`). Paths are
constants in `abstract final class AppRoutes`; widgets never hardcode paths.

## 5. Local persistence [Verified]

- `shared_preferences` for small settings; keys namespaced (`settings.theme`),
  enums stored by `name`, invalid values fall back to defaults.
- Drift (`core/database/app_database.dart`) for structured user data, one shared
  database, explicit schema versions with migration tests against real v1–v3
  database files (`test/core/app_database_*migration_test.dart`).
- `build.yaml` restricts code generation to the database file; build runs with
  `--force-jit` because of the Dart 3.10 pin.

## 6. Firebase (optional) [Verified]

- `core/firebase/firebase_initializer.dart`: `FirebaseInitializer` never throws,
  has a 20 s timeout, memoises a single attempt, returns `FirebaseStatus`.
- Started **in the background**; the first frame never waits.
- `firebase_providers.dart`: each service provider returns the Firebase adapter
  if `firebaseStatusProvider` reports available, else a `Noop*` implementation
  (`NoopAnalyticsService`, `NoopCrashReportingService`, `NoopRemoteConfigService`).
- SDK imports exist only in adapters (`firebase_analytics_service.dart`, …).
- Analytics: `GuardedAnalyticsService` enforces consent + an event whitelist
  (empty in production) + forbidden terms. Crash reports redact messages.
- Remote Config: defaults → last-known-valid (prefs) → fetched & validated;
  never throws; refresh after first frame.
- Environments: two Firebase projects (dev/prod), same app ID; native config
  files are git-ignored, injected per environment by CI; iOS build phase
  `ios/scripts/firebase_config.sh` copies `ios/Firebase/{dev,prod}/GoogleService-Info.plist`.
- **Not used** by Muslim Prayer: Firebase Auth, Firestore, Cloud Functions.
  NEON TOWER's patterns for these are new (designed in FIREBASE_ARCHITECTURE.md
  in the same style).

## 7. Error handling [Verified]

- Domain errors are `sealed class …Exception implements Exception` with
  `final class` subtypes (`prayer_exceptions.dart`).
- Outcome types instead of exceptions where the UI branches
  (`DeviceLocationOutcome` / `DeviceLocationSuccess`, matched with `case`).
- `AsyncValue` rendered with shared `AppLoadingView` / `AppErrorView` /
  `AppEmptyView` (`core/widgets/state_views.dart`).
- Global: `CrashErrorHandlers` installs `FlutterError.onError` and
  `PlatformDispatcher.onError`, reporting only with consent.
- Infrastructure failures degrade silently to defaults (`_safely`, Remote
  Config `refresh` returns current config).

## 8. Testing [Verified]

- `test/` mirrors `lib/` (`test/features/<feature>/{domain,data,presentation}`).
- `test/helpers/`: hand-written fakes per area (`firebase_fakes.dart`,
  `location_fakes.dart`, …) — **no mocking package**.
- `test/helpers/test_app.dart`: `testPreferences()` (mock prefs),
  `testOverrides()` (all platform seams faked, fixed clock, no ticking) and
  `testApp()` (the full app wired like `main()`).
- Fixtures under `test/fixtures/`; ARB consistency test; platform tests check
  Info.plist / manifest content (`test/platform/`).
- Integration tests only for App Store screenshots (Codemagic).

## 9. Lints [Verified] — `analysis_options.yaml`

`flutter_lints` + `strict-casts`, `strict-raw-types`, and rules:
`prefer_single_quotes, directives_ordering, prefer_final_locals,
prefer_const_constructors, prefer_const_declarations, unawaited_futures,
avoid_dynamic_calls, always_declare_return_types, sort_constructors_first,
use_super_parameters`. Generated l10n excluded.

## 10. CI/CD [Verified]

- `.github/workflows/ci.yml` (ubuntu, Flutter 3.38.10 via `subosito/flutter-action@v2`):
  pub get → gen-l10n diff check → `dart format --set-exit-if-changed lib test`
  → `flutter analyze` → `flutter test` → (Android build + permission guards).
  `concurrency` cancel-in-progress, `permissions: contents: read`.
- `.github/workflows/ios-build.yml` (macos-latest): `pod repo update`, optional
  prod plist from a base64 secret, `flutter build ios --release --no-codesign`,
  unsigned IPA + `Podfile.lock` artifacts.
- `codemagic.yaml`: `ios-testflight` (mac_mini_m2, flutter 3.38.10, xcode
  latest; groups `app_store_credentials` + `firebase`; tag `v*` trigger;
  analyze+test; `app-store-connect fetch-signing-files --create`; profile
  guard; `flutter build ipa --build-number=$BUILD_NUMBER`; Crashlytics dSYMs
  upload with timeout; publish to ASC, `submit_to_testflight: false`), plus
  manual `ios-screenshots` and `app-store-metadata` (fastlane).
- Podfile uses the CocoaPods CDN source only. iOS deployment target 15.0.

## 11. Reusable conventions for NEON TOWER

Adopt as-is: folder layout & layer rules; manual Riverpod providers; controller
naming; interface + `Noop` + Firebase adapter trio; background
`FirebaseInitializer`; dev/prod Firebase projects with git-ignored native
configs and the iOS copy script; Remote Config defaults → last-valid → remote;
consent-gated analytics with whitelist; sealed exceptions; shared state views;
`test_app.dart` + hand-written fakes; lint set; Flutter pin & CI structure;
Codemagic signing flow; docs-per-topic in `docs/`.

## 12. Differences to introduce for NEON TOWER

| Area | Muslim Prayer | NEON TOWER | Why |
|---|---|---|---|
| Platforms | Android + iOS | iOS only (`--platforms=ios`) | Requirement. No Android CI. |
| Real-time rendering | none | Ticker-driven `CustomPainter` + pure-Dart simulation | Game loop. |
| Infra code location | everything in `core/` | `infrastructure/` for SDK adapters, `shared/` for shared UI | Requested structure; infra is much larger (Auth, Firestore, Functions, StoreKit, audio, haptics) and the split makes "gameplay never imports infrastructure" checkable by a test. |
| Backend writes | none | Cloud Functions (wallet, IAP verification) | Server-authoritative economy. |
| Firebase services | Core, Analytics, Crashlytics, Remote Config | + Auth (anonymous), Firestore, Functions | Sync + verification. |
| Local DB | Drift for Quran data | Drift for wallet ledger / outbox / inventory | Transactions + migrations. |
| Ads | AdMob (google_mobile_ads) | AdMob **with mediation** (decided 2026-12-06, see ADS_PLAN.md) | Originally none in MVP; superseded. |
| Bottom tabs shell | yes | Probably not: game home → full-screen routes | Game UX; decided in Phase 1. |
| Localization | 6 languages incl. RTL | Same mechanism; start with en + fr | Lower scope; mechanism kept. |
| Architecture tests | none | Import-boundary test | Cheap guard for the separation rules. |
