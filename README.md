# Puzzle Duel Client

> **PZD-79 — current approved target / historical baseline below.** [Canonical shared rules](docs/features/PZD-79-shared-geometric-resolver.md). Owner decision (2026-12-26): new Tournament, Practice and Wombo sessions must use the same geometric pattern catalog: straight horizontal/vertical runs of at least 3; scalable filled squares, L, T, S/Z, U and plus, including rotation and reflection. No arbitrary 4+ component, isolated diagonal triple or corner triple. Match by Shape; clear unique cells, then existing directional shift and rescan. Wombo alone gets group-size and extra-move bonuses (8×8); existing Celestial spawn rows remain. Ranked retains its current score/turn economy and cannot activate until paired 10,000+ seeds per difficulty, replay parity and owner fairness approval. This is the approved target, not proof of live activation; existing versioned contracts and historical evidence must remain immutable.


Flutter/Flame iOS and Android client for Puzzle Duel.

## Layout

| Path | Role |
| --- | --- |
| `apps/mobile/` | Flutter application (`puzzle_duel_mobile`) |
| `packages/puzzle_duel_rules/` | Pure Dart rules + `gen-001.v1` generator |
| `docs/` | Blueprint, ADRs, contracts, engine reports |

## Toolchain (ADR-001)

- Flutter **3.50.0** / Dart **3.14.0**
- Flame **1.38.2**
- Design imports: `package:material_ui` (not deprecated `package:flutter/material.dart`)
- iOS minimum **15.0**, Android minSdk **24**

## Quick start

```bash
# Use Flutter 3.50.0 on PATH
cd packages/puzzle_duel_rules && dart test
cd ../../apps/mobile
flutter pub get
flutter analyze
flutter test
flutter run
```

Startup is guest-first and offline-capable. Local generator output is **not** a ranked score.

Playable board (PZD-23): choose Easy/Medium/Hard, select an offer, tap an empty cell. Animations present canonical `applyMove` results only.

Documentation and architecture decisions land through pull requests. Do not deploy or merge without review.

- Bootstrap: [docs/mobile/PZD-22-BOOTSTRAP.md](docs/mobile/PZD-22-BOOTSTRAP.md)
- Playable game: [docs/mobile/PZD-23-PLAYABLE-GAME.md](docs/mobile/PZD-23-PLAYABLE-GAME.md)
