# PZD-79 — Shared geometric resolver (owner-approved scope, candidate phase)
Date: 2026-12-26. Base: integration 298fc9c; release 18831c25 is its ancestor (8 commits ahead, 0 behind).
Supersedes unrestricted Wombo 4+ connected groups and earlier prohibition on shared match rules. No runtime activation in this checkpoint.

## Canonical eligibility
All new modes use the same geometric matching contract. Match identity is Shape, never direction or rendered color. Only orthogonal adjacency; blocked/empty cells separate components.
* Maximal straight horizontal or vertical runs of length >=3 always qualify.
* For other families inspect the entire maximal same-shape orthogonal component, at least four cells. No arbitrary proper-subset tetromino enumeration: all connected groups of size >=4 would otherwise be implicitly accepted.
* Filled square N x N, N>=2. A filled 4x3 rectangle is not a square but all cells qualify through intersecting straight runs.
* L: connected simple path with exactly one right-angle bend; at least four cells. 4x3 L is six cells, not twelve.
* S/Z and U: connected simple path with exactly two right-angle bends, nonempty segments. S/Z has parallel outer segments pointing the same traversal direction; U has opposite traversal directions. No self-touching branches/cycles; U has width >=3 in its canonical orientation. Arms may have different lengths. Rotations and reflections are valid.
* T/plus: exactly one joint with degree 3/4; all cells lie on its row or column. Contiguity follows from connectedness. Nonempty arms may be unequal.
* An isolated diagonal triple or L of three cells never qualifies. Irregular connected components do not auto-clear; maximal straight runs inside them still qualify. This is the strict whole-component interpretation of the latest shape-family decision, not the earlier arbitrary 4+ rule.
* Candidate overlap merges transitively; adjacent non-overlapping candidates remain independent. Clear row-major unique cells from one immutable snapshot. Stable numeric IDs by first cell. No duplicate scores.

## Integration checklist (pending)
- Pure Dart candidate: geometric_match.dart; Piece/MatchClearResult adapter: geometric_adapter.dart. Prior scanMatchGroups, scanWomboGroups, applyMove, replay IDs remain unchanged at this checkpoint.
- New versioned mode contracts after auditing IDs on both repos. No feature flags or silent fallback; historical code only for immutable replay, not a player-selectable alternative.
- All authoritative scans (including generation/stable-state checks, Dynamic Fun supply evaluation, Celestial spawn seam, previews and replay validation) must select the same pinned geometry, not just the UI clear function.
- Audit clear/shift sequencing jointly. With whole-component matching, removing a line can uncover a previously invalid component even without movement; do not assume the old flood-fill termination argument about post-clear scans applies unchanged. Establish one shared deterministic wave sequence and golden vectors before live dispatch.
- Tournament 5/6/7, existing score and move budget; same manifest seed/supply, no Wombo bonuses or player-dependent generator. Practice existing difficulty/budget. Wombo 8x8, three offers and standard FIFO rows, big-group bonus and combo bonus moves only. Keep accepted Home/UI/diagnostics/ad/auth/XP behavior.
- TypeScript exact parity, pinned generator/rules identities, immutable manifests/replay, fail closed on incompatible clients. No migration/deploy/reset in this phase. Offline XP pending vs confirmed remains distinct.
- Tutorial displays each positive and negative pattern and expanded/rotated examples; common rule reminder at ranked start. Previously approved score-digit flame and bonus-flight synchronization remain separate UI work.
- Diagnostics unchanged by pure candidate; Log Gönder/Inspector required at release.

## Mandatory gate
Compare old/current against new candidate using >=10,000 identical seed IDs per existing difficulty, random and greedy (deterministic tie breaker), same turn budget and scoring. Keep paired raw results incl invalid initial boards, legal moves, early terminals, mean/median/P90/P95, score/seed variance, difficulty separation, greedy-vs-random advantage, generation failures, wave count, clear counts, row supply, runtime. Report generator repairs separately from geometry-only comparison. Zero replay drift, non-determinism, invalid final states or player identity-dependent outcomes. Statistical acceptance thresholds have not been owner-approved; present results and get explicit decision before activating ranked. No fake simulation or old-score rewriting. Wombo tuning separately; preserve generous chain experience without changing shared geometric rules.

## Ranked experiment checkpoint — 2026-12-26
Offline-only candidate uses the real Celestial Ranked placement, one clear → one directional shift → rescan, row ingress, existing scoring, existing turn limits, and geometry-aware Dynamic Fun generation/refill/probes. Legacy ranked registry/wire stays unchanged; candidate states cannot be serialized or accepted by the old engine. Dart has a candidate CORE full-move probe (not active dispatch).

Node 24 local smoke: 10 seeds per difficulty × random/greedy × legacy/candidate = 120 games; all completed, no generation failure or unsafe transition. Mean scores (old → candidate): Easy random 4300→5400, greedy 20740→23720; Medium random 2310→2380, greedy 7860→9600; Hard random 1320→1110, greedy 3510→5010. Hard candidate random had 2/10 no-legal-moves early terminals vs 0/10 legacy. This is **NOT** fairness acceptance. Full-generator comparison uses paired seed and private row plan, not necessarily identical starts; common-start cohort uses same board/offers/initial supply, explicitly excludes newly unstable starts, and still evaluates geometry-specific supply after moves. Two hard common-start seeds tested (8 games). Geometry-only isolated replay and full Dart/TS parity remain pending. Three candidate fencing/determinism tests PASS on Node 24; Node 26/typecheck/backend CI and Dart probe tests pending. Full 10k per difficulty NOT_RUN. No new live engine IDs or client screens activated.

## Practice and Wombo candidate flow — 2026-12-26
- Practice: explicit `core-001.v2.celestial-flow.geometric.candidate.v1` and candidate generator identity; candidate-aware initial board stability, initial opportunity probes, Dynamic Fun refill probes, pre/post validation and spawn seam waves. Legacy Practice entry rejects candidate supply identity. Current production entry unchanged.
- Wombo: explicit `core-001.wombo.v3` / `gen-001.wombo.v3` candidate, shared family scan, one directional shift per clear, geometry-aware generation and first-move probes, existing score/bonus moves and FIFO row flow. Wombo v1/v2 remain unchanged and new candidate is not selected by live UI or backend replay. Balance frozen only for comparison, not production approval.
- Added candidate tests for square clear/row entry, irregular non-match, deterministic Practice supply and identity isolation. Dart CI earlier format-only failure; official formatter diff applied and strict workflow restored. Awaiting analysis/test outcome. Full client/backend replay parity, full 10k, tutorial/UI dispatch and UAT still pending.
