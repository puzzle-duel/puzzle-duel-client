# PZD-64 — Phase 1B: Combo-Friendly Practice Engine & Generator

> **PZD-79 — final owner-approved rules, 2026-12-27.** [Current canonical contract](../../docs/features/PZD-79-shared-geometric-resolver.md). All new Practice, Tournament and Wombo sessions use the V2 pattern-first geometric matcher: horizontal/vertical runs ≥3, square, L, T, S/Z, U, plus and monotone staircase (rotations/reflections). Valid subpatterns may clear inside irregular groups; arbitrary connected 4+ never qualifies by size alone. Every cell is playable: zero fixed obstacles in generators and authoritative state, not a visual mask. Match by Shape; unique simultaneous clear, existing directional shift, FIFO row entry and rescan. Preserve existing board sizes, initial stone counts, scoring and moves; Wombo alone has group-size and wave-based move bonuses. Fairness and public replay parity are verified for the integrated source; staging activation, device UAT and diagnostics are separate gates. No new product flag or legacy fallback for new sessions. Historical contracts, data and evidence below are version-specific, not current defaults.


**Status:** Dynamic Fun Director (candidate **E**) on `feature/PZD-64-gameplay-2` (client PR #92). A/B/C/D identities and evidence preserved. Staging Practice defaults to **E**; rollback to **C** or legacy **A** via dart-defines. Physical Phase 1B UAT **NOT_RUN**. No merge, deploy, production activation, Tournament cutover, or PZD-64 Done.

**Design:** [`PZD-64-DYNAMIC-FUN-DIRECTOR.md`](PZD-64-DYNAMIC-FUN-DIRECTOR.md).

**Prior tip (fixed B evidence):** `7a67069ae7b37d731835618eb74017e0ffb073c2`.

## Owner Phase 1A physical UAT (recorded)

Owner-approved on a real iPhone for production Practice Celestial Impact V2:

| Surface | Result |
| --- | --- |
| Celestial Ascension audio | PASS |
| Crystal explosion animations | PASS |
| Combo typography / escalation | PASS |
| Progressive Haptics V2 (native transport) | PASS |

Owner described the Practice feedback experience as flawless. **These presentation systems are frozen** for Phase 1B — no redesign, retune, or asset regeneration.

## Objective

Increase meaningful combo opportunities during ordinary Practice while keeping strategic play and the frozen Celestial feedback intact. Special stones, bonus moves, Tournament, ranked score, and production activation remain deferred.

## Combo semantics (owner-approved)

Physical cascade depth and reward combo count are separated:

| Term | Definition |
| --- | --- |
| `cascadeDepth` | Number of completed physical match-clear-shift waves |
| `matchGroupCount` | Independent valid match groups in one wave |
| `comboCount` | Sum of `matchGroupCount` across waves of the accepted move |

For each authoritative clear wave: `comboCount += matchGroupCount`.

Example: groups-by-wave `[1, 2]` → cascade depth **2**, reward combo **3** (HARİKA), not 2×.

### Match-group identity

Implemented in `scanMatchGroups` (`match_shift.dart`):

- Maximal orthogonal runs of length ≥ 3 are candidates.
- Runs sharing any cleared cell are union-find merged into one group.
- Disjoint valid groups remain independent even when cells merely touch.
- Cleared cells remain the unique union used by physical clear/shift.
- No phantom matches; no extra clear/shift solely for display.
- Deterministic row-major cleared ordering preserved.

`WaveResult.matchGroupCount` is carried on the authoritative trace (omitted from `toJson` so legacy fixtures stay byte-stable). `MoveApplied.comboCount` / `cumulativeComboByWave` are presentation reward APIs. **Scoring still uses cascade depth × unique cleared cells** — unchanged.

Tournament wave-based presentation is untouched (Tournament does not use the Practice Celestial adapter).

## Practice generator identities

| Candidate | Generator id | Role |
| --- | --- | --- |
| A | `gen-001.v1` | Legacy baseline |
| B | `gen-001.practice-combo.v1` | Fixed-supply Phase 1B (preserved) |
| C | `gen-001.practice-combo.adaptive.v1` | Adaptive replenishment (rollback) |
| D | `gen-001.practice-combo.adaptive-dense.v1` | Adaptive + denser occupancy experiment |
| **E** | **`gen-001.practice-combo.dynamic-fun.v1`** | **Staging UAT — Dynamic Fun Director** |

Rules version remains `core-001.v2`. Specials / bonus = **0 / 0**. Legacy `gen-001.v1` byte-stable. A/B/C/D outputs under historical identities are never mutated.

### Adaptive replenishment (C/D)

Authoritative transition: `applyPracticeAdaptiveMove` (shared by sim + `GameSession`).

1. Resolve placement/cascade/score via `applyMove`.
2. Replace **only** the consumed offer using a bounded 12-piece (shape×direction) evaluation on the settled board.
3. Never mutate the two remaining offers; never alter the board to invent combos; never grant extra moves.
4. Deterministic RNG from `sessionSeed ^ turnsUsed ^ offerIndex`.
5. Mixture pick among top-3 scored candidates (not always greedy); early/dense diversifies, sparse restores combo-capable stones.
6. `futurePieces` placeholders keep exact base supply budget; live fill is adaptive.

### Dynamic Fun Director (E)

Authoritative transition: `applyPracticeDynamicFunMove` + transactional `PracticeDynamicFunSupply` (shared by sim + `GameSession`).

See [`PZD-64-DYNAMIC-FUN-DIRECTOR.md`](PZD-64-DYNAMIC-FUN-DIRECTOR.md): permutation pool, Color/Direction/Fun directors, hierarchical ε-softmax, owner color-rotation regressions. Fun First, Mathematics Behind.

### Candidate balance profiles (initial)

| Parameter | Easy | Medium | Hard |
| --- | ---: | ---: | ---: |
| Board size | 5 | 6 | 7 |
| Move limit | 25 | 22 | 20 |
| Occupied regular cells | 10 | 15 | 22 |
| Obstacles | 1 | 2 | 4 |
| Offer slots | 3 | 3 | 3 |

Compared with legacy `DifficultyProfile` budgets 15/12/10 and occupied 6/10/16.

### Algorithm

`generatePracticeComboChallenge`:

1. Domain-salted PCG32 distinct from gen-001.v1 / gen-001.v2.
2. Bounded candidate boards (default 8 candidates / 256 board attempts).
3. Fixed supply length `moveLimit + 2` (exactly three live offers; no specials).
4. Authoritative `applyMove` probes score first-move clear / multi-group / cascade potential.
5. Deterministic tie-break by candidate index; first valid board is always a fallback when scoring ties or search is tight.
6. Rejects illegal initial states (unresolved matches, empty playable, offer/supply contract).

No state-aware mid-round offer replacement in Phase 1B — fixed supply only.

## Activation

`PracticeComboFriendlyConfig` + `PracticeDynamicFunConfig` (both default **true** at compile time) ∧ staging diagnostic environment.

- Staging UAT: **E** ON (Celestial feedback flag independent).
- Production: OFF even if defines are accidentally true.
- Rollback to **C**: `--dart-define=PZD_PRACTICE_DYNAMIC_FUN_ENABLED=false`.
- Rollback to legacy **A**: `--dart-define=PZD_PRACTICE_COMBO_FRIENDLY_ENABLED=false`.
- Round start pins generator identity for records / replay.
- Tournament never passes `practiceComboFriendly` / `practiceDynamicFun`.

## Practice integration

- `GameSession.startRound(practiceComboFriendly: …)` selects generator and pins `generatorVersionId` / `balanceLabel`.
- `practice_flow.dart` records the **actual** session generator identity (no hard-coded `gen-001.v1` for the new path).
- Badge ledger skips unsupported generators (`BadgeMilestones.supportedPracticeGenerators` remains `{gen-001.v1}`) to prevent practice_master / loyalty inflation.
- Personal-records sync allowlist remains `gen-001.v1` — new-balance records stay local-isolated until backend allowlist + owner approval.
- Celestial Practice adapter consumes `cumulativeComboByWave` for audio / haptic / headline tiers; physical wave identity remains the dedupe key; one cue per physical wave.

### Celestial tier mapping (unchanged assets)

| Cumulative combo | Tier |
| ---: | --- |
| 1 | Normal impact |
| 2 | BRAVO |
| 3 | HARİKA |
| 4 | EFSANE |
| 5+ | İNANILMAZ |

## Records / compatibility

- Historical `gen-001.v1` personal bests preserved (keyed by difficulty|rules|generator).
- New scores are **not** score-comparable; never overwrite legacy Bests.
- Guest local records store the new generator id.
- Authenticated sync of new-balance Practice to backend is **blocked** until allowlist update (documented gate).
- No staging DB migration / ranked backend change in this task.

## Evidence

- Harness: `packages/puzzle_duel_rules/tool/practice_combo_sim.dart`
- Machine-readable: `docs/engine/evidence/PZD-64-PHASE-1B-SIM.json`
- Balance narrative: `docs/engine/PZD-64-PHASE-1B-BALANCE-REPORT.md`

## Explicit non-goals (still deferred)

Joker, Bomb, Lightning, Multiplier, bonus moves, energy, Tournament generator/presentation, ranked score changes, production flag ON, merge to main, PZD-64 Done.

## Observability

No new LogCode / diagnostic event. No change to Log Gönder, Inspector allowlists, or Crash Test. Instrumentation impact: none beyond existing Practice screen breadcrumbs.

## Current PZD-79 routing (superseding historic gameplay numbers)

New Practice and Tournament display Easy 7×7/21, Medium 6×6/18 and Hard 5×5/15; 22/15/10 initial stones respectively, zero obstacles. The final Practice Celestial wrapper overrides historical base-generator turn labels. Shared V2 scanning applies to initial generation, probes, actual clear and FIFO seam rows, not only the renderer. No new product toggle or old rules fallback; retain immutable historical fixtures. See the canonical contract above.
