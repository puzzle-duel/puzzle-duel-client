# PZD-64 — Phase 1B Balance Report (Dynamic Fun Director)

**Harness:** `packages/puzzle_duel_rules/tool/practice_combo_sim.dart`  
**Prior fixed-B corpus (preserved):** `docs/engine/evidence/PZD-64-PHASE-1B-SIM-FULL-10000-1000.json` @ `7a67069`  
**Adaptive full A/B/C/D (preserved):** `PZD-64-PHASE-1B-ADAPTIVE-FULL.json` @ `29e8780`  
**Dynamic Fun smoke:** `PZD-64-PHASE-1B-DYNAMIC-FUN-SMOKE.json` (n=80 initial / 30 games)  
**Dynamic Fun validation:** `PZD-64-PHASE-1B-DYNAMIC-FUN-VAL-500-100.json` (n=500 initial / 100 games) ✅  
**Design:** `docs/engine/PZD-64-DYNAMIC-FUN-DIRECTOR.md`

## Rejection of initial-only / combo-only acceptance

Fixed B and adaptive C improved some combo metrics but owner physical UAT of C found **excessive consecutive same-color** supply (especially green). Phase 1B acceptance for candidate E is **fun-first**: natural color variety, meaningful transitions, strategic direction play, enjoyable (not guaranteed) combos — while preserving frozen Celestial presentation.

Original Phase 1B combo bands and intermediate setupAware targets remain **visible and unmet** unless evidence shows otherwise. They are **not redefined**.

## Candidates

| ID | Identity | Notes |
| --- | --- | --- |
| A | `gen-001.v1` | Legacy |
| B | `gen-001.practice-combo.v1` | Fixed supply; preserved |
| C | `gen-001.practice-combo.adaptive.v1` | Adaptive; rollback target |
| D | `…adaptive-dense.v1` | Dense adaptive experiment |
| **E** | **`gen-001.practice-combo.dynamic-fun.v1`** | **Dynamic Fun Director — staging default** |

E ablations: `E-uniform`, `E-color`, `E-color-dir`, `E` (full).

Policies: `randomLegal`, `greedyScore`, `skilledCombo`, `setupAware`.

## Validation (n=500 / 100) — diversity (owner pain point)

Same-color streak p95 under **setupAware**:

| Cand | Easy streak p95 | Med | Hard | Easy shapes C/D/T | Easy 3-color offer % | Easy transition H |
| --- | ---: | ---: | ---: | --- | ---: | ---: |
| C | **19** | 17 | 14 | **1692 / 510 / 498** | 25.6 | 2.16 |
| **E** | **5** | **4** | **4** | **891 / 900 / 909** | 24.0 | **3.17** |

Smoke (n=30) agreed: E streak p95≈4 vs C≈19. Candidate E eliminates prolonged monochromatic generation while keeping pool inventory exact.

## Validation — combo / opportunity (not selection sole criterion)

| Cand | Diff | random vis2+ | random mid2+ | setupAware vis2+ | setupAware games2+ |
| --- | --- | ---: | ---: | ---: | ---: |
| C | Easy | 12.08 | 12.25 | 0.64 | 16% |
| **E** | Easy | **13.29** | 10.27 | 1.16 | 28% |
| C | Hard | 39.75 | 29.86 | 4.35 | 82% |
| **E** | Hard | 37.65 | 32.14 | 4.35 | 84% |

E is competitive with C on random continuity; setupAware mid still ~0% (structural board depletion — honest). Selection prefers diversity + strategic opportunity over max combo %.

### Intermediate / original targets

- Intermediate setupAware visited 2+ (Easy 25–40% / Med 20–35% / Hard 15–25%): **FAIL** (unchanged honesty).
- Original Phase 1B bands: **FAIL** (not redefined).

## Staging selection

**Candidate E** (`gen-001.practice-combo.dynamic-fun.v1`):

- Owner-approved Fun Director architecture.
- Fixes C’s same-color dominance (primary physical complaint).
- Same occupancy budgets as B/C (fair ablation).
- Rollback: Dynamic Fun flag OFF → C; combo-friendly OFF → legacy A.
- Production OFF.

## Final parameters (hypotheses)

| Diff | β | ε | Entropy target |
| --- | ---: | ---: | ---: |
| Easy | 2.5 | 0.20 | 0.80 |
| Medium | 1.8 | 0.30 | 0.85 |
| Hard | 1.2 | 0.40 | 0.90 |

Fun mixture baseline: Action 30 / Setup 35 / Surprise 15 / Freedom 20 (occupancy-adapted).  
Color mixture: Strategic 30 / Rotation 25 / Density 20 / Offer diversity 15 / Exploration 10.  
Density comparability tolerance: 2. Fatigue window: 8 (decay 0.72^age).

## Performance

Smoke replenish p95 ≈ 3–11 ms on Mac (bounded pool eval). Not a device FPS claim. Wall-clock never affects outcomes.

## Limitations (honest)

1. setupAware mid/late multi-group opportunity still collapses after greedy clears without specials/density injectors (out of scope).
2. Softmax uses IEEE doubles with quantized milli weights; integer milliprobabilities used for sampling.
3. Full 10k/1k A–E corpus remains expensive (per-turn pool probes); smoke + 500/100 validation + owner regressions gate physical UAT. Extended 10k/1k NOT_RUN in this delivery.
4. Tuning weights remain hypotheses pending physical UAT.

## Next

1. Physical Practice UAT on E (Home → Practice) — natural variety + directional play.
2. Optional extended 10k/1k corpus after UAT feedback.
3. Do not mark Phase 1B Done on combo % alone.
