# PZD-64 — Gameplay 2.0 Studio physical iPhone UAT checklist

**Scope:** Staging-only Studio under Settings. Occupancy candidate **16/15/18**. Production defaults remain **10/15/22**. No ranked/records/XP/badge sync. No `PZD_GAMEPLAY2_ENABLED`. O4 and other owner gates remain open.

**Assets:** Celestial Ascension V6 explosions are **FINAL_APPROVED**. Original Dark Titan voices are **selected for this UAT**, not a frozen mix. Special-stone artwork and their individual SFX remain candidate.

## Preflight

- [ ] Trusted TLS health: `curl -i --connect-timeout 5 --max-time 12 https://84-13-66-211.sslip.io/healthz` → HTTP 200
- [ ] Build from feature PR tip (client SHA recorded in Jira / ledger)
- [ ] Install release over existing app (no casual uninstall)
- [ ] Launch from iPhone home icon (detached)

## Staging Settings regression

- [ ] **Log Gönder (UAT)** visible; upload → HTTP 201 + reportId; Inspector correlation
- [ ] **Crash Test (STAGING)** visible; readiness message honest
- [ ] Badge Evolution Studio / Level Frame Studio still open
- [ ] **Gameplay 2.0 Studio** visible only in staging diagnostics block

## Studio — generated COE 16/15/18

- [ ] Easy / Medium / Hard selectable
- [ ] Metrics: ruleset `core-001.v4`, generator `gen-001.v2`, balance `gameplay2.uat.occupied.16/15/18`
- [ ] Easy initial occupied **16**; Med **15**; Hard **18**
- [ ] Seed field + Restart same seed regenerates deterministically
- [ ] Board + offer tray playable; input locked during resolution
- [ ] `celestial:false` (no celestial cloud layer on board)
- [ ] Score / turns update; no write to personal records / XP / badges / ranked

## Specials & cascades (deterministic scenarios)

- [ ] Special: Joker / Bomb / Lightning / Multiplier scenarios load (labeled separately from Generated)
- [ ] Cascade 2 / 3 / 4 / 5+ **Restart + Demo** starts from the verified fixture even if the board was already played
- [ ] Cascade 5 after that demo: used moves **1**, waves **5**, score **5100**, bonus moves **3**
- [ ] Combo copy still walks BRAVO → HARİKA → EFSANE → İNANILMAZ. Only the final tier speaks
- [ ] Wave 1 has no voice. Wave 2 Bravo only. Wave 3 Harika only. Wave 4 Efsane only. Wave 5+ İnanılmaz only
- [ ] Each wave plays its Celestial file (C, D, Eb, G, upper C). Wave 5+ repeats upper C. Tails overlap
- [ ] Bonus move feedback when bonus granted
- [ ] Special stone actual-size previews visible (candidate artwork disclaimer)

## Studio audio comparison (not production Settings)

- [ ] Default mode is Celestial + Dark Titan
- [ ] Celestial only leaves explosions and hides the voice
- [ ] Explosion volume, voice volume, voice onset, voice switch, and ducking switch are isolated
- [ ] Global sound mute still silences Studio playback
- [ ] Haptics still follow the existing haptics preference

## Presentation / a11y

- [ ] Green circle / purple diamond / yellow polygon (hexagon) identity readable
- [ ] Directional arrows readable
- [ ] Explosion / shift presentation fires on clear (reduced motion: flash only)
- [ ] Haptics follow Settings haptics preference (non-fatal if platform blocks)
- [ ] Reduced motion shortens timeline without changing engine outcome

## Metrics panel

- [ ] Initial + current occupied, score, turns used/remaining
- [ ] Specials planned / played / cleared
- [ ] Combo 2+ / 3+ / 4+ / 5+ counts
- [ ] Bonus moves earned, state hash, generation latency

## Honest NOT_RUN until owner completes

- [ ] Owner listening approval of Dark Titan balance and the overall gameplay mix (explosions are already final)
- [ ] Owner visual approval of special artwork / remaining special SFX
- [ ] O4 final balance acceptance
- [ ] Flag / ranked cutover (forbidden in this prep)

## Build / install (worktree)

See Turkish Geliştirme Özeti / Jira for exact SHAs. Commands use this worktree path and device `00008160-001C5C993E80000A`.
