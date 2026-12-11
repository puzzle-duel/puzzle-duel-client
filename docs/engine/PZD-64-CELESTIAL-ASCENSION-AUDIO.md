# PZD-64 — Celestial Ascension audio

**Status:** Owner-approved explosion assets stay byte-for-byte on `feature/PZD-64-gameplay-2` (client PR #92). Spoken combo lines are **disabled for the current UAT**. Dark Titan files and the one-voice player remain for a later opt-in. Celestial Placement, Reject, and Finale are copied byte-for-byte for Gameplay 2.0 Studio. Accepted placement uses `celestial_ascension/place.wav` (320 ms). `clearImpact` remains the shared onset for the explosion WAV, the main haptic, the crystal burst, the light impulse, and the combo headline. Combo Escalation does not add or rewrite any WAV. Physical listening and haptic feel remain **NOT_RUN**. No merge, deploy, production activation, or ranked cutover.

Machine-readable checksums: [`PZD-64-AUDIO-ASSET-MANIFEST.json`](PZD-64-AUDIO-ASSET-MANIFEST.json).

## Asset contract

Thirteen bundled PCM files. The five explosions and four Dark Titan voices are unchanged. Placement, Reject, Finale, and Selection were copied byte-for-byte. Playback may change runtime gain. The files are not resampled, trimmed, normalized, compressed, pitch-shifted, equalized, or given extra reverb.

Selection is `assets/sfx/celestial_ascension/selection.wav` (source `PZD_Celestial_Selection_Crystal_Awakening.wav`, SHA-256 `c8c9b8d6424c578980f5be267de9e11bc35e319f95123ed1e0d3e7ba2b3d6a0a`, 23084 bytes, 5760 frames, 120 ms, PCM16, 48 kHz stereo). Practice and Dynamic Fun Tournament play it once when a user tray selection index changes. Repeat taps, deselect, rebuilds, timers, offer refresh, recovery, and frame updates do not play it. Runtime gain is `gameplay2SelectionGain` 0.65 on the selection slot. That slot serializes native stop/play/dispose, keeps at most the newest pending choice, and does not stop an explosion, placement, reject, or Finale player. The WAV is cached with the other Celestial assets; the dedicated player is lazy. Gain is sampled when a selection starts. Mute, background, invalidate, and dispose clear pending choices and serialize selection cleanup. No new haptic and no new `LogCode`.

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

`PZD_Celestial_Placement.wav` is now `apps/mobile/assets/sfx/celestial_ascension/place.wav`. SHA-256 `44e8129c3e59929e32a41a2e2b4648bf21b08ee0b1708a5e87e91896f1fee7c7`, 61484 bytes, 15360 frames, 320 ms, PCM16, 48 kHz stereo. Preview and cascade-demo WAVs were not used. Gameplay 2.0 plays it once per `placementAccepted` on its own slot. The tail continues when the first explosion starts. A terminal move with no cascade waits this 320 ms, then the 80 ms gap, then one Finale. The five explosion checksums are unchanged. Production `GameSfx` still uses `sfx/place.wav`.

| Role | Source | Destination | SHA-256 | Duration |
| --- | --- | --- | --- | --- |
| Reject | `PZD_Celestial_Reject_Candidate.wav` | `celestial_ascension/reject.wav` | `8ac548e782b6e8b8fb3400bb02c1b8c3b57a97d69723a100043201e004681d24` | 560 ms |
| Finale | `PZD_Celestial_Game_End_Candidate.wav` | `celestial_ascension/game_end.wav` | `630b210e6f70bf785458d14595725346d22edcf19c7b52c20b79a9801ba21eb9` | 1950 ms |

Production Practice and Tournament keep `GameSfx` `sfx/place.wav`, `sfx/reject.wav`, and `sfx/round_end.wav`. Those call sites were not retargeted.

## Playback

`Gameplay2PlaybackDirector` decides what may play. `AssetGameplay2Audio` keeps independent slots. A busy player is never stopped to start another sound. Priority does not truncate an approved tail.

1. Authoritative explosion impacts.
2. Terminal Finale, only after the relevant tails and the gap.
3. Accepted placement.
4. Reject and auxiliary feedback.
5. Tray selection, on its own slot, under the others.

Haptics stay on their own director and are dispatched at `clearImpact` before audio waits. See [`PZD-64-PROGRESSIVE-HAPTICS.md`](PZD-64-PROGRESSIVE-HAPTICS.md).

## Terminal audio state machine

Finale is a game-completion sound. It is not a move-completion sound. The session arms it only after the authoritative board is committed and `V4GameStatus.ended` has a `terminalReason` (`move_limit_reached` or `no_legal_moves`). A non-terminal resolution disarms a pending Finale. The same presentation identity cannot arm a second Finale, including a result-banner rebuild.

The Studio session owns the coordinator. The result banner is inside that screen, so opening it does not dispose the players and does not start another Finale. Leaving Studio, starting or restarting a scenario, mute, background, logout/account disposal, and `dispose` cancel active and pending playback. Resume does not replay a dropped Finale. A previous game's Finale cannot play in the next game.

Waits use the director clock, known WAV durations, and completion callbacks. They are not a bare `Future.delayed`.

| Case | Sequence |
| --- | --- |
| A. Terminal move, no cascade | Placement, commit the board, wait for the placement duration, 80 ms gap, one Finale |
| B. Terminal move with cascades | Placement, every explosion, every progressive haptic at the impact, survivor movement and the final board, wait for the latest relevant tail, 100 ms gap, one Finale |
| C. Terminal without a new placement | After the settled board is shown and active gameplay audio has ended, one Finale |
| D. Result banner | The banner shares `presentationIdentity`. It does not play Finale again and does not block on audio |

Known durations: explosions 1430 ms, celestial placement 320 ms, celestial reject 560 ms, Finale 1950 ms. A completion callback may shorten the remaining wait. If it never arrives, the known duration still releases the Finale. If relevant audio is still inside its known duration at 2000 ms after the board is committed, Finale is suppressed. That timeout does not stop the explosion. The 80/100 ms gaps are Studio sliders (0–200 ms).

Reject plays only for `V4MoveRejected`. Locked input, unsafe moves, and network failures do not play it. A repeat is dropped while the 560 ms clip is active or until 300 ms after the last onset. Repeats are not queued.

`AssetGameplay2Audio` owns these slots:

1. **Explosion** — up to 10 players, five prewarmed. A busy player is never stopped to start the next wave. Overlapping tails are intended. While `n` explosions are active, runtime gain is `explosionVolume * duck * max(0.45, 1/sqrt(n))` so stacked tails do not clip. That headroom is mix, not a file edit.
2. **Voice** — one dedicated player, kept for a later UAT. With the default mix it never receives a clip. When Studio opts back into Celestial + Dark Titan, exactly one final-tier voice is armed from the last `clearImpact`. Onset default is **120 ms** and does not delay the engine. A newer eligible voice replaces the single pending slot. Scenario reload, background, mute, voice-off, and dispose drop that slot. Ducking stays at unity while voice is not allowed, even if a caller asks for ducking.
3. **Placement, reject, and Finale** — one lazy player each. They do not take an explosion or voice player. A busy slot returns no player rather than stopping the current clip.
4. **SFX** — bonus and the existing special-stone files. Joker, Bomb, Lightning, and Multiplier assets were not redesigned. The legacy `clear.wav` sting and `g2_combo.wav` are not played for these cascades. Intermediate combo rows stay visual.

Global mute still follows the shared sound preference via `GameSfxScope`. Studio mix controls are not added to production Settings.

Initial Studio values, not a frozen mix: explosion gain 1.0, voice gain 1.0. Duck −3 dB / 60 ms / 180 ms applies only while a final voice is actually allowed to play.

Haptics are a separate bus. See [`PZD-64-PROGRESSIVE-HAPTICS.md`](PZD-64-PROGRESSIVE-HAPTICS.md). Muting sound does not mute haptics.

## Studio

Gameplay 2.0 Studio (staging diagnostics only) defaults to **Celestial only**. **Celestial + Dark Titan** is the explicit voice opt-in. The voice and ducking switches stay off and disabled in the default mode. Separate controls remain: explosion volume, voice volume, voice onset (0–400 ms), Finale gaps, and a staging mute that follows global sound when `GameSfxScope` is present.

Engine probes, not fabricated terminals: **Game end, no cascade** (one legal placement, `move_limit_reached`), **Game end, this cascade** (verified board with bonus already at cap and one move left; the engine sets the terminal reason), and **Rapid rejected taps** (occupied-cell rejects). Preview buttons are labeled "not engine verification" and do not consume the terminal Finale. The result line `gameplay2-terminal-presentation` appears when the engine state has ended. Cascade 5 Restart + Demo stays non-terminal: 1 used move, 5 waves, score 5100, bonus 3.

Changing the mode writes an existing `screenOpened` breadcrumb (`gameplay2_studio_audio_with_voice` or `gameplay2_studio_audio_sfx_only`). No new `LogCode`, no Inspector field, no HTTP change.

Cascade **Restart + Demo** reloads the verified fixture before the placement. `applySuggestedTap` refuses a board whose `stateHashV4` no longer matches that fixture. Cascade 5 remains 1 used move, 5 waves, score 5100, bonus 3.

## Non-changes

`core-001.v4`, `gen-001.v2`, production occupied 10/15/22, Studio occupied 16/15/18, special budgets 5/4/3, ranked play, records, XP, badges, auth, ads, Log Gönder, and the diagnostic contract are unchanged.

## Evidence

Focused Flutter gameplay2 audio/timeline/studio tests and `flutter analyze` on `apps/mobile` are recorded in `docs/DEVELOPMENT-HISTORY.md` for the integrating commit. Device listening, Log Gönder HTTP 201, and Inspector correlation on this build are **NOT_RUN**.
