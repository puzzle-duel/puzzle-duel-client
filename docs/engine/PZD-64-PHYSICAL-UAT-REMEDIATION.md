# PZD-64 Physical UAT FAIL — Game Feel Remediation Evidence

**Status:** Remediation landed on `feature/PZD-64-gameplay-2` (PR #92 / #103). Explosions remain the owner-approved Celestial Ascension V6 files. Spoken combo lines are off for the current UAT; Dark Titan assets stay in the bundle. Combo Escalation and Celestial Impact V2 are the current presentation candidate (`PZD-64-COMBO-ESCALATION-CELESTIAL-IMPACT-V2.md`). Celestial Placement (320 ms), Reject, and Finale are in the Gameplay 2.0 bundle. Production `sfx/place.wav` stays on Practice and Tournament. Physical device re-UAT **NOT_RUN**. CI PASS ≠ physical UAT PASS. No merge / deploy / flag / Done without owner approval after device UAT.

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
7. Visual combo announcement at each wave ≥2. Spoken lines are off unless Studio opts into Celestial + Dark Titan  
8. Bonus  
9. Final canonical board  

Reduced motion: same ordered frame visits, compressed delays, no flight overlay.

## Audio / haptics

Current contract (`PZD-64-CELESTIAL-ASCENSION-AUDIO.md`):

- One Celestial Ascension file per authoritative `clearImpact` (waves 5+ reuse `clear_wave_5.wav`). Legacy `clear.wav` is not played for these waves.
- Intermediate BRAVO / HARİKA / EFSANE / İNANILMAZ rows stay visual. The default mix does not speak. The final-tier voice path remains, and Studio can opt back in.
- Explosion, voice, and placement/bonus/special buses do not steal each other's players. Ducking stays at unity while voice is off.
- Each real `clearImpact` also starts one progressive haptic pattern and cancels any leftover pulses. `comboAnnounce` does not add a haptic.
- **Restart + Demo** reloads the verified fixture. A dirty board is not played as that demo.
- Cascade 5 expectations remain: 1 used move, 5 waves, score 5100, bonus 3.

Global haptics and global mute are independent. The Settings haptic switch overrides Studio haptic styles. Mute follows the global sound preference.

## Isolation

Staging-only Studio gate (`DiagnosticRuntime.policy.manualReportEnabled`). Tournament / ranked / production occupied / Log Gönder / Inspector / Crash Test unchanged.

## Local automated evidence (latest remediation pass)

- `dart test` gameplay2 UAT + cascade traces: **PASS**
- Flutter gameplay2 timeline / studio / presentation-trace: **PASS**
- Backend `pzd64_uat_fixtures.test.mts`: enriched intermediate assertions

## Terminal audio (2026-12-09)

`Gameplay2StudioSession` owns playback across the in-screen result banner. Finale arms once per terminal presentation identity after the board is committed. Cases: no cascade (placement duration + 80 ms), cascade (latest explosion tail + 100 ms), settled terminal with no new placement, and a result banner that does not replay Finale. Cap is 2000 ms after the board; a late or missing callback does not deadlock, replay, or stop an explosion. Reject is gated at 300 ms and is not queued. Production `GameSfx` round-end audio is unchanged because Studio does not navigate into Practice or Tournament results.

Mocked players do not prove device loudness or timing. Physical listening remains **NOT_RUN**.

Physical iPhone audible + frame-by-frame UAT remains **owner NOT_RUN**.
