# PZD-64 — Phase 1B Balance Report (Adaptive Remediation)

**Harness:** `packages/puzzle_duel_rules/tool/practice_combo_sim.dart`  
**Prior fixed-B corpus (preserved):** `docs/engine/evidence/PZD-64-PHASE-1B-SIM-FULL-10000-1000.json` @ `7a67069`  
**Adaptive smoke:** `PZD-64-PHASE-1B-ADAPTIVE-SMOKE.json`, `…-SMOKE2.json`  
**Adaptive full:** `PZD-64-PHASE-1B-ADAPTIVE-FULL.json` (regenerating / attached when complete)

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

## Selection for staging UAT

**Candidate C** (`gen-001.practice-combo.adaptive.v1`):

- Same occupancy as B (fair ablation of replenishment).
- Best Hard random mid continuity in smoke.
- Distinct identity; records isolated; sync still blocked for non-`gen-001.v1`.

D remains available for comparison (denser openings) but is not the default Practice pin.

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
2. Full 10k/1k A/B/C/D corpus when sim completes — update this report with exact figures.
3. If setupAware mid-game remains ~0%, consider a follow-up density/replenish policy (still no specials) under a new identity.
