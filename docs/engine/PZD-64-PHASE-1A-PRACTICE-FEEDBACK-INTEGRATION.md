# PZD-64 — Phase 1A: Production Practice Feedback Integration

**Status:** Presentation integration on `feature/PZD-64-gameplay-2` (client PR #92). Owner physically approved Celestial Impact V2 in Gameplay 2.0 Studio; this phase ports that **exact** approved feedback into existing production Practice. Physical Practice UAT on the owner iPhone is the next gate (**NOT_RUN** until the signed staging install is exercised). No merge, deploy, production rules activation, Tournament cutover, or PZD-64 Done.

## Owner-approved scope change

Integrate Celestial Ascension audio, Combo Escalation typography, progressive crystal explosions, tier lighting, particles, shockwaves, visual board shake, and Progressive Haptics V2 into the **existing** Practice screen.

This is presentation-only. It is **not** a Gameplay 2.0 rules migration.

| In scope | Out of scope (deferred) |
| --- | --- |
| Practice Celestial feedback | Special stones / Joker / Bomb / Lightning / Multiplier |
| Shared presentation reuse | Bonus moves / bonus UI / energy bar |
| Staging activation + rollback | New scoring / generator / ruleset activation |
| Legacy SFX/haptic suppression for handled events | Tournament presentation cutover |
| Practice UAT from Home → Practice | Ranked gameplay cutover / backend changes |

Phase **1B** (combo-friendly engine + generator) and Phase **2** (Tournament) remain deferred until after Practice physical UAT.

## Shared presentation architecture

Studio remains the isolated tuning surface. Practice reuses the same approved modules:

- `gameplay2_combo_escalation.dart` — tier table (fonts, overshoot, particles, shockwaves, shake)
- `gameplay2_combo_overlay.dart` — centered retargeting typography
- `gameplay2_explosion_layer.dart` — crystal bursts, light, shockwaves, `Gameplay2VisualShake`
- `gameplay2_haptics.dart` — Progressive Haptics V2 + native `pzd/gameplay2_haptics`
- `gameplay2_audio.dart` — Celestial Ascension WAV orchestration
- `gameplay2_cues.dart` — shared combo / explosion cue types (extracted from Studio session)

Practice does **not** import `Gameplay2StudioSession` or drive V4 Studio controllers.

### Practice adapter

`Gameplay2PracticeFeedbackController` consumes the authoritative Practice `AnimationScript` / `AnimationStep` stream from the existing Flame board:

1. `AccessibleBoard` starts a script → `beginResolution(script)`
2. `PuzzleBoardGame` emits each step via `onAnimationStep` at the same moment legacy SFX would have fired
3. Adapter maps place / clear / settle into shared directors and overlay cues
4. Reject and game-end are wired from `PracticeFlow` (not recomputed in presentation)

Clear impacts are the sync anchor for explosion WAV, main haptic, crystal fragmentation, lighting impulse, combo entrance, and shockwaves. The displayed combo number equals the completed cascade wave count from the engine trace.

Flame continue to own stone place / clear / shift visuals and timing. Presentation effects do **not** extend input locks to finish audio/haptics/typography.

## Practice event mapping

| Authoritative Practice event | Celestial V2 response |
| --- | --- |
| Accepted board placement (`AnimationStepKind.place`) | Celestial place WAV + placement haptic |
| Rejected placement (`MoveFeedbackKind.rejected`) | Celestial reject WAV (no progressive haptic) |
| Clear wave N | Explosion WAV W1–W5+, progressive haptic, explosion cue, combo ≥W2 |
| Survivor shift | Existing Flame flight only (no Studio shift layer) |
| Game ended (`PracticeFlow` record path) | Celestial Finale once per presentation identity |
| Offer tray select | Selection haptic only — **no** place WAV (avoids duplicate) |

Never emitted in Phase 1A Practice: `specialActivation`, `bonusGrant`, bonus-move copy, special-stone SFX.

## Activation and rollback

`PracticeCelestialFeedbackConfig`:

- Compile-time: `--dart-define=PZD_PRACTICE_CELESTIAL_FEEDBACK` (**default true**)
- Runtime gate: staging diagnostic environment only (`PZD_STAGING_BASE_URL` or `PZD_DIAGNOSTIC_ENV=staging`)
- Guests and authenticated players both receive the experience on staging UAT builds
- Tournament remains on the legacy `GameSfx` + `TournamentHaptics` path (`AccessibleBoard.celestialFeedback == null`)
- Studio remains available under Settings diagnostics
- Immediate rollback: `--dart-define=PZD_PRACTICE_CELESTIAL_FEEDBACK=false`
- Production stays OFF even if the define is accidentally true

Presentation activation is **separate** from `PZD_GAMEPLAY2_ENABLED` / `core-001.v4` / `gen-001.v2`.

## Legacy audio and haptic suppression

When Celestial Practice feedback is active:

- `PuzzleBoardGame.suppressLegacySfx = true` — no place/clear/cascade/chain `GameSfx`
- `PracticeFlow` skips script-arm `cleared()` / `accepted()` haptics
- Reject uses Celestial reject instead of `GameSfxEvent.reject` + `rejected()` haptic
- Round end uses Celestial Finale instead of `GameSfxEvent.roundEnd` + `completed()` haptic
- Offer select does not play legacy place WAV

Mute follows `GameSfxScope`. Haptics follow `controller.settings.haptics`. The two remain independent. Background / restart / dispose call `invalidate()` + haptic cancel.

### Physical UAT — haptics hotfix

Owner UAT on `5c1778a`: animations **PASS**, SFX **PASS**, haptics **FAIL** (no vibration in Practice).

Root cause: `Gameplay2PracticeFeedbackController` defaulted to `Gameplay2HapticDirector()` which uses `RecordingHapticTransport` (records only). Studio already injects `NativeGameplay2HapticTransport()`.

Remediation: production Practice composition uses `Gameplay2PracticeFeedbackController.forProductionPractice` → `Gameplay2HapticDirector(transport: NativeGameplay2HapticTransport(), intensity: 1)`. Director default transport unchanged; recording remains test-injection only. Native MethodChannel regression: `gameplay2_practice_native_haptics_test.dart`. Physical haptics re-UAT **NOT_RUN** until the corrected install.

## Approved animation contract (unchanged)

| Tier | Font | Overshoot | Duration | Particles | Shockwaves | Shake |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| W1 Normal | — | — | — | 8 | 0 | 0 dp |
| W2 Bravo | 30 | 1.12× | 750 ms | 14 | 1 | 0 dp |
| W3 Harika | 38 | 1.20× | 1000 ms | 24 | 1 | 1 dp |
| W4 Efsane | 46 | 1.28× | 1250 ms | 36 | 2 | 3 dp |
| W5 İnanılmaz | 56 | 1.36× | 1650 ms | 56 | 3 | 5 dp |

Reduced motion: no shake / traveling particles / shockwaves / typography overshoot; readable combo + tier identity + approved haptic identity remain.

## Regression boundaries

Must not change: Practice rules/scoring, generator/seeds, legal moves, board sizes, Tournament engine/presentation/timer, ranked validation, personal records, badges, XP, auth, guest access, ads, Log Gönder, Inspector, approved audio checksums, yellow stone renderer.

## Physical UAT checklist (owner)

Open **Home → Practice** (not Studio). Staging signed install from this branch.

- [ ] Easy / 5×5 — place, reject, natural cascades, Finale
- [ ] Medium / 6×6 — sync of sound/haptic/typography/explosion
- [ ] Hard / 7×7 — rapid successive moves, restart cancel, mute/haptics independence
- [ ] Reduced Motion — readable combo, no shake/particles/shockwaves/overshoot
- [ ] Stone visibility / board hit-testing / navigation / records / ads unchanged
- [ ] Log Gönder + Crash Test still visible and functional

## Deferred scope

- **Phase 1B:** combo-friendly engine + generator integration for Practice
- **Phase 2:** Tournament shared presentation cutover
- Production flag activation after owner Practice UAT approval
- Special stones, bonus moves, energy bar, new scoring

## Evidence

Automated Practice-adapter coverage: `apps/mobile/test/presentation/gameplay2_practice_feedback_test.dart`.

Physical Practice feel on the owner iPhone: **NOT_RUN** until the staging install UAT above.
