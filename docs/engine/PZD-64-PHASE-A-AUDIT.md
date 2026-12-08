# PZD-64 Phase A — Source Audit, Baseline, Compatibility & Decision Matrix

**Date:** 2026-12-08  
**Status:** Phase A complete (audit + baselines). Style-sheet visual prototypes, 10k simulation corpus, physical UAT, score-epoch owner freeze remain **NOT_RUN / OWNER GATE**.  
**Client branch/HEAD:** `feature/PZD-64-gameplay-2` @ `2bb5500e045e18f034d6d6d713e6a57ed9326e2d` (= `origin/version/0.0.6`)  
**Backend branch/HEAD:** `feature/PZD-64-gameplay-2` @ `051bae8c9fba7347b99cce52d7b452fb195aff32` (= `origin/version/0.0.6`)  
**Canonical spec:** `docs/engine/PUZZLE-DUEL-GAMEPLAY-2.0-TECHNICAL-SPEC-v1.1.md` (484 lines; SHA-256 `a9ac2dd7ba2c79e026abb9e4a51c8462aeaa482654e063c1a585515b46426d4b`). Jira historically cited 485 lines / different blob hash from an earlier artifact path; repository file is the binding copy and contains sections 0–20 intact.  
**Visual rule:** `docs/design/PREMIUM_FRAME_AND_GAMEPLAY_DESIGN_RULE.md`

---

## 1. Ruleset / generator registry (actual)

| Identity | Role today | Evidence |
| --- | --- | --- |
| `gen-001.v1` | Only challenge generator | Dart `GeneratorVersion.gen001V1`; TS `src/generator.mts` rejects other versions |
| `core-001.v1` | Historical fixture / parse path | `RulesVersion.core001V1`; `docs/contracts/gameplay/v1` |
| `core-001.v2` | Generator output rulesVersion | Generator pins `rulesVersion: core-001.v2` |
| `core-001.v3` | Ranked tournament replay / claim pin | `src/tournament/claims/atomic-claim-bootstrap.mts` inserts `'core-001.v3'`; F2-B publication requires v3; Dart/TS `core001v3` engines |
| `core-001.v4` | **Absent** (candidate only in PZD-64 spec) | Repo search: only technical-spec mentions |
| `gen-001.v2` | **Absent** (candidate) | Same |
| `gameplay2.balance.v1` | **Absent** (candidate) | Same |

**Collision check:** candidate IDs are free. Caution: UAT content version string `pzd-42-v4` / directory `docs/tournament/uat-challenges/v4` is **not** a gameplay ruleset `core-001.v4`.

### Legacy profile budgets (immutable)

| Profile | Board | Move limit | Obstacles | Occupied | Supply (limit+2) |
| --- | ---: | ---: | ---: | ---: | ---: |
| easy | 5 | 15 | 1 | 6 | 17 |
| medium | 6 | 12 | 2 | 10 | 14 |
| hard | 7 | 10 | 4 | 16 | 12 |

Sources: `packages/puzzle_duel_rules/lib/src/challenge_generator.dart` `DifficultyProfile`; backend `src/generator.mts` `PROFILES`.

### Scoring (legacy)

`waveScore = 100 × uniqueClearedCount × waveIndex` with waveIndex starting at 1 per move (`resolution.dart`). Checked integer path on v3.

### Piece wire

Shapes: `circle` / `diamond` / `triangle`. Directions: `up` / `right` / `down` / `left`. Color is presentation-only.

---

## 2. Active tournament manifest (actual)

UTC daily production path: `src/tournament/uat/utc-daily-manifest.mts`

- `GENERATOR_VERSION = 'gen-001.v1'`
- Profile sequence: **`['easy','easy','easy','medium','medium','hard']`** (3E / 2M / 1H)
- Each subgame converted via `toV3(...)` → `rulesVersion: 'core-001.v3'`
- Neighbor/fingerprint rejection; 256 attempts; digest via `digestManifestPayload`
- Claim bootstrap persists pinned generatorVersion from subgame and **hardcodes** rules column `'core-001.v3'`

**Series move budget correction vs spec narrative:**

