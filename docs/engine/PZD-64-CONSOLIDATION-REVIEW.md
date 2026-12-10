# PZD-64 consolidation + independent v4 review

Date: 2026-12-08. Branch: `feature/PZD-64-gameplay-2`.

## Parallel TypeScript overwrite check

- Single modular tree: `src/engine/core001v4/{types,failure,match,effects,shift,placement,bonus,parse,resolution,replay,index}.mts`
- No leftover monolith `engine.mts`
- ENG-04/05 covered in both `core001v4.test.mts` and `parity_fixtures.test.mts` (intentional duplicate coverage, not conflicting implementations)
- Hardcoded machine-absolute fixture paths removed; CI uses in-repo mirrored ENG fixtures (byte SHA match to client)

## Dart ↔ TypeScript API surface

| Surface | Dart | TypeScript |
| --- | --- | --- |
| `applyMoveV4` / `applyMove` | yes | yes (+ alias) |
| `replay` | yes (`replayV4`) | yes (`replay` with parse fence) |
| `gen-001.v2` | yes | **not ported** |
| ENG-04 oracle | 300 | 300 |
| ENG-05 oracle | 800 | 800 |

## Unresolved (not PR blockers)

1. TS `gen-001.v2` generator not ported
2. Full Stage-D binary Dart↔TS v4 corpus runner not wired
3. Owner gates O1–O7 (scoreEpoch, yellow silhouette, series 3E/2M/1H confirm, 10k balance, energy bar, flag/cutover, audio)
4. Physical Log Gönder / device UAT NOT_RUN
5. Capability flag remains OFF; ranked still core-001.v3

## Explicit non-actions

No merge, deploy, migration apply, or `PZD_GAMEPLAY2_ENABLED` activation.
