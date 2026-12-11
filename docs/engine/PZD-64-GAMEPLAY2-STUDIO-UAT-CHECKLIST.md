# PZD-64 — Gameplay 2.0 Studio physical iPhone UAT checklist

**Scope:** Staging-only Studio under Settings. Occupancy candidate **16/15/18**. Production defaults remain **10/15/22**. No ranked/records/XP/badge sync. No `PZD_GAMEPLAY2_ENABLED`. O4 and other owner gates remain open.

**Assets:** Celestial Ascension V6 explosions are **FINAL_APPROVED** and unchanged. Spoken Dark Titan lines are **off** for this UAT; the files stay in the bundle. Celestial Placement, Reject, and Finale are integrated. Gameplay 2.0 placement is the 320 ms celestial file. Production `sfx/place.wav` is unchanged. Progressive haptics are an initial candidate, not a frozen mix. Special-stone artwork and their individual SFX remain candidate.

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
- [ ] Combo copy still walks BRAVO → HARİKA → EFSANE → İNANILMAZ on screen. Nothing is spoken in the default Studio mode
- [ ] Celestial + Dark Titan is an explicit opt-in. Only then: wave 1 silent, wave 2 Bravo, wave 3 Harika, wave 4 Efsane, wave 5+ İnanılmaz
- [ ] Each wave plays its Celestial file (C, D, Eb, G, upper C). Wave 5+ repeats upper C. Tails overlap
- [ ] Bonus move feedback when bonus granted
- [ ] Special stone actual-size previews visible (candidate artwork disclaimer)

## Studio audio comparison (not production Settings)

- [ ] Default mode is Celestial only. Voice and ducking switches are off
- [ ] Celestial + Dark Titan turns the final-tier voice back on. Ducking stays off while voice is off
- [ ] Explosion volume, voice volume, and voice onset stay isolated
- [ ] Global sound mute still silences Studio playback and does not change haptics
- [ ] Accepted placement plays once. Offer selection does not play it. A rejected tap plays Celestial Reject and does not consume a move
- [ ] Rapid rejected taps do not stack. A repeat during the reject clip is dropped
- [ ] Game end, no cascade: placement, then one Finale after the placement tail and the quiet gap. No Finale after an ordinary non-terminal move
- [ ] Game end on Cascade 2 and Cascade 5: every explosion and haptic plays, then one Finale after the tail and the cascade gap. Cascade 5 Restart + Demo itself stays 1 / 5 / 5100 / bonus 3 and does not play Finale
- [ ] The result line appears while Finale can still be playing. It does not start a second Finale. Restart during Finale cancels it
- [ ] Mute during explosions and mute while Finale is pending stop playback and do not resume it. Haptics can stay on while audio is muted
- [ ] Preview buttons say they are not engine verification
- [ ] Haptic comparison: Legacy / Progressive Celestial (default) / Haptics off, plus intensity and W1–W5+ preview
- [ ] Combo Escalation Studio: Legacy vs Celestial Impact V2 (default V2)
- [ ] W1–W5 previews and the W1→W5 sequence use the real board overlay and explosion layer. They do not write a record
- [ ] Reduced-motion preview removes shake, overshoot, traveling particles, and shockwaves. System reduced motion stays on when the OS requests it
- [ ] BRAVO → HARİKA → EFSANE → İNANILMAZ grows in place. One headline. Bonus does not restart it. The next tier continues the size and opacity already on screen
- [ ] Repeating one tier, or choosing a lower tier, shows that tier. The W1→W5 sequence keeps one growing headline and clears itself when it finishes
- [ ] A preview does not replace a cascade that is already resolving
- [ ] A manual board tap follows the same reduced-motion setting as Restart + Demo
- [ ] W2 haptic feels like the previous İNANILMAZ pattern. W3, W4, and W5 feel progressively heavier
- [ ] Settings haptics OFF silences Studio, including preview. Studio cannot turn that preference back on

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

- [ ] Owner listening approval of placement, reject, finale, and the already-final explosions. Spoken lines stay off
- [ ] Owner device approval of Celestial Impact V2 haptics and the fifth-cascade visual (automated tests are not physical approval)
- [ ] Owner visual approval of special artwork / remaining special SFX
- [ ] O4 final balance acceptance
- [ ] Flag / ranked cutover (forbidden in this prep)

## Build / install (worktree)

See Turkish Geliştirme Özeti / Jira for exact SHAs. Commands use this worktree path and device `00008160-001C5C993E80000A`.