| Assumption | Base moves |
| --- | ---: |
| Spec text “2 each E/M/H” | 74 |
| **Actual live composition 3E/2M/1H** | **79** |
| v4 targets if composition unchanged (25×3 + 22×2 + 20) | 139 |
| v4 targets if forced 2 each (25×2 + 22×2 + 20×2) | 134 |

Owner must confirm whether v4 keeps **3E/2M/1H** composition or changes day structure. Do not silently change composition under gameplay work.

Local UAT registry (`uat-manifest.mts`): active content `pzd-42-v4` with six pinned fixtures; generatorVersion `gen-001.v1`; still rules `core-001.v3` in fixture states.

Practice: `practice_flow.dart` records `GeneratorVersion.gen001V1`; badge allowlists currently `core-001.v1|v2|v3` + `gen-001.v1` only.

---

## 3. Presentation / audio / haptic / visual identity

| Concern | Actual | Notes |
| --- | --- | --- |
| Resolution presentation beat | `kResolutionCompletionBeat = 420ms` (`game_constants.dart`) | Spec keeps 420 ms baseline |
| Script source | `animation_script.dart` from `MoveApplied` | UI does not re-score |
| SFX | `presentation/audio/game_sfx.dart` wav pool + optional coupled haptics | Existing place/reject/clear/cascade assets (not Gameplay 2.0 premium pack) |
| Haptics | `HapticFeedback` light/medium/selection | Not Core Haptics / Android VibrationEffect yet |
| Gameplay atmosphere | `game_screen.dart` `celestial: false` | PZD-65 / design rule: board celestial reserved |
| Normal stones | `#27C99A` circle, `#B533E9` diamond, `#FFC22A` triangle (`game_tokens.dart`) | Preserved |
| Yellow silhouette | Domain `triangle` → `ProtoShapeGeometry.flatTopHexagon` (6 vertices) | Owner said octagon → **OWNER VISUAL GATE**; no change without approval |

---

## 4. PZD-63 / records / XP coupling

- XP rule `progression-001.v1`: **`XP_PER_OFFICIAL_SERIES = 100`** fixed; not a function of gameplay score (`progression-math.mts`).
- Forward-compat tests already forbid score/combo/stone XP sources.
- Therefore score inflation from v4 **does not automatically inflate XP**, but personal-best / leaderboard score comparability still requires an explicit **scoreEpoch / rulesVersion separation** policy before ranked v4 rollout (OWNER GATE).
- Badges practice allowlist must be extended only with registry + sync contract updates when v4 practice is enabled.

---

## 5. Migrations / DB cost (analysis only)

- Staging migrations through **`0014_player_progression`**
- Stage F2 SQL through **`0012_utc_daily_manifest`**
- No PZD-64 migration drafted. Prefer reuse of pinned manifest + move ledger + rulesVersion columns. Additive migration only if schema audit proves new columns required; plan/backup/restore/owner apply gates unchanged. **No apply in Phase A/B.**

---

## 6. Baseline tests executed (this Phase A)

| Suite | Command / scope | Result |
| --- | --- | --- |
| Dart `puzzle_duel_rules` | `dart test` in package | **140 PASS** |
| Dart generator focused | `dart test test/challenge_generator_test.dart` | **21 PASS** |
| Backend generator | Node 26 + `PZD_GENERATOR_FIXTURES=<client>/docs/contracts/generator/gen-001.v1/fixtures` `npm run test:generator` | **17 PASS** |
| Backend core-001.v3 | same Node, `npm run test:core001v3` | **75 PASS** |
| Stage-D v3 checksums | `npm run test:stage-d-checksums` | **verified 33; fail 0** |
| Client gameplay v1 CHECKSUMS | `shasum -a 256 -c` | **27 OK** |
| Client gameplay v2 CHECKSUMS | `shasum -a 256 -c` | **8 OK** |
| Client gen-001.v1 CHECKSUMS | `shasum -a 256 -c` | **OK** (15 fixtures) |
| Staging `/healthz` | `https://84-13-66-211.sslip.io/healthz` | **HTTP 200** trusted TLS |
| Full Dart↔TS Stage-D parity runner | `npm run test:stage-d-parity` | **NOT_RUN** this session (checksums OK; parity runner deferred) |
| 10k balance simulation | — | **NOT_RUN** |
| Actual-size special style sheets | — | **NOT_RUN** (owner visual gate) |
| Physical Log Gönder / device UAT for PZD-64 | — | **NOT_RUN** |

