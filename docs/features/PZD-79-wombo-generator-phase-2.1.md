# PZD-79 Phase 2.1 — Extreme combo generator candidates

> **PZD-79 — final owner-approved rules, 2026-12-27.** [Current canonical contract](../../docs/features/PZD-79-shared-geometric-resolver.md). All new Practice, Tournament and Wombo sessions use the V2 pattern-first geometric matcher: horizontal/vertical runs ≥3, square, L, T, S/Z, U, plus and monotone staircase (rotations/reflections). Valid subpatterns may clear inside irregular groups; arbitrary connected 4+ never qualifies by size alone. Every cell is playable: zero fixed obstacles in generators and authoritative state, not a visual mask. Match by Shape; unique simultaneous clear, existing directional shift, FIFO row entry and rescan. Preserve existing board sizes, initial stone counts, scoring and moves; Wombo alone has group-size and wave-based move bonuses. Fairness and public replay parity are verified for the integrated source; staging activation, device UAT and diagnostics are separate gates. No new product flag or legacy fallback for new sessions. Historical contracts, data and evidence below are version-specific, not current defaults.

## Current final Wombo integration (2026-12-27)

New rounds everywhere use `core-001.wombo.v4` / `gen-001.wombo.v4` / version 4 and `chain-0-42`: 8×8, 42 initial pieces, 0 blocked cells, 18 initial moves, three offers, shared V2 pattern-first resolver and four-row FIFO. Prior `chain-4-42` and v1/v2/v3 are historical only; no env/profile switch for new rounds. Existing size bonus table 0/10/20/30/40% (3–4/5/6/7/8+), wave-based bonus 0 below 4/+1 at 4/+2 at 5/+3 at 6+, and +20 XP verified completion remain unchanged. Old simulation tables do not represent final v4 results. Replay checks exact tuple, seed, accepted moves, terminal score and earned bonus; migration 0020 adds v4 duplicate-payload fence (not applied to staging). Pending receipt is not confirmed XP. Historical checkpoints and exploratory alternatives below are not current product choices.

## Historical candidate / UAT checkpoint



Status: owner-approved staging UAT candidate, production economy remains unlocked.

On 2026-12-26 the owner selected `chain-4-42`, 18 initial moves and the current candidate bonus table for first staging UAT. The existing `PZD_APP_ENV=staging` selects this profile without a new opt-in. The historic engine default `mid-5-40` stays unchanged for fixtures and non-UAT callers.

## What changed

The Phase 2 scatter generator is unchanged, so `sparse-4-32`, `mid-5-40`, `dense-6-44`, and the seed-42 fixture stay identical.

Two new deterministic layouts were added:

- `nearGroups`: plants size-3 same-shape groups by quadrant, fills remaining cells as pairs then singles, assigns shift-favoring directions, and scores completing cells, near-groups, regions, and shift hints.
- `chainGroups`: uses the same planting rules, then ranks bounded first-move previews with the real offer tray and Wombo resolver. The preview does not consume generator RNG.

Generation stays fail-closed after 48 attempts. Failed seeds stay in the 10,000-seed denominator.

## 10,000-seed results

Candidate economy: 18 starting moves, bonus `0/0/0/+1/+2/+3`.

