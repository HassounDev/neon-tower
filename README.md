# NEON TOWER

Neon block-stacking arcade game for iPhone (Flutter, iOS only).

Status: **Phase 3 — economy & monetization**, steps 3.1–3.5 implemented
(wallet, rewards, skins, Second Chance, shop, server-verified purchases,
Cloud Functions); backend activation and real products pending approval
(docs/PHASE3_PLAN.md).

Sound effects (`assets/sounds/`) are original: synthesized by
`python3 tool/generate_sounds.py`, no third-party licence.
Drift code: `dart run build_runner build --force-jit --delete-conflicting-outputs`.
Functions: `cd functions && npm ci && npm test` (emulator suite: `npm run test:emulator`, needs Java 21).

## Documentation

| Document | Content |
|---|---|
| [docs/PROJECT_AUDIT.md](docs/PROJECT_AUDIT.md) | Development environment audit |
| [docs/MUSLIM_PRAYER_ARCHITECTURE_ANALYSIS.md](docs/MUSLIM_PRAYER_ARCHITECTURE_ANALYSIS.md) | Reference architecture and conventions |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Project structure, layers, game engine design |
| [docs/CI_CD_ARCHITECTURE.md](docs/CI_CD_ARCHITECTURE.md) | GitHub Actions + Codemagic |
| [docs/FIREBASE_ARCHITECTURE.md](docs/FIREBASE_ARCHITECTURE.md) | Optional Firebase backend |
| [docs/IAP_ARCHITECTURE.md](docs/IAP_ARCHITECTURE.md) | Apple In-App Purchases |
| [docs/IMPLEMENTATION_ROADMAP.md](docs/IMPLEMENTATION_ROADMAP.md) | Phases, estimates, risks |
| [docs/APP_ICON_DESIGN.md](docs/APP_ICON_DESIGN.md) | App icon: design, origin, how to regenerate it |
| [docs/SETUP.md](docs/SETUP.md) | Toolchain and local commands |
| [docs/TESTFLIGHT_SETUP.md](docs/TESTFLIGHT_SETUP.md) | Manual Apple / Codemagic setup |

## Quick start

```bash
flutter pub get
flutter analyze
flutter test
```

Flutter is pinned to **3.38.10** (see docs/SETUP.md). iOS builds run in CI:
GitHub Actions (unsigned build check) and Codemagic (signed → TestFlight).
