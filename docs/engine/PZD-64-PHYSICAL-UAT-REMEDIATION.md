# PZD-64 Physical UAT FAIL — Game Feel Remediation Evidence

**Status:** Remediation landed on `feature/PZD-64-gameplay-2` (PR #92 / #103). Physical device re-UAT **NOT_RUN**. CI PASS ≠ physical UAT PASS. No merge / deploy / flag / Done without owner approval after device UAT.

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
7. Combo voice at wave ≥2 clear boundary  
8. Bonus  
9. Final canonical board  

Reduced motion: same ordered frame visits, compressed delays, no flight overlay.

## Audio / haptics

Bundled assets under `apps/mobile/assets/sfx/`: place/clear + `g2_*` specials + `voice_bravo|harika|efsane|inanilmaz`.  
`AssetGameplay2Audio` preloads; mute via `syncAudioMuted` / settings. Dedup keys per resolution prevent duplicate SFX/haptics.

## Isolation

Staging-only Studio gate (`DiagnosticRuntime.policy.manualReportEnabled`). Tournament / ranked / production occupied / Log Gönder / Inspector / Crash Test unchanged.

## Local automated evidence (latest remediation pass)

- `dart test` gameplay2 UAT + cascade traces: **PASS**
- Flutter gameplay2 timeline / studio / presentation-trace: **PASS**
- Backend `pzd64_uat_fixtures.test.mts`: enriched intermediate assertions

Physical iPhone audible + frame-by-frame UAT remains **owner NOT_RUN**.
