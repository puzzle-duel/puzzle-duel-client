# PZD-64 — Celestial Ascension audio

**Status:** Owner-approved explosion assets stay byte-for-byte on `feature/PZD-64-gameplay-2` (client PR #92). Spoken combo lines are **disabled for the current UAT**. Dark Titan files and the one-voice player remain for a later opt-in. The owner placement WAV was **not on disk** at integration time, so Gameplay 2.0 still uses the existing `sfx/place.wav` for placement. Physical listening and haptic feel remain **NOT_RUN**. No merge, deploy, production activation, or ranked cutover.

Machine-readable checksums: [`PZD-64-AUDIO-ASSET-MANIFEST.json`](PZD-64-AUDIO-ASSET-MANIFEST.json).

## Asset contract

Nine PCM signed-16-bit stereo 48 kHz WAV files. Playback may change runtime gain. The files are not resampled, trimmed, normalized, compressed, pitch-shifted, equalized, or given extra reverb.

| Cascade wave | Note | Repository asset |
| --- | --- | --- |
| 1 | C / Do | `assets/sfx/celestial_ascension/clear_wave_1.wav` |
| 2 | D / Re | `assets/sfx/celestial_ascension/clear_wave_2.wav` |
| 3 | Eb / Mi bemol | `assets/sfx/celestial_ascension/clear_wave_3.wav` |
| 4 | G / Sol | `assets/sfx/celestial_ascension/clear_wave_4.wav` |
| 5+ | C / upper octave | `assets/sfx/celestial_ascension/clear_wave_5.wav` |

Each explosion file is 274604 bytes, 68640 frames, 1430 ms. Approval: **FINAL_APPROVED**.

| Final wave count | Visual announcements | Voice asset | Source filename |
| --- | --- | --- | --- |
| 1 | Normal explosion | none | — |
| 2 | BRAVO | `dark_titan/voice_bravo.wav` | `PZD_Owner_Dark_Titan_bravo.wav` |
| 3 | BRAVO → HARİKA | `dark_titan/voice_harika.wav` | `PZD_Owner_Dark_Titan_harika.wav` |
| 4 | BRAVO → HARİKA → EFSANE | `dark_titan/voice_efsane.wav` | `PZD_Owner_Dark_Titan_efsane.wav` |
| 5+ | BRAVO → HARİKA → EFSANE → İNANILMAZ | `dark_titan/voice_inanilmaz.wav` | `PZD_Owner_Dark_Titan_inanilmaz.wav` |

Voice approval: **OWNER_SELECTED_FOR_IN_GAME_UAT**, then **disabled for the current UAT**. The four Dark Titan files stay in the bundle. Previously generated TTS voices stay removed. The default mix is Celestial only, voice off, ducking off. `voiceAllowed` is false, so nothing is armed, delayed, or left pending. Selecting **Celestial + Dark Titan** in Studio is the explicit opt-in that turns the final-tier voice and ducking back on.

### Placement asset

The owner asked for `PZD_Celestial_Placement.wav` (SHA-256 `44e8129c3e59929e32a41a2e2b4648bf21b08ee0b1708a5e87e91896f1fee7c7`) at `apps/mobile/assets/sfx/celestial_ascension/place.wav`. That file was not beside the approved explosion pack. A different file, `PZD_Celestial_Placement_Cascade_Demo.wav` (6.5 s, SHA-256 `4268d86bc63e3ad2e419c89f1c3100589696950f48186def69bb12daecff3ddb`), was present and was not copied. Placement still plays once per `placementAccepted` on the SFX bus, using the existing Gameplay 2.0 place asset. The five explosion checksums are unchanged.

## Playback

`Gameplay2PlaybackDirector` decides what may play. `AssetGameplay2Audio` owns three independent player buses:

1. **Explosion** — up to 10 players, five prewarmed. A busy player is never stopped to start the next wave. Overlapping tails are intended. While `n` explosions are active, runtime gain is `explosionVolume * duck * max(0.45, 1/sqrt(n))` so stacked tails do not clip. That headroom is mix, not a file edit.
2. **Voice** — one dedicated player, kept for a later UAT. With the default mix it never receives a clip. When Studio opts back into Celestial + Dark Titan, exactly one final-tier voice is armed from the last `clearImpact`. Onset default is **120 ms** and does not delay the engine. A newer eligible voice replaces the single pending slot. Scenario reload, background, mute, voice-off, and dispose drop that slot. Ducking stays at unity while voice is not allowed, even if a caller asks for ducking.
3. **SFX** — placement, rejection, bonus, and the existing special-stone files. They do not take the voice or explosion players. Joker, Bomb, Lightning, and Multiplier assets were not redesigned. The legacy `clear.wav` sting and `g2_combo.wav` are not played for these cascades. Intermediate combo rows stay visual.

Global mute still follows the shared sound preference via `GameSfxScope`. Studio mix controls are not added to production Settings.

Initial Studio values, not a frozen mix: explosion gain 1.0, voice gain 1.0. Duck −3 dB / 60 ms / 180 ms applies only while a final voice is actually allowed to play.

Haptics are a separate bus. See [`PZD-64-PROGRESSIVE-HAPTICS.md`](PZD-64-PROGRESSIVE-HAPTICS.md). Muting sound does not mute haptics.

## Studio

Gameplay 2.0 Studio (staging diagnostics only) defaults to **Celestial only**. **Celestial + Dark Titan** is the explicit voice opt-in. The voice and ducking switches stay off and disabled in the default mode. Separate controls remain: explosion volume, voice volume, voice onset (0–400 ms).

Changing the mode writes an existing `screenOpened` breadcrumb (`gameplay2_studio_audio_with_voice` or `gameplay2_studio_audio_sfx_only`). No new `LogCode`, no Inspector field, no HTTP change.

Cascade **Restart + Demo** reloads the verified fixture before the placement. `applySuggestedTap` refuses a board whose `stateHashV4` no longer matches that fixture. Cascade 5 remains 1 used move, 5 waves, score 5100, bonus 3.

## Non-changes

`core-001.v4`, `gen-001.v2`, production occupied 10/15/22, Studio occupied 16/15/18, special budgets 5/4/3, ranked play, records, XP, badges, auth, ads, Log Gönder, and the diagnostic contract are unchanged.

## Evidence

Focused Flutter gameplay2 audio/timeline/studio tests and `flutter analyze` on `apps/mobile` are recorded in `docs/DEVELOPMENT-HISTORY.md` for the integrating commit. Device listening, Log Gönder HTTP 201, and Inspector correlation on this build are **NOT_RUN**.
