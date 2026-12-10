# PZD-64 — Phase 1B Balance Report (Adaptive Remediation)

**Harness:** `packages/puzzle_duel_rules/tool/practice_combo_sim.dart`  
**Prior fixed-B corpus (preserved):** `docs/engine/evidence/PZD-64-PHASE-1B-SIM-FULL-10000-1000.json` @ `7a67069`  
**Adaptive smoke:** `PZD-64-PHASE-1B-ADAPTIVE-SMOKE.json`, `…-SMOKE2.json`  
**Adaptive full (n=10_000 initial / 1_000 games):** `PZD-64-PHASE-1B-ADAPTIVE-FULL.json` ✅

## Rejection of initial-only acceptance

Fixed candidate B lifted **initial** combo2+ dramatically (Easy 0.11%→17.34%) but **visited skilled** combo2+ stayed ~0.9–4.3%. Phase 1B is **not** accepted on openings alone.

## Candidates

| ID | Identity | Notes |
| --- | --- | --- |
| A | `gen-001.v1` | Legacy |
| B | `gen-001.practice-combo.v1` | Fixed supply; preserved baseline |
| C | `gen-001.practice-combo.adaptive.v1` | Adaptive replenishment; staging default |
| D | `…adaptive-dense.v1` | Adaptive + occupied 12/17/20 |

Policies: `randomLegal`, `greedyScore`, `skilledCombo` (immediate), `setupAware` (1-ply setup, no hidden supply).

## Smoke (n=150 initial / 40 games) — first A/B/C/D pass

Visited combo2+ (selected):

| Cand | Diff | random mid2+ | setupAware vis2+ | games w/ 2+ (setup) |
| --- | --- | ---: | ---: | ---: |
| A | Easy | 2.5% | 0.0% | 0% |
| B | Easy | 6.3% | 1.2% | 30% |
| C | Easy | **14.4%** | 0.6% | 15% |
| D | Easy | 8.1% | 1.2% | 30% |
| C | Hard | **32.9%** | 4.5% | 85% |

Adaptive helps **random** mid-game continuity. Greedy/setupAware trajectories still collapse mid/late opportunity toward ~0% after early clears (board depletion).

## Smoke2 after replenish retune (C/D, n=120/50)

| Cand | Diff | random vis2+ | random mid2+ | setupAware vis2+ | setupAware games2+ |
| --- | --- | ---: | ---: | ---: | ---: |
| C | Easy | 12.3% | 11.2% | 0.7% | 18% |
| C | Medium | 22.2% | 14.3% | 2.3% | 46% |
| C | Hard | 40.1% | 32.3% | 4.5% | 84% |
| D | Easy | 16.3% | 15.0% | 1.3% | 32% |
| D | Hard | 35.5% | 25.7% | 3.6% | 70% |

### Intermediate targets (setupAware visited 2+)

Hypothesis: Easy 25–40%, Medium 20–35%, Hard 15–25%.

**Smoke verdict: NOT MET** for setupAware. Random Hard approaches/exceeds Hard band; Easy/Medium random mid improves vs B but setupAware remains far below.

Original Phase 1B bands (70–85% Easy etc.) also **not met** — not redefined.

## Full corpus (10k / 1k, seed cohort 0)

### Initial combo2+

| Cand | Easy | Medium | Hard |
| --- | ---: | ---: | ---: |
| A | 0.11 | 1.62 | 7.11 |
| B | 17.34 | 42.67 | 72.00 |
| C | 17.06 | 42.77 | 72.49 |
| D | 34.16 | 58.50 | 61.39 |

### Visited combo2+ — randomLegal vs setupAware

| Cand | Diff | random vis2+ | random mid | setupAware vis2+ | setupAware mid | games w/ 2+ (setup) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| A | Easy | 5.60 | 6.66 | 0.17 | 0.20 | 2.6% |
| B | Easy | 10.50 | 9.59 | 0.83 | 0.07 | 20.5% |
| **C** | Easy | **12.46** | **11.19** | 0.81 | **0.00** | 20.3% |
| D | Easy | 14.17 | 10.85 | 1.50 | 0.00 | 37.2% |
| C | Medium | 23.00 | 19.26 | 2.18 | 0.00 | 47.2% |
| C | Hard | 33.57 | 26.24 | 4.29 | 0.01 | 80.3% |
| D | Hard | 32.27 | 25.33 | 3.69 | 0.01 | 70.6% |

### Verdict vs targets

- Intermediate setupAware visited 2+ (Easy 25–40% / Med 20–35% / Hard 15–25%): **FAIL** (C ≈ 0.8 / 2.2 / 4.3%).
- Original Phase 1B bands: **FAIL** (not redefined).
- Adaptive **does** lift random mid-game vs A and modestly vs B (C Easy mid 11.19% vs B 9.59%; games-with-2+ random Easy C 46.9% vs B 24.2%).
- Under greedy/setupAware play, mid/late opportunity still collapses (~0%) after early clears.

## Selection for staging UAT

**Candidate C** (`gen-001.practice-combo.adaptive.v1`):

- Same occupancy as B (fair ablation of replenishment).
- Best Hard random continuity among adaptive peers; records isolated.
- D opens denser (Easy init 34%) but setupAware mid still ~0%.

## Limitations (honest)

1. Adaptive replaces one offer/turn; the other two can remain weak after greedy early clears.
2. Multi-wave combo2+ on sparse mid-boards is structurally hard without specials / density injectors (out of scope).
3. `setupAware` is still myopic (1-ply); not a multi-step human proxy.
4. Replenish p95 ≈ 4–12 ms on Mac (bounded 12-piece eval); not a device FPS claim.

## Performance / terminals

- Replenish latency recorded per adaptive commit (`replenishLatencyUs`).
- Terminals: `terminalMoveLimit` / `terminalBoardFull` / `emptyLegalWhileInProgress` separated.
- Specials/bonus: 0. Scoring cascade-depth unchanged. Celestial assets unchanged.

## Next

1. Physical Practice UAT on C (Home → Practice).
2. If setupAware mid-game remains ~0% on device feel, consider a follow-up density/replenish policy (still no specials) under a new identity.
3. Do not mark Phase 1B Done on initial-only or random-only gains.
