# PZD-64 — Celestial Flow (Phase 1D)
Date: 2026-12-11. Target version/0.0.7. Status: owner-approved core rule; isolated engine development. Not activated, merged, deployed or Done.

## Owner-approved rule (supersedes prior no-board-injection rule only for the new identity)
- Goal: avoid the late-game sparse/dead board, keep meaningful placement and combo opportunities.
- Existing player placement, match-group identity (overlapping runs merged, disjoint groups separate), directional shift, cascade scoring and approved feedback remain intact.
- Resolve the player's existing cascades first. Let K = MoveApplied.comboCount (sum of independent match groups, not wave count, not capped at five). No clear = K=0; 1/2/3/4/5+ = exactly K row entries and K row exits. Example: 3x -> exactly 3 rows.
- Nearest queued row enters at row 0; previous rows move down one; bottom row exits. Repeat sequentially, including K >= board size. FIFO, no skipping/reordering. No extra turn, score or combo for row transport or discarded pieces.
- 5x5 / 6x6 / 7x7, Practice then Tournament parity, three offers and existing 25/22/20 base moves. Queue replenishes from the back; visible rows are immutable once shown.
- Visual: perspective stack above board, closest row largest; clipped bottom exit, input locked during accepted animation, reduced-motion equivalent, cancellation/restore settle to authoritative state. Approved audio, haptics, geometry, colors and existing board controls preserved.

## Engineering design / proposed decisions (not owner-approved tuning)
- New rules/generator/record epoch, names provisional; legacy A–E and ranked dynamic-fun.v1 unchanged. No flag activation or migration in this milestone.
- Initial candidate row occupancy 3–4 / 4–5 / 5–6; validate against density, legal move availability, color/direction diversity and skill before tuning. Density cannot be guaranteed monotonically by FIFO alone (bottom may contain more stones than incoming).
- Queue prototype depth 4 (matches owner sketch); use a pure immutable row buffer and deterministic index-addressed supply, separate RNG domain from offers. Full state includes queue seed, cursor, rows and board; server authoritative and pinned in ranked replay/hash. Never re-roll visible rows.
- Obstacles: prototype row transport treats each complete row as opaque, allowing obstacle tokens to travel with rows. Actual engine obstacle lifetime/budget policy still needs validation; do not silently drop/move fixed blocked coordinates in legacy GameState.
- Critical integration gate: inserting a precommitted row can create an orthogonal match at the seam. Existing CORE-001 rejects pre-existing matches. Cannot guarantee seam-free fixed FIFO for arbitrary player boards. Must explicitly specify how to settle such matches without adding extra rows beyond the player's K, silently scoring, or rewriting shown rows. No live wiring until this policy is resolved and tested.
- Recompute legal moves/terminal after flow and before final offer selection/commit. Reject/unsafe/retry never advance queue. Preserve exact offer consumption and score. Last move still resolves and transports K rows.
- No special/bonus activation in this milestone.

## Acceptance / rollout
1. Pure FIFO transport tests: 0, 1, 3, 5+, K>N, all board sizes, immutability, malformed dimensions, deterministic replenishment, opaque obstacle cells.
2. Resolve seam and obstacle semantics, integrate Practice behind default-OFF isolated flag, render row events from trace (never mutate via animation callback).
3. Simulate baseline versus candidate, ≥10k seeds/profile and fixed bot policies; measure occupancy by turn, sparse board rate, legal moves, combo, early termination, score and duration. No guaranteed claims until evidence.
4. Practice physical iPhone UAT; then TypeScript parity, ranked replay/state hashing/manifest epoch and capability gate, score/record isolation. Preserve auth, guest Practice-only, XP, ads, badges, Log Gönder and Inspector. CI and staging diagnostic 201/reportId/correlation mandatory before merge/release. No production activation.

## Phase 1D engine candidate — seam and obstacle resolution (2026-12-11)

These are implementation hypotheses for isolated Practice evaluation, not final owner-approved balance decisions.
- Freeze the earned player combo K when the original cascade settles. Transport exactly K rows. Preserve the ordered queue, including rows that fall out during K>N. The new rules identity is `core-001.v2.celestial-flow.candidate.v1`; generator `gen-001.practice.celestial-flow.candidate.v1`. Do not use these for record sync or ranked until accepted.
- Once all K rows have entered, settle any remaining seam matches with ordinary simultaneous directional shift and monotonic clear waves, **zero extra score, zero extra combo and zero extra rows**. Emit a separate trace for these environmental clears; do not present them as player-earned combo rewards. Do not silently reroll a shown row. If this hurts fun or density, revisit policy before activation. The old engine's pre-existing match rejection remains unchanged.
- Initial obstacle cells travel with their complete rows and exit with the bottom row; candidate incoming rows contain ordinary stones/empties only. Thus obstacles can disappear over time. This policy is subject to balance and owner UAT; it is not a change to legacy fixed obstacles.
- New Practice envelope pins the existing base board, adaptive supply, queue seed, cursor and four preview rows. Execute original placement/cascade, row transport, environmental settling, then adaptive replacement against the final geometry; recalculate terminal status. Rejection or safety failure returns the unchanged envelope. Legacy APIs, replay and rules are untouched. Live UI and persistence remain gated pending trace/presentation work and simulation.

## Phase 1D client integration candidate
- Explicit staging-only opt-in `PZD_PRACTICE_CELESTIAL_FLOW_ENABLED=true` (default false), requires Practice E. A round pins its candidate identity; never enters the ranked or prediction path. Candidate scores remain in memory, not records, badges, sharing, XP or sync. Normal gameplay/ads policy remains unchanged when flag is off.
- GameSession commits the complete candidate outcome once and attaches the immutable trace to AnimationScript. Existing place/clear/directional-shift feedback plays unchanged. After the ordinary settle event, transport exactly K rows one by one, clip the main grid, move stones and blocked cells together, and settle environmental waves separately without rewarding cues. The session remains resolving until transport finishes; reduced motion/skip settles directly to canonical final. Queue view follows the committed transport step, then canonical final. Generation/resolution fences cancel stale callbacks.
- Use shared CelestialPlayBoard/AccessibleBoard, canonical piece renderer and level frame. Four preview rows above the main board, nearest largest, background unchanged. Reserve bounded vertical space, do not overlay input or obscure offers. Candidate only; normal frame geometry remains unchanged. Device fit/animation quality still requires UAT.
