# Puzzle Duel Client

> **PZD-79 — final owner-approved rules, 2026-12-27.** [Current canonical contract](docs/features/PZD-79-shared-geometric-resolver.md). All new Practice, Tournament and Wombo sessions use the V2 pattern-first geometric matcher: horizontal/vertical runs ≥3, square, L, T, S/Z, U, plus and monotone staircase (rotations/reflections). Valid subpatterns may clear inside irregular groups; arbitrary connected 4+ never qualifies by size alone. Every cell is playable: zero fixed obstacles in generators and authoritative state, not a visual mask. Match by Shape; unique simultaneous clear, existing directional shift, FIFO row entry and rescan. Preserve existing board sizes, initial stone counts, scoring and moves; Wombo alone has group-size and wave-based move bonuses. Fairness and public replay parity are verified for the integrated source; staging activation, device UAT and diagnostics are separate gates. No new product flag or legacy fallback for new sessions. Historical contracts, data and evidence below are version-specific, not current defaults.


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
