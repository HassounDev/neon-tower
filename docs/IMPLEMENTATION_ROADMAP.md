# NEON TOWER — Implementation Roadmap

Consolidated on 2026-12-06: the remaining work is organised in **five major
phases** (2–6) instead of the original nine. Architecture and technology
decisions are unchanged (ARCHITECTURE.md).

## Execution rules (agreed 2026-12-06)

1. Keep the existing architecture and technology decisions; never restart or
   rewrite completed phases; preserve working features and existing tests.
2. Inside an approved phase, work through the subtasks autonomously; run
   `flutter analyze` and the tests after each milestone and fix issues before
   moving on.
3. Stop for approval **only** for a major architectural decision, activating a
   paid external service, a credential requirement, or a significant security
   risk.
4. Small, descriptive, logically separated Git commits. GitHub Actions and
   Codemagic stay in place.
5. All device testing through TestFlight; a TestFlight build at the end of
   each phase when applicable.
6. At the end of each phase: complete report, then wait for approval.

## Phases

| Phase | Status | Scope |
|---|---|---|
| **0** Audit & architecture | ✅ Done 2026-12-06 | Environment audit, Muslim Prayer analysis, architecture, CI/CD, Firebase and IAP designs |
| **1** Project foundation | ✅ Done 2026-12-06 | iOS-only Flutter project, architecture skeleton, theme, navigation, settings, tests, GitHub Actions, Codemagic, first TestFlight build 0.1.0 (3) |
| **2** Complete game experience | ✅ Accepted 2026-12-06 (TestFlight 0.2.0) | Core gameplay engine; rendering and animations; levels and world progression; Infinity Mode; local progression persistence; sound and haptics; complete playable game |
| **3** Economy & monetization | ✅ Accepted 2026-12-07 (Sandbox purchase verified end to end; remaining manual IAP tests in [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md)) | Coins and Gems wallet; earning and spending; Gems → Coins exchange; shop; Coins / Gems packs; combined bundles; promotional offers; Apple In-App Purchases; StoreKit Sandbox testing; server-side purchase verification |
| **4** Accounts, cloud sync & security | 🚧 Approved 2026-12-07 (P4-D1–D8); 4.1 merged; 4.2 and 4.3 on dev, to test; 4.4 and 4.6 written, not deployed; next 4.5 ([PHASE4_PLAN.md](PHASE4_PLAN.md)) | Sign in with Apple; safe migration from anonymous accounts; cloud wallet sync; cloud progress sync; App Check and backend security; account deletion. Missions / loyalty after these (P4-D8) |
| **5** Analytics & optimization | Planned | Firebase Analytics (consent-gated) and crash reporting; gameplay and economy balancing; performance optimization; retention metrics; security review; complete regression testing |
| **Ads** (parallel workstream) | 🚧 Ads.2 in `main` (test ads). Launch with **AdMob only** (2026-12-07; AppLovin closed to new publishers); Ads.3 (AdMob app + units) in progress ([ADS_PLAN.md](ADS_PLAN.md)) | AdMob with mediation (AdMob + AppLovin at launch), UMP consent and ATT, rewarded Second Chance, paced interstitials after results, remote configuration, diagnostics. Started 2026-12-06, parallel to Phase 3.8; supersedes the earlier "no AdMob before Phase 4" rule |
| **6** App Store launch | Planned | Final UI/UX polish; app icon and launch screen; App Store screenshots and metadata; privacy and compliance checks; TestFlight final acceptance; App Review submission; production release |

## Phase details

### Phase 2 — Complete game experience

| Deliverable | Acceptance criteria |
|---|---|
| Pure-Dart engine (`features/gameplay/domain`): moving block, drop, overlap and cut pieces, Perfect Stack with combo and width regrowth, scoring, difficulty curve, camera, fixed timestep, seeded RNG, domain events | Unit tests for every rule; deterministic replay test (same seed + same taps → same run) |
| Rendering (`features/gameplay/presentation`): Ticker game loop, `CustomPainter` with neon glow, falling pieces, particles, perfect flash, HUD, pause / resume, auto-pause on background | Widget tests drive full runs with a fake clock; no exceptions while painting |
| Levels (`features/levels`): worlds of hand-tuned levels (target height, width, speed, tolerance), 1–3 stars, sequential unlocks, level map, completion / failure flow | Catalog validity tests; unlock and star tests; every level winnable by a scripted perfect run in tests |
| Infinity Mode (`features/infinity`): endless run, best score with "new best" | Best score persists across restarts |
| Local persistence: level stars, best score, player statistics (`features/profile`) | Repository round-trip and corrupted-data tests |
| Sound (`infrastructure/audio`): original synthesized effects, one audio package behind `SoundService`; haptics; both follow Settings | Feedback gating tests; assets exist for every effect |
| TestFlight build | Playable on iPhone: home → levels / Infinity → results; smooth on device |

