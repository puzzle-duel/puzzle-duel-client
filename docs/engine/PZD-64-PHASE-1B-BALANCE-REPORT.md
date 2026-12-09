# PZD-64 — Phase 1B Balance Report

**Harness:** `packages/puzzle_duel_rules/tool/practice_combo_sim.dart`  
**Evidence JSON:** `docs/engine/evidence/PZD-64-PHASE-1B-SIM.json`  
**Seed cohort start:** `0` (identical for baseline and candidate)  
**Policies:** `randomLegal`, `greedyScore`, `skilledCombo` (stable tie-break; skilled maximizes `comboCount` then `scoreDelta`)

## Sample sizes

| Cohort | Per difficulty | Notes |
| --- | ---: | --- |
| Published smoke (this report body) | initial **500**, games **100**/policy | Completed; used for first balance read |
| Spec target / full corpus | initial **10_000**, games **1_000**/policy | Harness supports it; regenerate JSON with `--initial=10000 --games=1000` |

Never fabricate outcomes. Percentages below are from the completed smoke JSON unless marked otherwise.

## Measurement definitions

- **Initial:** first position of each generated challenge; legal-move probe via authoritative `applyMove`.
- **Visited:** every in-progress position during a simulated game under the named policy.
- **Group combo:** `MoveApplied.comboCount` (sum of independent match groups).
- **Wave cascade proxy:** `MoveApplied.cascadeDepth` (legacy wave count). Reporting both separates counting-change effects from true opportunity gains.
- Generation latency: microseconds wall time for `generateChallenge` / `generatePracticeComboChallenge`.

## Baseline — `gen-001.v1` (legacy profiles)

### Initial positions (n=500/difficulty)

| Diff | Clear% | Combo2+ (group) | Combo3+ | Cascade2+ (wave) | Gen p95 µs |
| --- | ---: | ---: | ---: | ---: | ---: |
| Easy | 43.2 | **0.2** | 0.0 | 0.2 | 107 |
| Medium | 71.6 | **1.0** | 0.0 | (see JSON) | 73 |
| Hard | 88.8 | **8.8** | 0.4 | (see JSON) | 99 |

### Visited positions — Easy (15-move games)

| Policy | Combo2+ | Combo3+ | Score p50 | Max combo p95 |
| --- | ---: | ---: | ---: | ---: |
| randomLegal | 5.33 | 0.07 | 300 | 2 |
| greedyScore | 0.20 | 0.00 | 1200 | 1 |
| skilledCombo | 0.20 | 0.00 | 1200 | 1 |

Baseline BRAVO+ opportunities are rare after the opening; skilled/greedy collapse toward single clears.

## Candidate — `gen-001.practice-combo.v1` (25/22/20 · 10/15/22)

### Initial positions (n=500/difficulty)

| Diff | Clear% | Combo2+ (group) | Combo3+ | Combo4+ | Combo5+ | Gen p95 µs |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Easy | **100** | **20.0** | 0.4 | 0.0 | 0.0 | 7745 |
| Medium | **100** | **44.2** | 4.4 | 0.0 | 0.0 | 11918 |
| Hard | **100** | **72.2** | 20.0 | 2.0 | 0.2 | 19313 |

Initial combo2+ lifts by roughly **100× / 44× / 8×** vs baseline Easy/Medium/Hard. Generation stays under ~20 ms p95 on the development Mac (not a physical device claim).

### Visited positions

**Easy (25 moves):**

| Policy | Combo2+ | Combo3+ | Score p50 | Max combo max |
| --- | ---: | ---: | ---: | ---: |
| randomLegal | 9.64 | 0.58 | 1200 | 3 |
| greedyScore | 1.12 | 0.04 | 2500 | 3 |
| skilledCombo | 1.12 | 0.04 | 2500 | 3 |

**Medium (22 moves):**

| Policy | Combo2+ | Combo3+ | Score p50 | Max combo max |
| --- | ---: | ---: | ---: | ---: |
| randomLegal | 19.53 | 2.73 | 1200 | 4 |
| greedyScore | 2.32 | 0.27 | 2700 | 3 |
| skilledCombo | 2.32 | 0.27 | 2700 | 3 |

**Hard (20 moves):**

