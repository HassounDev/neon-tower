# NEON TOWER

Neon block-stacking arcade game for iPhone (Flutter, iOS only).

Status: **Phase 1 — project foundation.** The app boots to a neon home menu
with settings; game modes, economy and backend come in later phases
(docs/IMPLEMENTATION_ROADMAP.md).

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