| Profile | Layout | Occ | Obst | Success | Greedy explosion | Greedy 4+ wave | Greedy 5+ wave | Greedy avg score | Greedy median | Greedy P90 | Avg moves | Avg bonus |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| sparse-4-32 | scatter | 32 | 4 | 10000/10000 | 0.343 | 0.0006 | 0.0001 | 3775 | 3710 | 4660 | 18.01 | 0.013 |
| mid-5-40 | scatter | 40 | 5 | 9999/10000 | 0.393 | 0.0023 | 0.0002 | 4888 | 4790 | 6050 | 18.04 | 0.044 |
| dense-6-44 | scatter | 44 | 6 | 9927/10000 | 0.422 | 0.0028 | 0.0002 | 5358 | 5250 | 6600 | 18.05 | 0.054 |
| opp-open-3-28 | nearGroups | 28 | 3 | 10000/10000 | 0.333 | 0.0001 | 0.0000 | 3347 | 3270 | 4070 | 18.00 | 0.001 |
| opp-compact-4-32 | nearGroups | 32 | 4 | 10000/10000 | 0.360 | 0.0003 | 0.0000 | 3846 | 3820 | 4660 | 18.01 | 0.006 |
| opp-mid-4-34 | nearGroups | 34 | 4 | 10000/10000 | 0.378 | 0.0003 | 0.0000 | 4050 | 4010 | 4870 | 18.01 | 0.006 |
| opp-balanced-5-36 | nearGroups | 36 | 5 | 10000/10000 | 0.394 | 0.0005 | 0.0000 | 4324 | 4260 | 5210 | 18.01 | 0.010 |
| opp-reserve-4-38 | nearGroups | 38 | 4 | 10000/10000 | 0.407 | 0.0007 | 0.0000 | 4671 | 4620 | 5550 | 18.01 | 0.014 |
| opp-layout-5-40 | nearGroups | 40 | 5 | 10000/10000 | 0.425 | 0.0008 | 0.0001 | 4862 | 4810 | 5760 | 18.02 | 0.016 |
| opp-layout-4-40 | nearGroups | 40 | 4 | 10000/10000 | 0.425 | 0.0008 | 0.0000 | 4908 | 4830 | 5860 | 18.02 | 0.015 |
| opp-layout-5-42 | nearGroups | 42 | 5 | 10000/10000 | 0.440 | 0.0009 | 0.0000 | 5171 | 5100 | 6120 | 18.02 | 0.017 |
| chain-4-36 | chainGroups | 36 | 4 | 10000/10000 | 0.341 | 0.0045 | 0.0002 | 5026 | 4950 | 6070 | 18.08 | 0.085 |
| chain-5-38 | chainGroups | 38 | 5 | 10000/10000 | 0.359 | 0.0056 | 0.0003 | 5370 | 5280 | 6460 | 18.11 | 0.106 |
| chain-4-40 | chainGroups | 40 | 4 | 10000/10000 | 0.376 | 0.0065 | 0.0005 | 5643 | 5550 | 6800 | 18.13 | 0.128 |
| chain-5-40 | chainGroups | 40 | 5 | 10000/10000 | 0.376 | 0.0059 | 0.0005 | 5583 | 5500 | 6690 | 18.12 | 0.115 |
| chain-4-42 | chainGroups | 42 | 4 | 10000/10000 | 0.392 | 0.0071 | 0.0006 | 5921 | 5820 | 7100 | 18.14 | 0.141 |
| chain-5-42 | chainGroups | 42 | 5 | 10000/10000 | 0.393 | 0.0072 | 0.0007 | 5919 | 5820 | 7120 | 18.14 | 0.143 |

No generated board started with a 4+ group. No generated board started with zero legal placements.

## Failure analysis

- `mid-5-40` failed seed `9765` with `exhausted`.
- `dense-6-44` failed 73 seeds with `exhausted`. First recorded seeds: 480, 576, 611, 675, 902, 1117, 1142, 1181, 1462, 1596, 1648, 1842.
- Every `nearGroups` and `chainGroups` profile generated 10,000/10,000 boards.

## Recommendation

`chain-4-42` is the strongest extreme-combo candidate:

- 100% generator success
- 4+ wave frequency about 3.1× `mid-5-40`
- 5+ wave frequency about 3× `mid-5-40`
- higher average, median, and P90 score
- 18 empty cells, one more than `chain-5-42`
- greedy explosion rate 0.392, essentially the same as `mid-5-40` 0.393

`opp-layout-5-42` has the highest greedy explosion rate, 0.440, but its 4+ wave frequency falls to 0.0009. Isolated 3-groups raise single-wave clears and reduce chained reactions.

No candidate currently beats `mid-5-40` on both explosion rate and 4+ wave frequency. `dense-6-44` comes closest on those two play metrics and fails 73 generations.

The owner approved `chain-4-42` for staging UAT on 2026-12-26; this is not production approval.

## Economy

18 starting moves and the current bonus table are approved for staging UAT only; production values stay unlocked.

On every profile the median game length is 18 moves. `chain-4-42` greedy average bonus is 0.141 and average moves 18.14, so extra moves appear more often than on `mid-5-40` without turning games into endless bonus loops. Games also do not end before the starting budget on the median path.

Unlocked alternatives for owner review:

- Keep 18 starting moves and the current bonus table.
- Try 16 starting moves if 18 feels long.
- Try 20 starting moves if the owner wants more combo attempts.
- Keep 18 and consider a +1 bonus at 3 waves only if human UAT still sees too few chain payoffs.

## Evidence files

- `packages/puzzle_duel_rules/tool/wombo_simulation_report.json`
- Backend `test/engine/wombo/profile-parity.json.gz` for 100 shared seeds on every profile

## Takeover validation

The exact backend fixture was materialized and verified against its Git blob SHA. Node 24 replay suite (including durable storage failure and seed-42 fixture): 6 PASS. The strengthened 17-profile × 100-seed test (unique seeds, all profiles, exact 12-piece offer stream and six-turn replay events) independently passed in 74 seconds on Node 24. Release Node 26 CI, final client CI, local Dart/Flutter tests and physical UAT remain separate gates. Backend workflow now includes the Wombo tests without removing any prior checks. No staging migration/deploy, Firebase upload, or merge.
