# PZD-64 — Celestial Ascension audio

**Status:** Owner-approved explosion assets and owner-selected Dark Titan voices are integrated on `feature/PZD-64-gameplay-2` (client PR #92). Source WAVs were copied byte-for-byte. Physical iPhone listening remains **NOT_RUN**. CI PASS is not physical UAT PASS. No merge, deploy, production activation, or ranked cutover.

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

Voice approval: **OWNER_SELECTED_FOR_IN_GAME_UAT**. Balance is not a permanent approval. Previously generated TTS voices were removed from the bundle.

## Playback

`Gameplay2PlaybackDirector` decides what may play. `AssetGameplay2Audio` owns three independent player buses:

1. **Explosion** — up to 10 players, five prewarmed. A busy player is never stopped to start the next wave. Overlapping tails are intended. While `n` explosions are active, runtime gain is `explosionVolume * duck * max(0.45, 1/sqrt(n))` so stacked tails do not clip. That headroom is mix, not a file edit.
2. **Voice** — one dedicated player. Exactly one final-tier voice per resolution, armed from `clearImpact` when `event.wave` is the last wave on `V4MoveApplied.waves`. Onset default is **120 ms** after that event and does not delay the engine or the board timeline. A newer eligible voice replaces the single pending slot; it does not stack a queue and does not interrupt the voice already playing. Scenario reload, background, mute, and dispose drop pending audio.
3. **SFX** — placement, rejection, bonus, and the existing special-stone files. They do not take the voice or explosion players. Joker, Bomb, Lightning, and Multiplier assets were not redesigned. The legacy `clear.wav` sting and `g2_combo.wav` are not played for these cascades. Intermediate combo rows stay visual.

Global mute still follows the shared sound preference via `GameSfxScope`. Studio mix controls are not added to production Settings.

Initial Studio values, not a frozen mix: explosion gain 1.0, voice gain 1.0, SFX duck −3 dB while the final voice plays, attack 60 ms, release 180 ms.

## Studio

Gameplay 2.0 Studio (staging diagnostics only) defaults to **Celestial + Dark Titan**. **Celestial only** suppresses the voice. Separate controls: explosion volume, voice volume, voice onset (0–400 ms), voice enable, ducking enable.

Changing the mode writes an existing `screenOpened` breadcrumb (`gameplay2_studio_audio_with_voice` or `gameplay2_studio_audio_sfx_only`). No new `LogCode`, no Inspector field, no HTTP change.

Cascade **Restart + Demo** reloads the verified fixture before the placement. `applySuggestedTap` refuses a board whose `stateHashV4` no longer matches that fixture. Cascade 5 remains 1 used move, 5 waves, score 5100, bonus 3.

## Non-changes

`core-001.v4`, `gen-001.v2`, production occupied 10/15/22, Studio occupied 16/15/18, special budgets 5/4/3, ranked play, records, XP, badges, auth, ads, Log Gönder, and the diagnostic contract are unchanged.

## Evidence

Focused Flutter gameplay2 audio/timeline/studio tests and `flutter analyze` on `apps/mobile` are recorded in `docs/DEVELOPMENT-HISTORY.md` for the integrating commit. Device listening, Log Gönder HTTP 201, and Inspector correlation on this build are **NOT_RUN**.
