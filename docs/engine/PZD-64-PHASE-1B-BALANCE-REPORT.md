# PZD-64 — Phase 1B Balance Report

**Harness:** `packages/puzzle_duel_rules/tool/practice_combo_sim.dart`  
**Evidence JSON:** `docs/engine/evidence/PZD-64-PHASE-1B-SIM.json` (full corpus)  
**Archives:** `PZD-64-PHASE-1B-SIM-FULL-10000-1000.json`, `PZD-64-PHASE-1B-SIM-SMOKE-500-100.json`  
**Seed cohort start:** `0` (identical for baseline and candidate)  
**Policies:** `randomLegal`, `greedyScore`, `skilledCombo` (stable tie-break; skilled maximizes `comboCount` then `scoreDelta`)

## Sample sizes (published)

| Cohort | Per difficulty | Status |
| --- | ---: | --- |
| Full corpus (this report) | initial **10_000**, games **1_000**/policy | Completed |
| Smoke archive | initial 500, games 100/policy | Completed earlier; directionally identical |

## Measurement definitions

- **Initial:** first position of each generated challenge; legal-move probe via authoritative `applyMove`.
- **Visited:** every in-progress position during a simulated game under the named policy.
- **Group combo:** `MoveApplied.comboCount` (sum of independent match groups).
- **Wave cascade proxy:** `MoveApplied.cascadeDepth` (legacy wave count).
- Generation latency: microseconds for `generateChallenge` / `generatePracticeComboChallenge`.

## Baseline — `gen-001.v1` (n=10k initial / 1k games)

### Initial

| Diff | Clear% | Combo2+ | Combo3+ | Combo4+ | Gen p95 µs |
| --- | ---: | ---: | ---: | ---: | ---: |
| Easy | 43.5 | **0.11** | 0.00 | 0.00 | 63 |
| Medium | 68.0 | **1.62** | 0.01 | 0.00 | 70 |
| Hard | 86.0 | **7.11** | 0.46 | 0.03 | 72 |

### Visited Easy

| Policy | Combo2+ | Combo3+ | Score p50 | Max combo max |
| --- | ---: | ---: | ---: | ---: |
| randomLegal | 5.60 | 0.23 | 300 | 3 |
| greedyScore | 0.20 | 0.00 | 1200 | 2 |
| skilledCombo | 0.20 | 0.00 | 1200 | 2 |

## Candidate — `gen-001.practice-combo.v1` (n=10k / 1k)

### Initial

| Diff | Clear% | Combo2+ | Combo3+ | Combo4+ | Combo5+ | Gen p95 µs |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Easy | **100** | **17.34** | 0.26 | 0.00 | 0.00 | 7178 |
| Medium | **100** | **42.67** | 4.25 | 0.04 | 0.00 | 11103 |
| Hard | **100** | **72.00** | 20.31 | 1.83 | 0.10 | 16294 |

Initial combo2+ lift vs baseline: Easy **~158×**, Medium **~26×**, Hard **~10×**.

### Visited

**Easy (25 moves):**

| Policy | Combo2+ | Combo3+ | Combo4+ | Score p50 | Max combo max |
| --- | ---: | ---: | ---: | ---: | ---: |
| randomLegal | 10.50 | 0.63 | 0.02 | 1300 | 4 |
| greedyScore | 0.89 | 0.01 | 0.00 | 2500 | 3 |
| skilledCombo | 0.89 | 0.01 | 0.00 | 2500 | 3 |

**Medium (22 moves):**

| Policy | Combo2+ | Combo3+ | Combo4+ | Score p50 | Max combo max |
| --- | ---: | ---: | ---: | ---: | ---: |
| randomLegal | 21.91 | 3.47 | 0.28 | 1300 | 4 |
| greedyScore | 2.32 | 0.26 | 0.00 | 2700 | 3 |
| skilledCombo | 2.32 | 0.26 | 0.00 | 2700 | 3 |

**Hard (20 moves):**

| Policy | Combo2+ | Combo3+ | Combo4+ | Combo5+ | Score p50 | Max combo max |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| randomLegal | **33.68** | **10.53** | 1.81 | 0.15 | 1200 | **6** |
| greedyScore | 4.27 | 1.09 | 0.14 | 0.01 | 3000 | 5 |
| skilledCombo | 4.27 | 1.09 | 0.14 | 0.01 | 3000 | 5 |

## Group-count vs wave-count

Visited group-combo2+ rates track cascade2+ closely in this corpus — multi-group single waves remain uncommon. Opportunity lift is primarily denser openings, longer budgets, and combo-aware board selection — not a counting illusion. `[1,2]→3×` semantics remain owner-correct for presentation when multi-group waves occur.

## Proposed targets vs full corpus

Owner hypothesis (visited): Easy 2+ 70–85%, Medium 55–70%, Hard 40–55%.

**Verdict:** **not met** for skilled/greedy visited play. Random Hard (33.7% 2+, 10.5% 3+) is the closest. Easy/Medium skilled visited 2+ remain ~1–2%.

### Recommendation

1. Ship candidate for physical Practice UAT — openings are dramatically more combo-capable; İNANILMAZ remains rare (Hard random max combo 6 in n=1000).
2. Revise visited skilled targets downward until mid-game density / offer work (e.g. Easy skilled 2+ **10–25%** next hypothesis).
3. Keep difficulty opening gradient (Hard initial 2+ ≫ Easy).
4. Never inflate combo counts to chase bands.

## Score comparability

Skilled Easy score p50 2500 vs baseline 1200 — populations incompatible. Record isolation by `gen-001.practice-combo.v1` is mandatory (implemented). Badge/sync allowlists still `gen-001.v1` only.

## Performance

Candidate generation p95 ≈ 7–16 ms on the development Mac (bounded ≤8 scored candidates). Not a physical 60/120 Hz claim. Premature no-legal terminals: **0** in reported full cohorts.

## Final UAT parameters

25/22/20 moves · 10/15/22 occupied · obstacles 1/2/4 · offers 3 · specials 0 · bonus 0.  
Flag: `PZD_PRACTICE_COMBO_FRIENDLY_ENABLED` staging ON / production OFF.