| Policy | Combo2+ | Combo3+ | Combo4+ | Score p50 | Max combo max |
| --- | ---: | ---: | ---: | ---: | ---: |
| randomLegal | **36.25** | **12.15** | 2.20 | 1200 | **6** |
| greedyScore | 4.15 | 0.80 | 0.05 | 3000 | 4 |
| skilledCombo | 4.15 | 0.80 | 0.05 | 3000 | 4 |

Match-group-per-wave histogram remains dominated by `1` — most reward-combo gains vs baseline are from **more multi-wave cascades and denser boards**, not from re-labeling single groups. Hard random reaches realized combo **6** in the smoke corpus.

## Group-count vs wave-count

On equivalent traces, `pctVisitedCombo2plus_group` ≈ `pctVisitedCascade2plus_wave` in smoke for most cells because multi-group single waves are still uncommon. The `[1,2] → 3×` semantics are wired and unit-tested; they will matter more as multi-group waves appear. Do **not** treat the counting change alone as the opportunity lift.

## Ablation (qualitative from this candidate vs baseline)

| Lever | Observed effect |
| --- | --- |
| Longer move budgets (25/22/20) | Higher scores and more visited positions; more chances to find cascades |
| Higher occupancy (10/15/22) | Near-100% initial clear availability; large initial combo2+ lift |
| Combo-aware board selection | Concentrates first-move multi-clear setups (initial combo2+) |
| Group vs wave counting | Small incremental display effect in smoke; critical for owner `[1,2]=3×` UX |
| Specials / bonus | **Excluded** (0) |

A full factorial ablation grid is deferred; the harness can run profile variants by swapping the generate closure.

## Proposed opportunity targets vs smoke

Owner hypothesis (visited positions):

| Opportunity | Easy | Medium | Hard |
| --- | --- | --- | --- |
| 2+ | 70–85% | 55–70% | 40–55% |
| 3+ | 30–45% | 20–35% | 12–25% |

**Smoke verdict:** targets **not met** for skilled/greedy visited play. Random Hard approaches the Hard 2+ band (36%). Easy/Medium skilled visited 2+ remain ~1–2%.

### Recommendation

1. Ship candidate for **physical Practice UAT** — initial boards and random play already feel substantially more combo-friendly; Celestial tiers remain scarce enough that İNANILMAZ stays special (Hard random max 6 in n=100).
2. Revise visited targets downward for greedy/skilled until mid-game density / offer quality work (Phase 1B.1), e.g. Easy skilled 2+ **15–30%** as a next hypothesis.
3. Keep difficulty ordering: denser Hard opens with more combo2+ than Easy (72% vs 20% initial) — intentional accessibility gradient on openings, with Hard remaining strategically harder via board size / obstacles.
4. Do **not** inflate combo counts or weaken match rules to chase the original bands.

## Score comparability

Candidate score p50 (skilled Easy 2500 vs baseline 1200) confirms populations are **not** comparable. Record isolation by `gen-001.practice-combo.v1` is mandatory (implemented).

## Performance

| Generator | Diff | p50 µs | p95 µs | p99 µs |
| --- | --- | ---: | ---: | ---: |
| Legacy | Easy | 30 | 107 | 433 |
| Candidate | Easy | (see JSON) | 7745 | (see JSON) |
| Candidate | Hard | (see JSON) | 19313 | (see JSON) |

Candidate work is bounded (≤8 scored candidates). Not claimed as 60/120 Hz device proof — physical profiling remains **NOT_RUN**.

## Premature termination

Smoke: `prematureNoLegalMoveTerminals = 0` for all reported cohorts.

## Known limitations / deferred

- Full 10k/1k corpus regeneration after harness percentile fix (maxCascade sort).
- Mid-game density / state-aware offer policy (versioned) if UAT demands closer target bands.
- Backend allowlist for new generator sync.
- Tournament Phase 1C.
- Specials / bonus Phase 2.
- Physical iPhone/Android generation latency and feel UAT.

## Final candidate parameters (UAT)

Use the table in `PZD-64-PHASE-1B-COMBO-FRIENDLY-PRACTICE.md` (25/22/20 moves, 10/15/22 occupied, specials 0). Activation: `PZD_PRACTICE_COMBO_FRIENDLY_ENABLED` staging ON.
