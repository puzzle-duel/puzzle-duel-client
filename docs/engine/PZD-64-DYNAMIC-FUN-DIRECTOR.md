# PZD-64 — Phase 1B Candidate E: Dynamic Fun Director

> **PZD-79 — current approved target / historical baseline below.** [Canonical shared rules](https://github.com/puzzle-duel/puzzle-duel-client/blob/feature/pzd-79-shared-pattern-resolver/docs/features/PZD-79-shared-geometric-resolver.md). Owner decision (2026-12-26): new Tournament, Practice and Wombo sessions must use the same geometric pattern catalog: straight horizontal/vertical runs of at least 3; scalable filled squares, L, T, S/Z, U and plus, including rotation and reflection. No arbitrary 4+ component, isolated diagonal triple or corner triple. Match by Shape; clear unique cells, then existing directional shift and rescan. Wombo alone gets group-size and extra-move bonuses (8×8); existing Celestial spawn rows remain. Ranked retains its current score/turn economy and cannot activate until paired 10,000+ seeds per difficulty, replay parity and owner fairness approval. This is the approved target, not proof of live activation; existing versioned contracts and historical evidence must remain immutable.


**Status:** Implemented on `feature/PZD-64-gameplay-2` (client PR #92). Staging Practice default when Phase 1B flags are ON. Physical UAT **NOT_RUN**. No merge, deploy, production activation, Tournament cutover, or PZD-64 Done.

**Philosophy:** **Fun First, Mathematics Behind.** Mathematics supports enjoyment. Maximizing combo frequency, entropy, or uniformity alone is not the product objective.

**Owner context:** Physical Practice UAT of adaptive candidate C improved some combo trajectories but produced excessive consecutive same-color (especially green) supply. Owner approved Dynamic Fun Director architecture.

## Identities (immutable history)

| Candidate | Generator | Balance | Role |
| --- | --- | --- | --- |
| A | `gen-001.v1` | (legacy) | Legacy baseline |
| B | `gen-001.practice-combo.v1` | `practice.combo.balance.v1` | Fixed combo-friendly |
| C | `gen-001.practice-combo.adaptive.v1` | `practice.combo.adaptive.balance.v1` | Adaptive replenishment |
| D | `gen-001.practice-combo.adaptive-dense.v1` | `practice.combo.adaptive-dense.balance.v1` | Dense adaptive |
| **E** | **`gen-001.practice-combo.dynamic-fun.v1`** | **`practice.combo.dynamic-fun.balance.v1`** | **Dynamic Fun Director (staging default)** |

A/B/C/D outputs under their historical identities are never mutated.

## Immutable Practice budgets (unchanged)

| Parameter | Easy | Medium | Hard |
| --- | ---: | ---: | ---: |
| Board size | 5 | 6 | 7 |
| Base moves | 25 | 22 | 20 |
| Initial occupied | 10 | 15 | 22 |
| Obstacles | 1 | 2 | 4 |
| Offer slots | 3 | 3 | 3 |
| Specials | 0 | 0 | 0 |
| Bonus moves | 0 | 0 | 0 |

## Hard generator constraints

The generator must never:

- Modify the settled board
- Replace an unselected visible offer
- Alter a player's chosen stone
- Manufacture additional matches
- Guarantee a combo
- Grant extra moves
- Inject additional stones
- Manipulate scoring

Only the consumed offer slot may be replenished. Rejected moves leave pool/history unchanged.

## Architecture

Practice-only pure Dart policy in `practice_dynamic_fun_director.dart`.

### Board Opportunity Analyzer

Bounded authoritative `applyMove` probes on the settled board for each remaining pool piece:

- Shape counts / density relative to playable cells
- Near-match geometry (length-2 + empty extensions)
- Legal placements, immediate clears, multi-group / cascade outcomes
- Setup potential (existing `_setupPotential`)
- Visible offers and move budget

Color density alone is never treated as proof of a valid match.

### Color Director (owner-critical)

Hierarchical shape mixture:

| Feature | Weight |
| --- | ---: |
| Strategic matching potential | 30% |
| Dynamic rotation / underrepresentation | 25% |
| Board color density | 20% |
| Existing offer diversity | 15% |
| Stochastic exploration | 10% |

Decaying color-fatigue over the last 8 generated shapes (weight \(0.72^{age}\)). Comparability tolerance: absolute density delta ≤ 2 stones. When two colors have comparable density and meaningful strategic opportunity, the recently underrepresented color receives higher probability. Rotation is probabilistic, never a rigid green→purple→yellow cycle.

Shape ↔ player color: `circle`=green, `diamond`=purple, `triangle`=yellow.

### Direction Director

Per remaining piece (conditional on shape): immediate match, clear-and-shift / cascade, alternate meaningful placements, setup. Never changes the player's selected direction.

### Fun Director

Evaluation categories for regular stones (not new stone types):

| Category | Baseline weight |
| --- | ---: |
| Action | 30% |
| Setup | 35% |
| Surprise | 15% |
| Freedom | 20% |

Occupancy adapts smoothly: sparse → setup; crowded → action/clearing. Not scripted reward schedules; not account/ad personalized.

### Permutation pool

12-piece pool = 3 shapes × 4 directions, each unique piece once per complete cycle. Sample without replacement; next deterministic pool on exhaustion (PCG32 Fisher–Yates, domain-separated by session seed + cycle index). Initial three visible offers consume the same sequence (soft diversity preference, no fixed color order). Placeholders keep exact supply budget; live fills override like candidate C.

### Selection model

Quantized features on scale 0…1000. Piece utility blends Fun categories + diversity − repetition cost. Hierarchical:

\[
P(\text{shape},\text{direction}) = P(\text{shape}) \times P(\text{direction}\mid\text{shape})
\]

then ε-softmax over remaining inventory:

\[
P(s) = (1-\varepsilon)\,\mathrm{softmax}(\beta U(s)) + \varepsilon / |\text{pool}|
\]

| Difficulty | β | ε | Entropy target (monitor) |
| --- | ---: | ---: | ---: |
| Easy | 2.5 | 0.20 | 0.80 |
| Medium | 1.8 | 0.30 | 0.85 |
| Hard | 1.2 | 0.40 | 0.90 |

Generator-only capped log combo utility \(g(k)=\ln(1+\min(k,5))/\ln(6)\) — does **not** alter displayed combo, score, or outcomes. Soften β once when normalized remaining-pool entropy is far below target. Final single-candidate pool handled explicitly.

Color mixture and Fun mixture are hierarchical (not naively summed) to avoid double-counting opportunity/randomness.

## Determinism & replay

Round state accounts for session seed, generator/balance ids, turn index, pool inventory/cycle, recent generation history, offers, and board. `PracticeDynamicFunSupply` updates transactionally only on `MoveApplied`. `GameSession` and `practice_combo_sim.dart` share `applyPracticeDynamicFunMove`. Replay pins generator identity. Badge/personal-records allowlists still exclude new identities until compatibility approval. No backend migration.

## Activation & rollback

| Flag | Effect |
| --- | --- |
| `PZD_PRACTICE_COMBO_FRIENDLY_ENABLED=true` (default) ∧ staging ∧ `PZD_PRACTICE_DYNAMIC_FUN_ENABLED=true` (default) | Candidate **E** |
| Dynamic Fun `false`, combo-friendly `true` | Rollback to candidate **C** |
| Combo-friendly `false` | Legacy **A** (`gen-001.v1`) |
| Production | Always OFF |

Configs: `PracticeDynamicFunConfig`, `PracticeComboFriendlyConfig`. Tournament never enables these flags.

## Frozen presentation

Celestial Ascension WAV, crystal explosions, combo typography, BRAVO/HARİKA/EFSANE/İNANILMAZ, Progressive Haptics V2, native transport, match-group combo counting, scoring — **unchanged**.

## Evidence

- Unit / owner regressions: `packages/puzzle_duel_rules/test/practice_dynamic_fun_director_test.dart`
- Harness: `packages/puzzle_duel_rules/tool/practice_combo_sim.dart` (`E`, `E-uniform`, `E-color`, `E-color-dir`)
- Smoke / full JSON under `docs/engine/evidence/`
- Balance narrative: `docs/engine/PZD-64-PHASE-1B-BALANCE-REPORT.md`

## Explicit non-goals

Specials, bonus moves, Tournament generator, ranked score, production ON, merge, Done, board injection, guaranteed combo milestones.

## Phase 1D — Celestial Flow (2026-12-11)

Owner approved a new opt-in rules identity that transports exactly `MoveApplied.comboCount` FIFO rows after the player's cascades. This explicitly supersedes the no-board-injection constraint only for the new identity; candidate E remains immutable. See [PZD-64-CELESTIAL-FLOW.md](PZD-64-CELESTIAL-FLOW.md) for the binding rule, engineering decisions and integration gates. Isolated transport prototype, not live gameplay.
