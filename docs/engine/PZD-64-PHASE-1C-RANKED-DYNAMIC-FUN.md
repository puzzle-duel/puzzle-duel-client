# PZD-64 — Phase 1C: Server-Authoritative Dynamic Fun Tournament

> **PZD-79 — final owner-approved rules, 2026-12-27.** [Current canonical contract](../../docs/features/PZD-79-shared-geometric-resolver.md). All new Practice, Tournament and Wombo sessions use the V2 pattern-first geometric matcher: horizontal/vertical runs ≥3, square, L, T, S/Z, U, plus and monotone staircase (rotations/reflections). Valid subpatterns may clear inside irregular groups; arbitrary connected 4+ never qualifies by size alone. Every cell is playable: zero fixed obstacles in generators and authoritative state, not a visual mask. Match by Shape; unique simultaneous clear, existing directional shift, FIFO row entry and rescan. Preserve existing board sizes, initial stone counts, scoring and moves; Wombo alone has group-size and wave-based move bonuses. Fairness and public replay parity are verified for the integrated source; staging activation, device UAT and diagnostics are separate gates. No new product flag or legacy fallback for new sessions. Historical contracts, data and evidence below are version-specific, not current defaults.


**Status:** Implemented on `feature/PZD-64-gameplay-2` (client PR [#92](https://github.com/puzzle-duel/puzzle-duel-client/pull/92), backend PR [#103](https://github.com/puzzle-duel/puzzle-duel-backend/pull/103)). Server flag **default OFF**, staging-only, production denied. **Not merged, not deployed, no migration applied, not activated. PZD-64 is not Done.**

**Principle:** Fun first, mathematics behind — fairness always.

## 1. Owner acceptance recorded

- Owner physically tested Practice candidate E (Dynamic Fun Director) on iPhone and approved it for Tournament integration. Phase 1C ports it **without retuning**.
- Extended 10k/1k candidate-E balance corpus was **NOT_RUN** in Phase 1B (`PZD-64-PHASE-1B-BALANCE-REPORT.md` §87) and remains NOT_RUN. Phase 1C adds its own ranked balance sample (§9) — it does not substitute for the Practice 10k/1k corpus.

## 2. Ranked architecture audit (before)

| Concern | Before Phase 1C |
| --- | --- |
| Rules | `core-001.v3` hardcoded in claim, adjudication, ledger and F2b publication replay |
| Supply | `gen-001.v1` fixed `futurePieces`, generated at claim |
| Manifest | shared UTC daily manifest pinned atomically; adjacent-day protection |
| Move | server applies, client optionally predicts (PZD-57) and server wins |
| Publication | full ledger replay from pinned initial state |
| Records | personal records keyed `(player, source, difficulty, rules_version, generator_version)` |

## 3. Authority contract

- The **server** generates, pins, adjudicates and replays. The client never sends offers, pool, seed, score or hash; the server ignores and rejects them.
- One accepted move runs: placement → match groups → clear/shift waves → score → combo trace → settle → replenish **only the consumed slot** → pool/history → terminal → commit.
- Rejected, unsafe, duplicate (idempotency key) and stale-revision moves never consume the pool.
- Per-move path: snapshot fast path (`resumeRankedFromSnapshot`) verifies the stored envelope hash before applying. Publication: full `replayRanked` from the pinned initial envelope; any divergence → `REPLAY_MISMATCH`, series not published.
- Mixed rules inside one series are rejected at publication; rules are pinned per series and never switch mid-series.

Full language-independent spec: backend `docs/contracts/gameplay/dynamic-fun-v1/SPEC.md`.

## 4. Identities

| Identity | Value |
| --- | --- |
| Rules | `core-001.v3.dynamic-fun.v1` |
| Generator | `gen-001.tournament.dynamic-fun.v1` |
| Balance | `tournament.dynamic-fun.balance.v1` |
| Math | `dfd-math.v1` (fdlibm `exp`/`log`) |
| Daily manifest | `pzd-daily-dfd-v1` |

`core-001.v3` and `core-001.v4` are not redefined; legacy goldens and checksums are unchanged.

Profiles: Easy 5/25/10/1, Medium 6/22/15/2, Hard 7/20/22/4 (board/moves/occupied/obstacles), offers 3, specials 0, bonus 0. Series E1 E2 E3 M1 M2 H1 = **139 moves** (legacy: 79).

## 5. Persistence and migrations

- The envelope lives in the existing `initial_state_json` / `state_json` columns. Rules and generator identities are written to the existing `rules_version` / `generator_version` columns. **No schema migration is required.**
- Hash = `sha256(canonicalJsonV3(envelope))`, so the adaptive supply is covered.
- Latent bug fixed: `PostgresTrustedChallengeStore.put` serialized a raw `GameState` (blocked cells as objects) and failed `blocked_out_of_range`; it now uses `bindingInitialJson`. Production claim SQL already used `stateToJson` and was not affected.

DB cost (Postgres 18, M2, `tools/pzd64-dfd-bench.mts`):

| Metric | Legacy | Dynamic Fun |
| --- | ---: | ---: |
| Move latency p50/p95/p99 | 3.47 / 4.25 / 5.26 ms | 6.35 / 12.67 / 16.03 ms |
| Snapshot `pg_column_size` | 1389 B | 958 B (TOAST-compressed) |
| Ledger row | 402 B | 425 B |
| Binding initial | 1496 B | 985 B |
| Engine move path p50/p95/p99 | 0.06 / 0.08 / 0.10 ms | 2.0 / 7.0 / 9.9 ms |
| Publication full replay / series | 4.7 ms | ~343 ms |
| Generation p50 E/M/H | — | 9.5 / 14.6 / 21.6 ms |
| Process RSS | | 174 MB |

**Risk:** publication replay (~343 ms) runs inside the H1 terminal transaction. Acceptable at staging scale; for production load an async publication worker should be considered before activation.

## 6. Activation (server)

| Env | Meaning |
| --- | --- |
| `PZD_RANKED_DYNAMIC_FUN_RULES=core-001.v3.dynamic-fun.v1` | exact pin; anything else → OFF |
| `PZD_RANKED_DYNAMIC_FUN_FROM_UTC_DATE=YYYY-MM-DD` | must be a UTC **Monday** |
| `PZD_RUNTIME_PROFILE=staging` | required; `NODE_ENV=production` always denies |

Only **new, unpinned** days ≥ the cutover use Dynamic Fun. Pinned days keep their stored manifest forever (never regenerated, never mixed). Independent of `PZD_GAMEPLAY2_ENABLED`. Rollback: unset the flag — already-pinned Dynamic Fun days stay Dynamic Fun (by design); new days return to `core-001.v3`.

## 7. Capability gate (legacy clients)

Client sends `x-pzd-ranked-rules: core-001.v3,core-001.v3.dynamic-fun.v1` on `/v1/tournament/*`. A day pinned to Dynamic Fun answers **426 `CLIENT_UPGRADE_REQUIRED`** on claim (before the INSERT — no claim row, no manifest row) and on board GET. Moves are not capability-gated separately: a client cannot reach a move without a board. Copy: EN "Update Puzzle Duel to play today’s tournament. Practice stays available." / TR "Bugünün turnuvasını oynamak için Puzzle Duel'i güncelle. Antrenman açık kalır." Practice and guest access are unaffected.

## 8. Client integration

- `ranked_rules.dart`: `parseRankedBoardState` (legacy board parses exactly as before; unknown contract / forged envelope fail closed → `BOARD_UNREADABLE`) and `rankedPresentationResolver`.
- Prediction (PZD-57) stays **OFF** for Dynamic Fun series even if its flag is ON: the server is the only source of replenishment.
- Presentation: the client replays the accepted move on the authoritative pre-move envelope to build the `AnimationScript`; if the result differs from the authoritative post-move envelope in any way, the client settles to the server board with **no cues** (server wins).
- Celestial: the exact Practice `Gameplay2PracticeFeedbackController` is owned by `TournamentController` and passed to the Tournament `AccessibleBoard` only for Dynamic Fun series (`PracticeCelestialFeedbackConfig`, staging ON / production OFF). Legacy place/clear/reject/round-end SFX and haptics are suppressed while it is active (no duplicate cues). Mute/haptic prefs sync; background/foreground forwarded; finale once per subgame identity; account switch and logout cancel and clear the envelope (PZD-54 fencing). WAV checksums, visuals, haptics V2 and reduced motion unchanged.
- Legacy series keep the legacy pipeline unchanged.

## 9. Balance sample (ranked profiles, 300 games per policy)

| Difficulty | Greedy mean | Random mean | Ratio | Cascade ≥2 waves | Max waves |
| --- | ---: | ---: | ---: | ---: | ---: |
| Easy | 2536 | 1215 | 2.1× | 1.4% | 3 |
| Medium | 2662 | 1254 | 2.1× | 2.2–2.9% | 3 |
| Hard | 3051 | 1322 | 2.3× | 3.5–4.5% | 4 |

Skill is rewarded (~2.1–2.3× greedy vs random). Easy/random ends by `no_legal_moves` in 142/300 games — informational, not retuned (no retuning allowed in this phase).

## 10. Score epochs

- Dynamic Fun series are longer (139 vs 79 moves) and score differently; cross-epoch score comparison is meaningless.
- Personal records partition by `rules_version` (derived query and snapshot merge). Leaderboards, history and sharing read per-series rules.
- **Weekly cutover (recommended):** the activation date must be a UTC Monday, so every daily and weekly leaderboard is single-epoch. A mid-week rollback would mix that week — owner decision if ever needed.
- XP and badges have no score dependency; XP rules unchanged; badge idempotency intact; weekly #1 badge safe under the Monday cutover.

## 11. Timer audit — owner decision (no change made)

| Timer | Value | Depends on series length? |
| --- | --- | --- |
| Idle deadline | 300 s, refreshed on every accepted move and resume | No |
| Thinking extension | +60 s, once per series, only when ≤60 s remain | No |
| Claim window | closes Monday 00:00 UTC for the previous week | No |
| Hard cutoff | next Monday 01:00 UTC (in-flight settlement hour) | No |

The 76% longer series needs no timer change: no timer is per-series wall time. **Recommendation:** keep all values. Any change requires explicit owner approval.

## 12. Observability impact

- New safe error code `CLIENT_UPGRADE_REQUIRED` (backend `SAFE_ERROR_CODES`, client `_reportErrorCodes` + `diagnosticErrorCode`); staging diagnostic workflow updated. New request header `x-pzd-ranked-rules` (capability, no PII).
- No new LogCode; existing HTTP start/completed/failed with the same 32-hex `x-request-id`, breadcrumbs, Crashlytics logs, Report ID/Request ID Inspector unchanged. Log Gönder is a mandatory E2E UAT check.

## 13. Not changed

Guest Practice-only access, Verified Tournament access, authentication, Google/Apple session recovery, Public Profile, profile editing, avatar moderation, Player Progression, XP rules, ads, badge history, Log Gönder, Inspector, approved visuals. Specials and bonus are Phase 2.

## 14. Staging deploy proposal (requires owner approval — not executed)

1. Merge-free staging deploy of backend PR #103 head with `PZD_RUNTIME_PROFILE=staging`, `PZD_RANKED_DYNAMIC_FUN_RULES=core-001.v3.dynamic-fun.v1`, `PZD_RANKED_DYNAMIC_FUN_FROM_UTC_DATE=<next UTC Monday>`.
2. Trusted TLS health preflight on `https://84-13-66-211.sslip.io/healthz`.
3. Physical iPhone UAT on a signed staging build of PR #92 head (commands in the Jira summary), including legacy-client 426 check and Log Gönder.
4. Production remains OFF.

## Current PZD-79 routing (superseding historic gameplay numbers)

New Practice and Tournament display Easy 7×7/21, Medium 6×6/18 and Hard 5×5/15; 22/15/10 initial stones respectively, zero obstacles. The final Practice Celestial wrapper overrides historical base-generator turn labels. Shared V2 scanning applies to initial generation, probes, actual clear and FIFO seam rows, not only the renderer. No new product toggle or old rules fallback; retain immutable historical fixtures. See the canonical contract above.
