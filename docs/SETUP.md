# Development environment

Verified 2026-12-06 on the development Mac (details: PROJECT_AUDIT.md).

| | |
|---|---|
| Machine | MacBook Pro 2017 (Intel i5, 8 GB), macOS 13.7.1 |
| Flutter / Dart | **3.38.10 / 3.10.9**, pinned (`~/development/flutter-3.38`) |
| Xcode | not available → **no local iOS build or run** |

- Dart ≥ 3.11 does not start on macOS 13, so Flutter stays on 3.38.10 (same
  pin as Muslim Prayer). **Do not run `flutter upgrade`.** The same version is
  pinned in `pubspec.yaml`, `.github/workflows/*.yml` and `codemagic.yaml`
  (a test checks they agree).
- iOS only, iPhone only, portrait, iOS 15.0 minimum. No Android target.
- Device testing (gameplay, UI, performance, sound, haptics, IAP sandbox) is
  done exclusively on TestFlight builds from Codemagic
  (TESTFLIGHT_SETUP.md).

## Local commands

```bash
flutter pub get
dart format lib test
flutter analyze
flutter test
```

`flutter run` cannot target anything on this Mac (no simulator, no device
support without Xcode). The GitHub Actions *iOS build check* proves the iOS
project compiles; Codemagic produces signed builds.

## Package versions usable on Flutter 3.38.10

Checked against pub.dev on 2026-12-06 (newest version whose constraints accept
Dart 3.10.9 / Flutter 3.38.10):

| Package | Used from | Newest usable |
|---|---|---|
| flutter_riverpod | Phase 1 | 3.3.2 |
| go_router | Phase 1 | 17.5.0 |
| shared_preferences | Phase 1 | 2.5.5 |
| intl | Phase 1 | 0.20.2 (pinned by flutter_localizations) |
| drift | Phase 3 | 2.35.4 |
| firebase_core / auth (Phase 3), remote_config (4), analytics / crashlytics (5) | Phases 3–5 | 5.1.0 / 7.0.1 / 13.0.1 / 7.0.1 / 6.0.1 |
| cloud_functions (Phase 3) / cloud_firestore (Phase 4) | Phases 3–4 | 7.1.0 / 7.0.1 |
| in_app_purchase / in_app_purchase_storekit | Phase 3 | 3.3.1 / 0.4.13 |
