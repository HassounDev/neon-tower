# NEON TOWER — Project Audit (Phase 0)

Audit date: 2026-12-06. Every value below was read from this machine with the
command shown; nothing is assumed.

Status legend used in all Phase 0 documents:
**[Verified]** observed on this machine / in the code · **[Proposed]** not yet
implemented · **[Manual]** requires an action by you in an external console ·
**[Not tested]** plausible but not yet exercised.

## 1. Machine

| Item | Value | Command |
|---|---|---|
| Model | MacBook Pro 2017 13" (`MacBookPro14,2`), Intel Core i5-7267U, 8 GB RAM | `sysctl hw.model machdep.cpu.brand_string hw.memsize` |
| macOS | 13.7.1 Ventura (22H221) — last macOS Apple supports on this model | `sw_vers` |
| Locale | `fr` (shell `LANG=en_US.UTF-8` set in `~/.zshrc`) | `flutter doctor -v` |

## 2. Toolchain

| Tool | Installed | Notes |
|---|---|---|
| Flutter | **3.38.10**, tag checkout at `~/development/flutter-3.38` (channel `[user-branch]`) | Same pin as Muslim Prayer. Intentional (see §4). |
| Dart | **3.10.9** (macos_x64) | Bundled with Flutter. |
| Xcode | **Not installed.** Active developer dir is `/Library/Developer/CommandLineTools` | `xcodebuild -version` fails; no `/Applications/Xcode*.app`. |
| iOS Simulators | **None** (`xcrun simctl` unavailable without Xcode) | |
| iOS devices | **None detected** (`flutter devices`) | |
| CocoaPods | 1.11.3 (doctor recommends 1.16.2) | Irrelevant while iOS builds run in the cloud. |
| Git | 2.31.1 | |
| GitHub CLI (`gh`) | **Not installed** | Optional; GitHub web UI is enough. |
| Firebase CLI | 15.36.0 (npm, nvm Node 20.19.4) | Usable for rules / functions / emulators. |
| Node.js | 20.19.4 | Cloud Functions runtime candidate (Node 20 / 22). |
| Java | Temurin 17.0.21 | Needed only for the Firestore emulator. |
| Ruby | 2.6.10 (system) | |
| Homebrew | 7.0.13 | |
| Android SDK | 36 (installed for Muslim Prayer) | Not needed by NEON TOWER (iOS only). |
| Flutter config | web/desktop disabled globally; `jdk-dir` set | |

## 3. `flutter doctor -v` summary

| Category | Result | Impact on NEON TOWER |
|---|---|---|
| Flutter | ⚠ unknown channel / upstream | Expected for a pinned tag checkout. **Do not run `flutter upgrade`.** |
| Android toolchain | ⚠ license status unknown | Not used by NEON TOWER. |
| Xcode | ✗ installation incomplete | **No local iOS build, run, simulator or StoreKit test is possible.** |
| CocoaPods | ⚠ out of date | Only relevant for local iOS builds (impossible here). |
| Connected device | ⚠ none | |
| Network resources | ✓ | |

## 4. Identified issues and constraints

### 4.1 Blocking constraint: no local iOS toolchain [Verified]

- Xcode 26 (mandatory for App Store uploads since 2026-04-28, per Muslim
  Prayer's `docs/SETUP.md`) needs a newer macOS than 13.7; Xcode is not installed.
- Consequences for an **iOS-only game**:
  - The game cannot be run on this Mac at all (no simulator, no device build).
  - Gameplay feel, frame pacing, haptics and audio latency can only be checked
    on a real iPhone through **TestFlight builds from Codemagic**.
  - StoreKit configuration files (local IAP testing in Xcode) are unavailable;
    IAP testing = Sandbox through TestFlight only.
- Mitigations (see ROADMAP risks): pure-Dart, fully unit-tested game simulation;
  widget/golden tests for rendering; the unsigned iOS build check in GitHub
  Actions; frequent TestFlight builds. A decision is requested on an optional
  local preview target (see the final report, approval #3).

### 4.2 Flutter pinned to 3.38.10 / Dart 3.10.9 [Verified]

Dart ≥ 3.11 binaries require macOS 14 (documented and verified in Muslim
Prayer `docs/SETUP.md`). NEON TOWER must use the same pin so that local
`analyze` / `test` keep working. Package versions are therefore capped.

Newest versions whose `environment` constraints accept Dart 3.10.9 / Flutter
3.38.10 (pub.dev API, 2026-12-06; constraint check only — full dependency
resolution **[Not tested]** until `flutter pub get` runs in the new project):

| Package | Latest | Newest usable on 3.38 |
|---|---|---|
| flutter_riverpod | 3.5.0 | 3.3.2 |
| go_router | 18.1.5 | 17.5.0 |
| shared_preferences | 2.5.6 | 2.5.5 |
| drift | 2.35.4 | 2.35.4 |
| in_app_purchase | 3.3.1 | 3.3.1 |
| in_app_purchase_storekit | 0.4.17 | 0.4.13 (StoreKit 2 is the default since 0.4.0) |
| firebase_core | 5.2.0 | 5.1.0 |
| firebase_auth | 7.1.0 | 7.0.1 |
| cloud_firestore | 7.2.0 | 7.1.0 |
| cloud_functions | 7.1.0 | 7.0.1 |
| firebase_analytics | 13.1.0 | 13.0.1 |
| firebase_remote_config | 7.1.0 | 7.0.1 |
| firebase_crashlytics | 6.1.0 | 6.0.1 |
| audioplayers | 6.8.1 | 6.7.1 |
| flame (comparison only) | 1.38.2 | 1.35.1 |

The overlapping rows match Muslim Prayer's own table, which validates the check.

### 4.3 Other findings

| # | Finding | Severity | Recommendation |
|---|---|---|---|
| 1 | Workspace folder is `~/Desktop/NEON TOWER ` — **trailing space** and spaces in the path. | Medium | Create the repository at a space-free path, e.g. `~/Desktop/neon-tower` (same style as `muslim-prayer`). Needs your approval. |
| 2 | 8 GB RAM, dual-core Intel. | Low | Fine for `analyze`/`test`; avoid running Android emulators alongside. |
| 3 | `gh` not installed. | Low | Optional: `brew install gh` (not done — no environment changes without approval). |
| 4 | CocoaPods 1.11.3 locally. | None today | Leave as is; CI images provide their own. |
| 5 | `~/Desktop/keystores` contains Android keystores. | Info | Unrelated to NEON TOWER; never referenced or copied. |
| 6 | Muslim Prayer working tree has untracked screenshot folders. | Info | Not touched. |

## 5. Environment changes

None were made. No tool was installed, upgraded or reconfigured. Muslim Prayer
was only read (no command that writes to it was run).
