# NEON TOWER — Implementation Roadmap [Proposed]

Estimates are working days for one developer, including tests and docs, with
iOS validation only through TestFlight. They are estimates, not commitments.

| Phase | Content | Depends on | Effort | Acceptance criteria |
|---|---|---|---|---|
| **0** Audit & architecture | This document set | — | done | Approved by you |
| **1** Project foundation | `flutter create --platforms=ios`, pins, lints, l10n (en, fr), `app/`, `core/`, `shared/` theme, router, settings, `test_app.dart`, import-rules test, `ci.yml`, `ios-build.yml`, `codemagic.yaml` | 0 | 3–4 | `analyze` clean, tests green locally and in CI, unsigned iOS build green in GitHub Actions |
| **2** Core engine | Pure-Dart `StackSimulation`, overlap, perfect detection, scoring, difficulty, camera, fixed timestep, seeded RNG; `GameScreen` + `StackPainter` + Ticker loop | 1 | 6–9 | ≥ 95% line coverage on `gameplay/domain`; deterministic replay test; golden tests of key frames |
| **3** Game feel + first TestFlight | Particles, falling pieces, sound (`SoundService`), haptics, pause/resume, signing setup in Codemagic | 2 + manual Apple setup | 4–6 | TestFlight build installs; 60 fps (120 on ProMotion) on a real iPhone over a 200-block run (Flutter performance overlay / DevTools); no audio lag noticed |
| **4** Modes | Levels (bundled JSON, goals, stars, unlocks), Infinity (best score) | 2 | 4–6 | All levels completable in tests via scripted taps; progress persists across restarts |
| **5** Local economy | Drift ledger + outbox, `WalletService` (credit, spend, convert 10 gems → 1,000 coins), rewards, daily reward, missions, inventory, shop (coins/gems items) — offline only | 2, 4 | 7–10 | Wallet invariants tested (no negative balances, idempotent entries); migration test v1; full offline loop playable |
| **6** Firebase foundation | Dev/prod projects, initializer, anonymous auth, Remote Config `GameConfig`, analytics + crash (consent), iOS plist script | 1, manual Firebase setup | 3–5 | App identical with and without plist; RC rejects invalid config; consent tests |
| **7** Backend economy | Functions (`claimRewards`, `convertGems`, `buyItem`), Firestore rules, emulator tests, `functions.yml`, client sync | 5, 6, Blaze plan | 6–9 | Rules tests deny client wallet writes; idempotency tests; offline → online sync reconciles |
| **8** In-App Purchases | Gateway, coordinator, `verifyPurchase`, notifications endpoint, shop IAP UI, sandbox test matrix | 7 + Paid Apps Agreement + products | 6–9 | Every case in IAP_ARCHITECTURE.md §5 passes on TestFlight; no double credit |
| **9** Polish & store prep | UX, accessibility, l10n review, privacy label, App Store metadata/screenshots, release workflow | all | 5–8 | Release-candidate build on TestFlight; checklist complete |

**Total: ≈ 44–66 working days.**

Parallelisable: phases 4 and 6 once 2 is done; Apple/Firebase manual setup can
start any time.

## Risks

| # | Risk | Likelihood / impact | Mitigation |
|---|---|---|---|
| R1 | No local iOS run (macOS 13, no Xcode) → slow feedback on feel/perf | Certain / High | Pure-Dart engine + goldens; frequent TestFlight builds; optional local preview target (decision); a newer Mac (macOS 15+) removes the constraint |
| R2 | Flutter pinned at 3.38 → older plugins (StoreKit plugin 0.4.13 vs 0.4.17) | Certain / Medium | Review missing fixes in Phase 8; test IAP matrix on device; unpin when hardware allows |
| R3 | Cloud Functions require Blaze billing | Certain / Low cost | Budget alert; Functions only for economy calls |
| R4 | Anonymous account lost on reinstall → purchased currency lost | Medium / High (support, reviews) | Sign in with Apple linking before or soon after launch |
| R5 | Offline balance tampering on modified devices | Low / Medium | Server caps; gems server-only; App Check |
| R6 | Canvas performance insufficient for particles/glow | Low / Medium | Profile in Phase 3; drawAtlas/pre-rendered glow; Flame as fallback |
| R7 | Audio latency with chosen package | Medium / Low | `SoundService` interface; measure on device in Phase 3 |
| R8 | Paid Apps Agreement / tax not ready blocks IAP testing | Medium / Medium | Start the agreement now |
| R9 | App Review: currency/IAP rules, "copycat" concerns for a stacking game | Medium / Medium | Original name, art and mechanics twists (levels, neon theme); no imitation of existing stacking games' look |
| R10 | Codemagic build minutes / macOS Actions minutes cost | Medium / Low | Tag-triggered builds; iOS check not on every PR |
| R11 | Workspace path with spaces/trailing space | Low / Medium | Repository at a space-free path |
