# PZD-64 Physical UAT FAIL — Game Feel Remediation Evidence

**Status:** Remediation landed on `feature/PZD-64-gameplay-2` (PR #92 / #103). A later audio pass replaced the generated voices and legacy clear sting with the owner-approved Celestial Ascension V6 explosions and the owner-selected original Dark Titan voices. See `PZD-64-CELESTIAL-ASCENSION-AUDIO.md`. Physical device re-UAT **NOT_RUN**. CI PASS ≠ physical UAT PASS. No merge / deploy / flag / Done without owner approval after device UAT.

## Owner FAIL (recorded)

Rejected Studio tip: client `ca2cefb2d26cbd9174437b899f55d423066721e4`.

| Gap | Symptom |
| --- | --- |
| Cascade fixtures | Advertised 2–5 waves without enough occupied cells / engine verification |
| Audio | SFX IDs mapped; no audible playback / voices |
| Animation | Board jumped to `finalState`; no intermediate waves / survivor flight |
| Special art | Overlay marks rejected |

## Engine-verified cascade fixtures (no engine rule change)

Deterministic single-placement boards in `uat_scenarios.dart` + JSON:

- `PZD64-UAT-cascade_2.json` … `cascade_5.json`
- Each includes: initial board + hash, placement, per-wave `boardBeforeClear` / `boardAfterClear` / `boardAfterShift` (+ hashes), cleared coords, survivor moves, score deltas, `finalBoardHash`, `finalStateHashV4`

Cascade 5 is an engine-searched authentic board (occ ≥ 15 after place). Production `applyMoveV4` / cascade bound unchanged.

## Presentation contract

Studio timeline is derived only from `V4MoveApplied` + `buildGameplay2PresentationFrames`:

1. Placement frame  
2. Match anticipation (pre-clear board)  
3. Special activation (engine activations + presentation wild cue)  
4. Clear impact → after-clear board + explosion  
5. Survivor shift flight (after-clear with sources lifted)  
6. Board stabilize → after-shift / cleared board  
7. Visual combo announcement at each wave ≥2; voice is only the final tier  
8. Bonus  
9. Final canonical board  

Reduced motion: same ordered frame visits, compressed delays, no flight overlay.

## Audio / haptics

Current contract (`PZD-64-CELESTIAL-ASCENSION-AUDIO.md`):

- One Celestial Ascension file per authoritative `clearImpact` (waves 5+ reuse `clear_wave_5.wav`). Legacy `clear.wav` is not played for these waves.
- Intermediate BRAVO / HARİKA / EFSANE / İNANILMAZ rows stay visual. Only the final tier speaks, about 120 ms after the final `clearImpact`.
- Explosion, voice, and placement/bonus/special buses do not steal each other's players.
- **Restart + Demo** reloads the verified fixture. A dirty board is not played as that demo.
- Cascade 5 expectations remain: 1 used move, 5 waves, score 5100, bonus 3.

Haptics still follow the existing preference and are not gated on voice playback. Mute follows the global sound preference.

## Isolation

Staging-only Studio gate (`DiagnosticRuntime.policy.manualReportEnabled`). Tournament / ranked / production occupied / Log Gönder / Inspector / Crash Test unchanged.

## Local automated evidence (latest remediation pass)

- `dart test` gameplay2 UAT + cascade traces: **PASS**
- Flutter gameplay2 timeline / studio / presentation-trace: **PASS**
- Backend `pzd64_uat_fixtures.test.mts`: enriched intermediate assertions

Physical iPhone audible + frame-by-frame UAT remains **owner NOT_RUN**.
