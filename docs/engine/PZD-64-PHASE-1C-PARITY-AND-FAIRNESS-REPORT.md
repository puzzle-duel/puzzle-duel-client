# PZD-64 — Phase 1C Parity and Fairness Report

**Contract:** `core-001.v3.dynamic-fun.v1` / `gen-001.tournament.dynamic-fun.v1` / `tournament.dynamic-fun.balance.v1` / `dfd-math.v1`.
**Reference:** Dart `packages/puzzle_duel_rules/lib/src/tournament_dynamic_fun.dart`. **Port:** backend TypeScript `src/engine/dynamic-fun/`. **Spec:** backend `docs/contracts/gameplay/dynamic-fun-v1/SPEC.md`. **Evidence:** backend `docs/contracts/gameplay/dynamic-fun-v1/{parity,bench,balance}-evidence.json`.

## 1. Result

**0 mismatches** across all parity checks. No retuning: the ranked Director reuses the approved Practice candidate E selection code; Practice output is byte-identical before/after (`tool/practice_dynamic_fun_digest.dart --games=150`: 450 games, 9,671 moves, digest `f4cafb06…aef4e174` unchanged).

## 2. Canonical math (dfd-math.v1)

| Check | Vectors | Mismatches |
| --- | ---: | ---: |
| Dart vs TypeScript | 56,339 | 0 |
| Dart vs Java `StrictMath` | 56,339 | 0 |
| TypeScript vs Java `StrictMath` | 56,339 | 0 |

Host V8 `Math.exp`/`Math.log` differ from fdlibm in 8 / 171 vectors — this is why host math is forbidden for ranked selection. Output digest `b7f2af76…ebec6b4d`.

## 3. Engine sweep (Dart AOT vs TypeScript, Apple M2, Dart 3.14.0, Node 26.13.1)

| Check | Count | Result |
| --- | ---: | --- |
| Initial seeds (10,000 per difficulty) | 30,000 | 0 errors, byte-identical |
| Full games (300 × random/greedy × 3 difficulties) | 1,800 | byte-identical |
| Accepted moves | 39,463 | identical offers, pool, board, combo trace, score, hash |
| Illegal probes | 9,689 | all rejected, state unchanged on both sides |
| Full replay hash = live hash | 1,800 / 1,800 | ✅ |
| Snapshot-resume hash = live hash | 1,800 / 1,800 | ✅ |
| Output chunks byte-identical | 66 / 66 | ✅ |

Combo-count histogram (per accepted move): 0: 30,346 · 1: 8,105 · 2: 844 · 3: 156 · 4: 10 · 5: 2. Max pool cycle reached: 2 (cap 64).

## 4. Continuous enforcement

- Backend `test/engine/dynamic-fun/dart-parity.test.mts`: committed Dart fixtures vs TypeScript byte-for-byte, plus a **live** Dart run on fresh seeds (initial 50,000+100; games 5,000+3 greedy/random per difficulty). CI step in `pzd-39-stage-e-pg.yml` sets `PZD_REQUIRE_DART_PARITY=1` and fails on any fail **or skip**.
- Client `packages/puzzle_duel_rules/test/tournament_dynamic_fun_test.dart`: the same cross-language golden hashes, fdlibm anchors, fairness/transition/forgery tests.
- Legacy goldens and checksums (`core-001.v3`, `core-001.v4`, `gen-001.v1`, `gen-001.v2`, fixture drift) unchanged and green.

## 5. Fairness

**Invariant:** same initial envelope + pinned identities + seed + ordered accepted moves ⇒ identical offers, pool, boards, combo trace, score and hash.

- Inputs are exhaustively the UTC date, subgame ordinal, attempt, pinned identities and the ordered accepted moves (SPEC §4). No player/account/device identity, advertising, spending, level, win/loss history, client wall-clock, latency or client randomness. No personalized assistance, rubber-banding or guaranteed combos: the Director reacts only to the shared board state, which is identical for identical moves.
- Two players on the same day receive identical envelopes per subgame (memory, Postgres and HTTP E2E tests assert identical 64-hex hashes).

## 6. Security tests (backend, all fail closed)

| Attack | Result | Test |
| --- | --- | --- |
| Forged score delta | rejected at publication | `f2b-publication.test.mts` |
| Forged `recentShapes` / supply in stored snapshot | `REPLAY_MISMATCH` | `f2b-publication.test.mts`, `ranked-dynamic-fun.test.mts` |
| Forged offers / pool / seed / identities in envelope | parse rejects (closed schema) | `ranked-contract.test.mts`, client rules test |
| Wrong / mixed rules inside a series | `REPLAY_MISMATCH` | `f2b-publication.test.mts` |
| Duplicate idempotency key | idempotent, no second pool draw | `ranked-dynamic-fun.test.mts` |
| Stale revision / out-of-order | rejected, state unchanged | `ranked-dynamic-fun.test.mts` |
| Illegal tap | rejected, pool unchanged | `ranked-dynamic-fun.test.mts`, parity sweep |
| Legacy client claim / board GET | 426, zero claim and manifest rows | `tournament-uat-e2e.test.mts` |
| Restart / re-read | Postgres hashes equal memory | `ranked-dynamic-fun.test.mts` (PG) |
| Expired session, cross-account, late submission, concurrency/failover | existing suites unchanged and green on the shared move core | `stage-e`, `f1-auth`, `f1`, `f1-http`, `f2` |

## 7. Client presentation parity

The client replays the accepted move on the authoritative pre-move envelope; the result must equal the authoritative post-move envelope exactly or the client settles to the server board without cues. Tested in `apps/mobile/test/tournament/tournament_ranked_dynamic_fun_test.dart`.
