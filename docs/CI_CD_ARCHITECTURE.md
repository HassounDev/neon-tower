# NEON TOWER — CI/CD Architecture [Proposed]

Mirrors Muslim Prayer's `.github/workflows/ci.yml`, `ios-build.yml` and
`codemagic.yaml` (read, not modified). No Android workflow. No credentials are
copied; every secret below must be created by you.

## 1. Constraint

No iOS build is possible on the development Mac (PROJECT_AUDIT.md §4.1). So:

- **GitHub Actions** = quality gate on every push/PR (ubuntu) + unsigned iOS
  compile check (macOS runner).
- **Codemagic or GitHub Actions** = signed builds, TestFlight, release
  candidates (GitHub added 2026-12-26, §2.5).

## 2. GitHub Actions

### 2.1 `ci.yml` — every push to `main`, every PR, manual

```yaml
name: CI
on: { push: { branches: [main] }, pull_request: {}, workflow_dispatch: {} }
concurrency: { group: ci-${{ github.ref }}, cancel-in-progress: true }
permissions: { contents: read }
env: { FLUTTER_VERSION: 3.38.10 }   # must match pubspec + docs/SETUP.md
jobs:
  validate:
    runs-on: ubuntu-latest
    timeout-minutes: 20
    steps:
      - uses: actions/checkout@v7
      - uses: subosito/flutter-action@v2
        with: { channel: stable, flutter-version: ${{ env.FLUTTER_VERSION }}, cache: true }
      - run: flutter --version
      - run: flutter pub get
      - name: Generated code is up to date
        run: |
          flutter gen-l10n
          dart run build_runner build --force-jit --delete-conflicting-outputs
          git diff --exit-code -- lib
      - run: dart format --output=none --set-exit-if-changed lib test
      - run: flutter analyze
      - name: Unit, widget and architecture tests
        run: flutter test --exclude-tags golden --coverage
      - uses: actions/upload-artifact@v7
        with: { name: coverage, path: coverage/lcov.info, retention-days: 7 }
```

Quality checks included: generated-code drift, format, analyze (strict lints),
architecture import rules (a test), coverage artifact. Golden tests are tagged
and run on macOS only (font rendering differs on Linux).

### 2.2 `ios-build.yml` — unsigned iOS compile check

Same as Muslim Prayer: `macos-latest`, Flutter 3.38.10, `pod repo update`,
optional prod plist from `FIREBASE_IOS_PROD_PLIST_B64`,
`flutter build ios --release --no-codesign`, upload unsigned IPA + `Podfile.lock`,
plus `flutter test --tags golden`.
Cost note (from Muslim Prayer): macOS minutes count 10× on private repos.
Recommendation: run on `main` pushes and manually, not on every PR.

### 2.3 `functions.yml` — Cloud Functions & rules (when `functions/` exists)

`ubuntu-latest`, Node 20/22: `npm ci`, lint, `tsc --noEmit`, unit tests,
`firebase emulators:exec --only firestore,functions "npm test"` (needs Java 17
via `actions/setup-java@v6`). No deploy from CI in the MVP (deploys are manual
with your Firebase CLI login) — automated deploy can come later with a
dedicated, least-privilege service account.

### 2.4 GitHub secrets

Decided 2026-12-26: the Apple signing values also go to GitHub, because
Codemagic's free minutes are not enough. This replaces "Apple credentials never
go to GitHub".

| Secret | Used by | Required |
|---|---|---|
| `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_KEY_IDENTIFIER`, `APP_STORE_CONNECT_PRIVATE_KEY`, `CERTIFICATE_PRIVATE_KEY` | ios-signed | Yes |
| `FIREBASE_IOS_DEV_PLIST_B64` | ios-signed (TestFlight) | Without it the build has no Firebase |
| `FIREBASE_IOS_PROD_PLIST_B64` | ios-signed (release), ios-build | Without it the build has no Firebase |

### 2.5 Signed builds

| Workflow | Trigger | Backend |
|---|---|---|
| `ios-testflight.yml` | manual | dev |
| `ios-release.yml` | manual | prod |

Both call `ios-signed.yml`, which does the same as `codemagic.yaml`: change them
together. Pull requests can't start them, and only people who can write to this
repository can. The repository is public, so its logs are too: no secret is
printed and the IPA is not kept. Each build leaves the record
`ios-build-<version>-<number>` for 90 days; `/publish-app-store` reads it to
refuse development builds. `v*` tags start Codemagic only.

## 3. Codemagic

### 3.1 Workflows

