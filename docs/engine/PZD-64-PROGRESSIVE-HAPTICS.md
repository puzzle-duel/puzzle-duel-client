# PZD-64 — Progressive Celestial haptics

**Status:** The wave table in this file is the previous transient-only candidate. Combo Escalation V2 supersedes it: [`PZD-64-COMBO-ESCALATION-CELESTIAL-IMPACT-V2.md`](PZD-64-COMBO-ESCALATION-CELESTIAL-IMPACT-V2.md). W2 now uses the old W5 row exactly. W3–W5 add continuous resonance. A lower-priority cue does not cancel an active W4 or W5. Physical feel remains **NOT_RUN**. No merge, deploy, production activation, or ranked cutover.

## What triggers a pattern

Wave identity comes only from the authoritative engine trace. `Gameplay2HapticDirector` emits:

| Event | Pattern | Notes |
| --- | --- | --- |
| `placementAccepted` | one soft pulse | Once per accepted placement |
| `clearImpact` | W1–W5+ table below | Same moment as that wave's Celestial WAV |
| `specialActivation` | one short pulse | Existing special audio was not redesigned |
| `bonusGrant` | one short pulse | |
| `comboAnnounce` | none | Visual combo copy still appears. No extra `heavyImpact` |

Offer selection and a rejected placement do not emit a Gameplay 2.0 haptic. A repeated presentation event is ignored by the session dedupe key.

A higher cascade may replace a lower one. Bonus, special, and placement cues do not truncate an active combo reward. Scenario reload, a new accepted resolution, background, disposal, and the global haptic preference turning off cancel immediately. None of this waits on the engine clock, the board timeline, or scoring.

Reduced motion keeps the same pattern identity. It does not change cascade timing inside the rules engine.

## Previous transient-only tuning

This table is historical. The live patterns are in the Combo Escalation V2 document.

Format: onset ms, intensity 0..1, sharpness 0..1. Sharpness is part of the candidate so later waves feel tighter. The Studio intensity control scales intensity only, from 0.50 to 1.00, and does not push a peak above 1.

| Cue | Pulses (onset, intensity, sharpness) |
| --- | --- |
| Placement | (0, 0.22, 0.28) |
| Wave 1 | (0, 0.48, 0.40) |
| Wave 2 | (0, 0.38, 0.46), (65, 0.62, 0.64) |
| Wave 3 | (0, 0.38, 0.48), (55, 0.55, 0.62), (115, 0.76, 0.80) |
| Wave 4 | (0, 0.42, 0.50), (55, 0.57, 0.64), (110, 0.73, 0.78), (175, 0.90, 0.94) |
| Wave 5+ | (0, 0.45, 0.52), (45, 0.60, 0.66), (95, 0.78, 0.80), (150, 0.94, 0.92), (220, 1.00, 1.00) |

Wave numbers above 5 reuse the Wave 5+ row.

## Native bridge

Channel name: `pzd/gameplay2_haptics`. No new package.

iOS (`PzdGameplay2Haptics` in `AppDelegate.swift`):

- `CHHapticEngine` with transient events only.
- `prepare` starts the engine when `supportsHaptics` is true.
- `resetHandler` restarts the engine. Background stops it. Foreground starts it again if it had been prepared.
- Each `play` stops the previous player, then starts one pattern.
- Unsupported hardware returns `supported: false`. Dart then plays a single `HapticFeedback` impact chosen from the peak intensity. It does not loop a long vibration.

Android (`MainActivity`):

- `VibrationEffect.createWaveform` when the device can control amplitude. Each pulse is 12–26 ms. Gaps are silence (amplitude 0).
- Devices without amplitude control still get the same on/off rhythm.
- `VIBRATE` is declared. `vibrator.cancel()` runs before every new pattern and on cancel/dispose.
- No vibrator returns `supported: false` and uses the same single-impact fallback.

## Studio

Staging Gameplay 2.0 Studio only. Production Settings are unchanged.

- Legacy: one existing impact per placement, clear, special, or bonus. No combo impact.
- Progressive Celestial: the table above. This is the default.
- Haptics disabled: Studio plays nothing.

The global Settings haptic switch wins. When it is off, Studio cannot preview or play a pattern. Sound mute does not change haptics, and the haptic switch does not change audio.

Changing style writes the existing `screenOpened` breadcrumb (`gameplay2_studio_haptic_legacy`, `gameplay2_studio_haptic_progressive`, or `gameplay2_studio_haptic_off`). No new `LogCode`, Inspector field, or HTTP call.

## Evidence

Automated mapping, cancellation, preference-off, mute independence, reduced-motion identity, unsupported fallback, and Cascade 5 (1 move / 5 waves / 5100 / bonus 3, unchanged `stateHashV4`) are in the gameplay2 Flutter tests recorded in `docs/DEVELOPMENT-HISTORY.md`.

How the pulses feel on the owner iPhone is **NOT_RUN**.
