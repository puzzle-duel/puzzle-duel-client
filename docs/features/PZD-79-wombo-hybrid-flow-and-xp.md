# PZD-79 — Owner UAT corrections, 2026-12-26

> **PZD-79 — final owner-approved rules, 2026-12-27.** [Current canonical contract](../../docs/features/PZD-79-shared-geometric-resolver.md). All new Practice, Tournament and Wombo sessions use the V2 pattern-first geometric matcher: horizontal/vertical runs ≥3, square, L, T, S/Z, U, plus and monotone staircase (rotations/reflections). Valid subpatterns may clear inside irregular groups; arbitrary connected 4+ never qualifies by size alone. Every cell is playable: zero fixed obstacles in generators and authoritative state, not a visual mask. Match by Shape; unique simultaneous clear, existing directional shift, FIFO row entry and rescan. Preserve existing board sizes, initial stone counts, scoring and moves; Wombo alone has group-size and wave-based move bonuses. Fairness and public replay parity are verified for the integrated source; staging activation, device UAT and diagnostics are separate gates. No new product flag or legacy fallback for new sessions. Historical contracts, data and evidence below are version-specific, not current defaults.

## Current final Wombo integration (2026-12-27)

New rounds everywhere use `core-001.wombo.v4` / `gen-001.wombo.v4` / version 4 and `chain-0-42`: 8×8, 42 initial pieces, 0 blocked cells, 18 initial moves, three offers, shared V2 pattern-first resolver and four-row FIFO. Prior `chain-4-42` and v1/v2/v3 are historical only; no env/profile switch for new rounds. Existing size bonus table 0/10/20/30/40% (3–4/5/6/7/8+), wave-based bonus 0 below 4/+1 at 4/+2 at 5/+3 at 6+, and +20 XP verified completion remain unchanged. Old simulation tables do not represent final v4 results. Replay checks exact tuple, seed, accepted moves, terminal score and earned bonus; migration 0020 adds v4 duplicate-payload fence (not applied to staging). Pending receipt is not confirmed XP. Historical checkpoints and exploratory alternatives below are not current product choices.

## Historical candidate / UAT checkpoint



Supersedes D2/D6 and the no-spawn-queue directive. Home V2 and shared Celestial presentation remain mandatory. Wombo extends existing gameplay; no independent renderer or feature activation flag.

## Match and flow

- 8×8; three offers; initial UAT candidate chain-4-42, budget 18, existing group/wave bonus table until the new 10k seed simulation. No gravity or diagonal adjacency.
- Clear horizontal/vertical runs of at least three, OR a single four-way same-shape component of at least four. An isolated L-shaped triple is not a match. A line inside a 4+ component is counted once as that component; disjoint components clear together. Three cells score 300 × wave (zero size bonus); larger groups use existing percentage table. Direction ignored for matching, retained for placement and simultaneous shift.
- Restore current Celestial FIFO: four upcoming 8-cell rows, one row per independent match group (including seam groups); ingress above, bottom exits, obstacles follow their row. After each ingress resolve the same hybrid matches and directional shifts; recursively consume earned rows. No player move consumed by rows/cascades. Shared safety bounds 64 rows and 128 waves per turn fail closed; recalibrate distribution/total moves/supply after simulation.
- New contract `core-001.wombo.v2` and `gen-001.wombo.v2`; never submit new replays under v1. Historical v1 retained for replay; no user-selectable feature flag. Initial generation deterministically repairs newly invalid straight triples without pregame score or loss of density. Gameplay-only owner preview may run this candidate locally before backend parity; no v2 replay is submitted until the backend contract is ready. Dart/TS parity and simulation are still release gates.

## XP and offline proof

- Existing backend PR #122 awards 20 XP per validated completed Wombo game; retain the existing amount, not score-derived XP. Result screen shows +20 XP only for an eligible locally replay-verified completion, marked pending server confirmation offline; server-confirmed XP separate from pending. No fabricated server receipt.
- Before any network attempt, re-run pinned ruleset/generator/profile/seed and all accepted moves, verify terminal state, score and bonus count; store immutable completionId, payload and account/guest scope in a durable atomic local outbox. Preserve across process death; never change completionId on retry.
- Scope by active verified identity. Guest completions can only migrate through authorized guest adoption, never automatically to unrelated player. Fence account epoch both before and after asynchronous sync. Retry on app start/resume and connectivity recovery; do not remove on transient failures, unavailable progression or ambiguous response. Permanently rejected replays are explicitly reconciled, not silently credited.
- Backend must independently replay v2, commit completion and idempotent award, return the durable progression receipt (including total XP/revision). Same completionId + same player + payload returns the original award; conflict fails closed. Reconcile profile against receipt/authoritative refresh without duplicate XP; pending XP is not ranked server-confirmed progression.
- Verify successful online receipt, network interruption after commit, duplicate attempt, offline restart, logout/account switch, guest/adoption, profile refresh and rejected tampering. No production deployment before owner approval and existing Log Gönder/Inspector checks.

## Implementation checkpoint

GameSession now selects the v2 hybrid engine and supplies its queue and actual flow events to the existing CelestialPlayBoard. Completed games locally verify and atomically store the pinned proof for the originating account; result displays pending +20 XP only after storage succeeds. No Wombo network replay to the existing backend. Profile synchronization / backend parity remain deferred by owner for the first gameplay-only preview. No feature switch restores v1. Local Dart/Flutter tests and signed iPhone install must pass on Mac before gameplay preview; release gates remain outstanding.
