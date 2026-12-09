# PZD-64 — Phase 1B: Combo-Friendly Practice Engine & Generator

**Status:** Implemented on `feature/PZD-64-gameplay-2` (client PR #92). Physical Phase 1B UAT **NOT_RUN**. No merge, deploy, production activation, Tournament cutover, or PZD-64 Done.

**Starting tip before this phase:** `dacbffa634af8af30141a9bc97078b59d75bb5e7` (Phase 1A native haptics hotfix).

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

## Practice generator identity

| Field | Value |
| --- | --- |
| Generator id | `gen-001.practice-combo.v1` (`kPracticeComboGeneratorV1`) |
| Balance label | `practice.combo.balance.v1` |
| Rules version | `core-001.v2` (no new core rules version) |
| Specials / bonus | **0 / 0** |

`gen-001.v1` output for the same seed remains byte-stable. The Practice path is separately identifiable and never mutates the accepted generator enum.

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

`PracticeComboFriendlyConfig` / `--dart-define=PZD_PRACTICE_COMBO_FRIENDLY_ENABLED` (default **true**) ∧ staging diagnostic environment.

- Staging UAT: ON (with Celestial feedback flag independent).
- Production: OFF even if define is accidentally true.
- Rollback: define `false` → legacy `gen-001.v1` Practice.
- Round start pins generator identity for records / replay.
- Tournament never passes `practiceComboFriendly: true`.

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
