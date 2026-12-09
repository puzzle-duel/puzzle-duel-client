# PZD-64 — Combo Escalation & Celestial Impact V2

**Status:** Presentation candidate on `feature/PZD-64-gameplay-2` (client PR #92). Content commit `efd3a79b8b0819a3a7f6ab4f7c49bc164d107f2d`. Values are physical-UAT tuning, not a frozen mix. Approved WAV files were not regenerated, normalized, remixed, pitch-shifted, or replaced. Voice stays off by default. Engine rules, scores, the generator, special stones, and authoritative state are unchanged. Physical iPhone feel and frame-time measurement are **NOT_RUN**. No merge, deploy, production flag, or ranked cutover.

## Visual profile

`ComboEscalationProfile` is the only tier table. Typography, explosion radius, particle budget, light, shockwaves, and shake read it. Waves above five keep their own copy and use tier 5 intensity.

| Parameter | W1 | W2 BRAVO | W3 HARİKA | W4 EFSANE | W5 İNANILMAZ |
| --- | ---: | ---: | ---: | ---: | ---: |
| Font size | — | 30 | 38 | 46 | 56 |
| Font weight | — | 800 | 900 | 900 | 900 |
| Entry overshoot | — | 1.12× | 1.20× | 1.28× | 1.36× |
| Typography glow | — | 4 dp | 8 dp | 14 dp | 22 dp |
| Typography duration | — | 750 ms | 1000 ms | 1250 ms | 1650 ms |
| Core | — | `#5EEAD4` | `#C4B5FD` | `#FCD77B` | `#FFF2D0` |
| Glow | — | `#16C7AE` | `#9564F9` | `#EFAC35` | `#CF9AFF` |
| Support | — | `2× COMBO` | `3× COMBO` | `4× COMBO` | `5× COMBO` |
| Explosion radius | 1× | 1.2× | 1.5× | 1.9× | 2.5× |
| Particle budget | 8 | 14 | 24 | 36 | 56 |
| Light | 25% | 40% | 60% | 80% | 100% |
| Shockwaves | 0 | 1 | 1 | 2 | 3 |
| Visual shake | 0 | 0 | 1 dp | 3 dp | 5 dp |

The particle budget is the whole wave. It is not multiplied by the number of cleared stones. Local bursts keep the stone color. The tier color is an extra energy layer. Stone assets, arrows, board geometry, the offer tray, and the production background are unchanged. Yellow remains the current hexagon glyph. This task does not switch it to an octagon.

## Typography keyframes

Normalized progress, ease-out between marks. Overshoot is the tier value.

| Progress | Scale | Opacity | Vertical translation |
| ---: | ---: | ---: | ---: |
| 0% | 0.45× | 0 | +16 dp |
| 14% | tier overshoot | 1 | 0 |
| 25% | 0.96× | 1 | 0 |
| 36% | 1.00× | 1 | 0 |
| 75% | 1.00× | 1 | 0 |
| 100% | 1.06× | 0 | −20 dp |

The headline is centered on the board grid, not on the board-plus-tray column. One shared scale, taken from the widest capped headline at its peak scale, keeps W2 through W5 monotonic and inside the board on 5×5, 6×6, and 7×7 widths. Turkish and English headlines stay on the existing copy. W6+ remains `DURDURULAMAZ!` / `UNSTOPPABLE!` at tier 5 intensity, with a `6× COMBO` support line.

A later cascade seeks the motion to 14% instead of restarting from invisible. The same wave, including a bonus grant, does not restart or downgrade the headline. The headline may finish after the board unlocks. A new resolution, scenario reload, background, or dispose drops it. The overlay key is generation plus resolution.

Reduced motion keeps the tier color and a short opacity fade. Scale stays 1. Shake, traveling particles, and shockwaves are omitted. The OS reduced-motion setting is never forced off. Studio can preview reduced motion only while the OS setting is off.

## Haptic identities

W1 stays the clean impact `(0 ms, 0.48, 0.40)`.

W2 BRAVO is the previous İNANILMAZ transient row, unchanged:

| Onset | Intensity | Sharpness |
| ---: | ---: | ---: |
| 0 ms | 0.45 | 0.52 |
| 45 ms | 0.60 | 0.66 |
| 95 ms | 0.78 | 0.80 |
| 150 ms | 0.94 | 0.92 |
| 220 ms | 1.00 | 1.00 |

W3 HARİKA, about 370 ms. Crystal resonance:

| Time | Kind | Character |
| --- | --- | --- |
| 0 ms | transient 0.92 / 0.70 | Opening impact |
| 0–210 ms | continuous 0.40→0.74→0.56 | Rising body |
| 250 ms | transient 1.00 / 0.88 | Secondary impact |
| 268–370 ms | continuous 0.50→0.10 | Short decay |

W4 EFSANE, 490 ms. Titan impact:

| Time | Kind | Character |
| --- | --- | --- |
| 0 ms | transient 1.00 / 0.42 | Heavy, low-sharpness hit |
| 0–300 ms | continuous 0.50→0.84→0.68 | Dense rising weight |
| 210 ms | transient 1.00 / 0.90 | Shockwave accent |
| 320–490 ms | continuous 0.48→0.06 | Low-sharpness decay |

W5 İNANILMAZ, 680 ms. One celestial gesture. The optional anticipation before 0 ms is omitted so `clearImpact` is not delayed.

| Time | Kind | Character |
| --- | --- | --- |
| 0 ms | transient 1.00 / 1.00 | Divine impact, aligned with the WAV |
| 0–150 ms | continuous 0.80→1.00→0.88 | Dense release |
| 150 ms | transient 1.00 / 0.94 | Shockwave I |
| 150–280 ms | continuous 0.72→0.90→0.68 | Sharpness rises, then eases |
| 280 ms | transient 0.96 / 0.90 | Shockwave II |
| 280–450 ms | continuous 0.60→0.36→0.16 | Aftershock |
| 450–680 ms | continuous 0.18→0.00 | Fade to silence |

Intensity and sharpness stay in 0..1. Studio intensity scales intensity only. Duration stays at or below 750 ms.

## Priority

1. W5 Celestial Impact
2. W4 Titan Impact
3. W3 Crystal Resonance
4. W2 Rising Impact
5. W1 Normal
6. Bonus and special
7. Placement

A higher cascade replaces a lower one. Bonus, special, `comboAnnounce`, and placement do not cut an active W4 or W5. `comboAnnounce` still has no haptic. A new accepted resolution, reload, background, dispose, and the global haptic preference cancel immediately. The W5 tail is allowed to finish when none of those arrive. Explicit Studio previews may replace the active pattern so the owner can compare a lower tier on purpose.

## Native bridge

Channel `pzd/gameplay2_haptics`. One iOS `CHHapticEngine`. Payloads may carry `pulses` and `events`. Events use `hapticTransient`, `hapticContinuous`, and `CHHapticParameterCurve` for intensity and sharpness. An empty event list still plays the transient pulses, so W1 and W2 use the existing transient path.

Android amplitude control rasterizes the envelope into 8 ms waveform steps, capped at 750 ms, with silence at amplitude 0. Devices without amplitude control play the transient hits and their silent gaps only. They do not turn the continuous body into a long buzz, and they do not swap vibration with silence. API 24–25 stays a single short pulse. Cancel still runs on background, dispose, and an explicit preference change.

A late unsupported callback is ignored after cancel or dispose. The director does not start a new engine per cascade.

## Audio sync

`clearImpact` is the shared anchor for the explosion WAV, the main haptic, the crystal burst, the light impulse, and the headline entrance. `comboAnnounce` updates the same headline a few milliseconds later and does not restart it. Placement, reject, Finale, explosion tails, voice-off, mute independence, and the asset checksums stay as they were. No extra piano, bomb, voice, or synthetic layer was added.

## Performance constraints

Particle counts are capped per wave and built once per burst. The explosion painter sits in its own `RepaintBoundary` and does not rebuild the grid. Shake uses `transformHitTests: false`, so input cells stay on their logical positions. Effects are `IgnorePointer`. There is no full-screen white flash. This document does not claim 60 Hz or 120 Hz device performance. That measurement is **NOT_RUN**.

## Tests

Local `flutter analyze` on the Gameplay 2.0 presentation paths: **No issues**. The Gameplay 2.0 suite (timeline, studio, presentation trace, haptics, combo escalation, audio director, playback, assets, terminal audio) was **57 PASS / 0 FAIL**. Cascade 5 remains 1 move, 5 waves, score 5100, bonus 3, and the same `stateHashV4`. A Studio preview of W5 does not change that hash.

Native checks on this machine: `flutter build ios --debug --no-codesign` produced `build/ios/iphoneos/Runner.app` (Xcode 64s, exit 0). `flutter build apk --debug` produced `build/app/outputs/flutter-apk/app-debug.apk` (Gradle assembleDebug 387s, exit 0). These compile the Core Haptics and waveform bridges. They do not measure felt haptics or frame time.

Covered here: tier mapping and monotonic type size, Turkish and English copy, peak-width fit, keyframes, retarget and bonus continuity, reduced-motion scale of 1, dispose, W2 equal to the former W5 pulses, W3–W5 continuous plus transient events, envelope bounds, intensity scaling, channel payload, `comboAnnounce` silence, bonus and placement not cancelling W5, a higher wave replacing a lower one, preference-off and dispose cancellation, a stale unsupported callback, reduced-motion haptic parity, particle budget 56, shake hit-test isolation, and Legacy versus Celestial Impact V2 in Studio.

## Physical UAT

Install the branch tip that contains this commit. Do not detach HEAD. Launch from the home icon.

1. Open staging Settings → Gameplay 2.0 Studio. Confirm Combo Escalation Studio defaults to Celestial Impact V2.
2. With sound and haptics on, and Reduced Motion off, play Cascade 5 Restart + Demo. Expect BRAVO, then HARİKA, then EFSANE, then İNANILMAZ as one growing headline. W2 should feel like the old maximum. W5 should feel like one long celestial release, not a row of identical taps.
3. Repeat with the reduced-motion preview. Colors and haptics remain. Shake, shockwaves, and the large overshoot do not.
4. Toggle Legacy and confirm the older callout and burst return.
5. Confirm Cascade 5 metrics stay 1 / 5 / 5100 / bonus 3.
6. Log Gönder on this build is a separate check and stays **NOT_RUN** until the owner runs it.

## Known limits

- Android devices without amplitude control cannot play the continuous body. They get the transient rhythm only.
- The pre-impact anticipation is not scheduled. The hit stays on `clearImpact`.
- Simulator and unit tests do not measure device frame time or the felt difference between W3, W4, and W5.
- Yellow stone geometry is unchanged.