| Workflow | Trigger | Does |
|---|---|---|
| `ios-testflight` | tag `v*` or manual | pub get, analyze, test, Firebase plist (dev or prod by var), signing via ASC API, `flutter build ipa` with the date as build number, upload dSYMs (optional), publish to App Store Connect (internal TestFlight) |
| `ios-release` | manual only | Same build with prod config and `APP_ENV=prod`; uploads to ASC; **never** submits for review (`submit_to_app_store: false`) — submission stays a manual step in App Store Connect |

Skeleton (adapted from Muslim Prayer):

```yaml
workflows:
  ios-testflight:
    name: iOS → TestFlight
    instance_type: mac_mini_m2
    max_build_duration: 60
    environment:
      flutter: 3.38.10
      xcode: latest
      cocoapods: default
      groups: [neon_tower_app_store, neon_tower_firebase]
      vars:
        BUNDLE_ID: com.allcomp.neontower   # proposal, pending your approval
        FIREBASE_TARGET: dev               # dev builds for TestFlight testing of sandbox IAP
    triggering: { events: [tag], tag_patterns: [{ pattern: 'v*' }] }
    scripts:
      - name: Install dependencies
        script: flutter pub get && pod repo update
      - name: Analyze and test
        script: flutter analyze && flutter test --exclude-tags golden
      - name: Firebase config (optional)
        script: |   # decode FIREBASE_IOS_${TARGET}_PLIST_B64 into ios/Firebase/<target>/ if present
      - name: Code signing
        script: |
          set -euo pipefail
          keychain initialize
          app-store-connect fetch-signing-files "$BUNDLE_ID" --type IOS_APP_STORE --create
          keychain add-certificates
          xcode-project use-profiles
          grep -qF "$BUNDLE_ID" /Users/builder/export_options.plist
      - name: Build IPA
        script: flutter build ipa --release --build-number="$(date -u +%y%m%d%H%M)" --dart-define=APP_ENV="$FIREBASE_TARGET" --export-options-plist=/Users/builder/export_options.plist
    artifacts: [build/ios/ipa/*.ipa, /tmp/xcodebuild_logs/*.log]
    publishing:
      app_store_connect:
        api_key: $APP_STORE_CONNECT_PRIVATE_KEY
        key_id: $APP_STORE_CONNECT_KEY_IDENTIFIER
        issuer_id: $APP_STORE_CONNECT_ISSUER_ID
        submit_to_testflight: false
```

### 3.2 Codemagic environment groups (create in Codemagic UI, never in git)

| Group | Variable | Content | Notes |
|---|---|---|---|
| `neon_tower_app_store` | `APP_STORE_CONNECT_ISSUER_ID` | ASC API issuer | [Manual] |
| | `APP_STORE_CONNECT_KEY_IDENTIFIER` | API key ID | [Manual] Recommend a **new** API key (App Manager role) so it can be revoked independently of Muslim Prayer. |
| | `APP_STORE_CONNECT_PRIVATE_KEY` | `.p8` content | Secret |
| | `CERTIFICATE_PRIVATE_KEY` | RSA key for the Apple Distribution certificate | Your choice: reuse Muslim Prayer's certificate key (one distribution cert can sign several apps) or create a new one. |
| `neon_tower_firebase` | `FIREBASE_IOS_DEV_PLIST_B64`, `FIREBASE_IOS_PROD_PLIST_B64` | base64 of the plists | Client config, still kept out of git. |

### 3.3 Build & release process

1. Feature branch → PR → `CI` green (format, analyze, tests).
2. Merge to `main` → `CI` + `iOS build check`.
3. Tag `v0.x.y` → Codemagic `ios-testflight` → internal TestFlight → device
   checklist (feel, 60/120 fps, haptics, sound, IAP sandbox).
4. Release candidate: manual `ios-release` → TestFlight → App Store Connect
   version, metadata (the `publish-app-store` workflow/skill can help), manual
   submit.

Versioning: `pubspec` `version: x.y.z+n`; both services replace the build number
with the UTC date and time (`2612261015`), so it always goes up.

## 4. Manual setup [Manual]

1. Register bundle ID (developer.apple.com) with the **In-App Purchase**
   capability.
2. Create the app record in App Store Connect.
3. ASC API key (Users and Access → Integrations).
4. Connect the new GitHub repository in Codemagic; create the two groups.
5. Separately (for IAP verification, not CI): an **In-App Purchase key** in
   App Store Connect for the App Store Server API (see IAP_ARCHITECTURE.md).