### Phase 3 — Economy & monetization

Local-first wallet (Drift ledger, idempotent entries), rewards for runs,
Gems → Coins exchange (10 Gems = 1,000 Coins), shop for cosmetics and boosters,
then Apple IAP (consumable packs, bundles, promotional products) with
**server-side verification**.

**Dependency to note:** server-side verification needs a backend before
Phase 4: Phase 3 therefore introduces the minimal Firebase foundation
(development / production projects, anonymous authentication and the
`verifyPurchase` Cloud Function). **Approval required before starting that
part:** creating the Firebase projects and enabling the Blaze (billing) plan;
App Store Connect Paid Applications Agreement, products and In-App Purchase
key (credentials).

### Workstream Ads — AdMob mediation

Decided 2026-12-06: AdMob with mediation starts now, in parallel to Phase 3.8
(Apple IAP, unchanged). It does not modify the economy or purchases. Steps
Ads.1–Ads.5 and the decisions to approve are in [ADS_PLAN.md](ADS_PLAN.md).
Production ads stay hard-disabled until launch approval (Phase 6).

### Phase 4 — Accounts, cloud sync & security

Re-prioritised on 2026-12-07 (owner): Sign in with Apple, safe migration
from anonymous accounts, cloud wallet and progress sync, App Check and
backend security first, so purchased currency and progress survive a
reinstall or a device change. Details and decisions in
[PHASE4_PLAN.md](PHASE4_PLAN.md). Production Firebase stays pending explicit
approval; production purchases stay off.

### Phase 5 — Analytics & optimization

Consent-gated Firebase Analytics and crash reporting (Muslim Prayer model),
balancing of difficulty and economy from data, device performance profiling
on TestFlight, retention metrics, security review (rules, functions, client),
full regression pass.

### Phase 6 — App Store launch

Final polish, app icon and launch screen, screenshots and metadata (store name
"Neon Tower Stack"), App Privacy and age rating, final TestFlight acceptance,
submission and release.

## Mapping from the original roadmap

| Original phase | New phase |
|---|---|
| 2 Core engine, 3 Game feel, 4 Modes | 2 |
| 5 Local economy (wallet, shop), 8 In-App Purchases | 3 |
| 5 Daily reward / missions, 6 Firebase foundation (auth, Remote Config), 7 Backend economy | 4 (minimal auth + `verifyPurchase` pulled into 3) |
| 6 Analytics + crash reporting | 5 |
| 9 Polish & store prep | 6 |

## Risks

| # | Risk | Likelihood / impact | Mitigation |
|---|---|---|---|
| R1 | No local iOS run (macOS 13, no Xcode) → slow feedback on feel/perf | Certain / High | Pure-Dart engine + widget tests; TestFlight build per phase; a newer Mac (macOS 15+) removes the constraint |
| R2 | Flutter pinned at 3.38 → older plugins (StoreKit plugin 0.4.13 vs 0.4.17) | Certain / Medium | Review missing fixes in Phase 3; test the IAP matrix on device |
| R3 | Cloud Functions require Blaze billing | Certain / Low cost | Budget alert; approval before activation (Phase 3) |
| R4 | Anonymous account lost on reinstall → purchased currency lost | Medium / High | Sign in with Apple linking in Phase 4, before launch |
| R5 | Offline balance tampering on modified devices | Low / Medium | Server caps; gems server-only; App Check |
| R6 | Canvas performance insufficient for particles/glow | Low / Medium | Profile on TestFlight; cap particles; Flame only as a fallback |
| R7 | Audio latency | Medium / Low | `SoundService` interface; low-latency player pool; verify on device |
| R8 | Paid Apps Agreement / tax not ready blocks IAP testing | Medium / Medium | Start the agreement before Phase 3 |
| R9 | App Review: currency/IAP rules, "copycat" concerns for a stacking game | Medium / Medium | Original art, levels/worlds, neon identity; no imitation of existing games |
| R10 | Codemagic / macOS Actions minutes | Medium / Low | Builds on demand or on tags |
| R12 | Ads hurt retention or break policy | Medium / Medium | Rewarded opt-in only; interstitial paced (1 per 3 runs) at natural breaks; remote kill switch ([ADS_PLAN.md](ADS_PLAN.md) §9) |
| R11 | `xcode: latest` changes under us (Xcode 27 broke the first builds) | Medium / Medium | Platform tests guard pod targets and UIScene; read release notes when a build breaks |
