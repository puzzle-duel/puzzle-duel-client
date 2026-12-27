# F01 — Deterministic gameplay & difficulty

> **PZD-79 — final owner-approved rules, 2026-12-27.** [Current canonical contract](../../docs/features/PZD-79-shared-geometric-resolver.md). All new Practice, Tournament and Wombo sessions use the V2 pattern-first geometric matcher: horizontal/vertical runs ≥3, square, L, T, S/Z, U, plus and monotone staircase (rotations/reflections). Valid subpatterns may clear inside irregular groups; arbitrary connected 4+ never qualifies by size alone. Every cell is playable: zero fixed obstacles in generators and authoritative state, not a visual mask. Match by Shape; unique simultaneous clear, existing directional shift, FIFO row entry and rescan. Preserve existing board sizes, initial stone counts, scoring and moves; Wombo alone has group-size and wave-based move bonuses. Fairness and public replay parity are verified for the integrated source; staging activation, device UAT and diagnostics are separate gates. No new product flag or legacy fallback for new sessions. Historical contracts, data and evidence below are version-specific, not current defaults.

Status: Draft · MVP P0
Scope: CORE-001, levels Easy 5/15/1, Medium 6/12/2, Hard 7/10/4. Monster 8/9/6 is experimental only.
Acceptance: place on tapped cell or next directional neighbor when free; one move cost; simultaneous movement on clear; collisions do not overwrite; union overlapping horizontal/vertical matches >=3; 100×wave×unique-cleared pieces. No 3x tile or target highlight. Test replay fixtures shared with backend; gameplay animation and reduced-motion validated.

## Current PZD-79 routing (superseding historic gameplay numbers)

New Practice and Tournament display Easy 7×7/21, Medium 6×6/18 and Hard 5×5/15; 22/15/10 initial stones respectively, zero obstacles. The final Practice Celestial wrapper overrides historical base-generator turn labels. Shared V2 scanning applies to initial generation, probes, actual clear and FIFO seam rows, not only the renderer. No new product toggle or old rules fallback; retain immutable historical fixtures. See the canonical contract above.