Note: bare `node --test *.mts` on Node 20 fails (needs Node **26** + `--experimental-strip-types` as in `package.json`). Generator parity fails closed without `PZD_GENERATOR_FIXTURES`.

---

## 7. Decision matrix

### Established (safe to implement as testable candidates; not production activation)

| ID | Decision | Binding source |
| --- | --- | --- |
| E1 | Preserve legacy v1/v2/v3 parsers, goldens, hashes, gen-001.v1 budgets | Spec §0–3; AGENTS immutable gameplay |
| E2 | New ruleset candidate ids: `core-001.v4`, `gen-001.v2`, `gameplay2.balance.v1` | Spec §3; collision-free |
| E3 | Owner profile targets: M 25/22/20; occupied 10/15/22; specials 5/4/3; B 8/6/5; T=M+B; supply T+2 | Spec Rev 1.1 / Jira |
| E4 | Four specials same release; Joker+Bomb first engine milestone; Lightning+Multiplier next | Jira kickoff |
| E5 | Combo = completed match→shift waves only; special chain ≠ extra combo | Spec §5 |
| E6 | Candidate score: `100 × cleared × waveIndex × (multiplier?2:1)`; no extra bomb/chain score types | Spec §5 |
| E7 | Presentation never decides ranked outcome; 420 ms baseline; Practice/Tournament shared timeline | Spec §10; design rule §6 |
| E8 | Artwork V2 language for special marks; keep green circle / purple diamond / current yellow polygon until silhouette gate | Design rule §6 |
| E9 | XP remains official_series +100 unless separate PZD-63 change approved | progression-001.v1 |
| E10 | No migration/deploy/flag/main-merge without owner | AGENTS / Spec §0 |

### Explicit candidates (implement behind version pin; freeze after sim/review)

| ID | Candidate | Freeze gate |
| --- | --- | --- |
| C1 | Wild multi-joker assignment priorities + max 3 jokers/manifest | Fixture oracle + owner semantics review |
| C2 | Bomb 3×3 Chebyshev; lightning ray stops at obstacle; multiplier non-stacking ×2 per wave | ENG-04…08 fixtures |
| C3 | Special schedule windows + type weights / coverage policies | Simulation + owner balance review |
| C4 | Opportunity Engine beam 12 / depth 10k / 16 candidates | CPU evidence + owner |
| C5 | Bonus grant table 3→+1, 4→+2, 5+→+3 with caps | ENG-13 fixtures + replay |
| C6 | Animation timings, SFX motif, haptic patterns, voice copy | Visual/audio physical UAT |
| C7 | Wire field names for kind/axis/factor | Schema review (Phase B) |

### Owner approval required before binding / ranked rollout

| ID | Open question | Why blocking |
| --- | --- | --- |
| O1 | **scoreEpoch** / leaderboard & PB separation for legacy vs gameplay2 scores | Spec §14 release blocker |
| O2 | Yellow **hexagon vs octagon** silhouette | Owner wording vs source; no silent change |
| O3 | Keep daily composition **3E/2M/1H** vs change to 2/2/2 under v4 | Affects series duration targets (139 vs 134 base) |
| O4 | Final balance acceptance after ≥10k seed sims + human UAT | Spec §9 |
| O5 | Energy bar scope (explicitly **not** second special source this revision) | Spec §7.0 |
| O6 | Staging migration apply / feature flag / weekly cutover / Done | Operational authorization |
| O7 | Premium audio asset license / original production pack | Spec §11; no placeholder finals |

---

## 8. Observability / regression constraints

- Log Gönder absolute no-regression (guest + verified, HTTP 201, Inspector) — physical proof **NOT_RUN** for this feature branch build.
- No auth/profile/XP/badge/ads/share regressions as acceptance criteria.
- New diagnostic fields (rulesVersion/generatorVersion/balanceVersion/waveCount/…) must extend allowlists on client+backend together when introduced.

---

## 9. Next phase

**Phase B:** canonical `docs/contracts/gameplay/v4` schema + fixture skeleton + shared decision notes; keep candidates labeled; no ranked activation.  
**Phase C:** Dart/TS v4 resolve starting with Joker+Bomb; legacy suites must stay green.
