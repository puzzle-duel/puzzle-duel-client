# PZD-74 — Interactive Gameplay Tutorial

> **PZD-79 — current approved target / historical baseline below.** [Canonical shared rules](https://github.com/puzzle-duel/puzzle-duel-client/blob/feature/pzd-79-shared-pattern-resolver/docs/features/PZD-79-shared-geometric-resolver.md). Owner decision (2026-12-26): new Tournament, Practice and Wombo sessions must use the same geometric pattern catalog: straight horizontal/vertical runs of at least 3; scalable filled squares, L, T, S/Z, U and plus, including rotation and reflection. No arbitrary 4+ component, isolated diagonal triple or corner triple. Match by Shape; clear unique cells, then existing directional shift and rescan. Wombo alone gets group-size and extra-move bonuses (8×8); existing Celestial spawn rows remain. Ranked retains its current score/turn economy and cannot activate until paired 10,000+ seeds per difficulty, replay parity and owner fairness approval. This is the approved target, not proof of live activation; existing versioned contracts and historical evidence must remain immutable. New tutorial acceptance: demonstrate each of horizontal, vertical, square, L, T, S, Z, plus and U independently using real engine outputs; include larger/asymmetric rotations and mirror examples, and negative diagonal, corner-triple and irregular-component examples. At ranked start explain that the same patterns apply; no stale H/V-only text. Preserve one live session, accessible Reduced Motion and the approved presentation. New tutorial implementation and UAT remain pending.


**Status:** Seamless continuous-session rewrite on `feature/PZD-74-seamless-tutorial`. Physical iPhone UAT, Log Gönder HTTP 201 + reportId, and Inspector correlation remain NOT_RUN.  
**Date:** 2026-12-23.  
**Target:** client `version/0.0.9`.  
**Jira:** [PZD-74](https://puzzle-duel-app.atlassian.net/browse/PZD-74).  
**Sibling:** PZD-75 splash is owner-approved and is not modified by this rewrite.

## Approved design
- Not a swipe onboarding carousel. The player learns on the real Practice board.
- Three guided legal moves on **one** `GameSession`, **one** `CelestialPlayBoard`, and **one** deterministic start board.
- Reuse `GameSession`, `CelestialPlayBoard`, offer tray, score HUD, Dual Line LED, `Gameplay2PracticeFeedbackController`, combo copy, audio, haptics, and Celestial Flow Z→Y row entry.
- No parallel engine or renderer. No fake combo labels, hardcoded scores, fixture swap, or manual board mutation.
- First match has no special combo headline. Move 2 is a real 2-wave `BRAVO!`. Move 3 is a real 5-wave finale: `BRAVO!` → `HARİKA!` → `EFSANE!` → `İNANILMAZ!` plus lightning. `DURDURULAMAZ!` (6+) stays unchanged.
- Highlight only the piece to select and the legal target cell. Prompt copy stays short. Prompt changes use a short fade. The next prompt waits for move animation, score flight, combo headline hold, and Celestial row entry.
- After each completed move, one Turkish sentence explains the real engine result. Combo sentences appear only when the engine produced the matching cascade. The explanation does not cover the board or block explosion animation.
- The explanation stays on screen until the player taps **DEVAM**. There is no timer and no tap-anywhere continue. **DEVAM** appears only after explosion, movement, score, and combo presentation have settled. One tap advances exactly one step. The last move uses the `Hazırsın!` / `Pratiğe başla` completion overlay instead of **DEVAM**.
- **DEVAM** appears as a translucent overlay on the existing three offer slots. The overlay is stacked inside the 152 tray and does not add layout height. The prompt slot stays 96 logical pixels tall for both the short cue and the longer explanation, so the board, spawn queue, frame, and tray keep the same size and position when **DEVAM** appears or disappears. The control is a compact turquoise button with dark text, 144×50 logical pixels, or 132×50 on screens narrower than 360.
- Tutorial uses the same Practice board renderer, full league frame, spawn queue, offer tray height, score HUD, and Ghost Stone preview. Dual Line LED remains the guided target cue.
- Completion stays on the same board: `Hazırsın!` / `Pratiğe başla` overlay. No separate empty completion screen.

## Continuous fixture
- Deterministic CORE-001 board, validated with `applyCelestialPracticeMove` as one chain. Each move continues from the previous engine result. Board, score, offers, and Celestial Flow queue are not reset.
- Tutorial celestial start uses `startPinnedCelestialPractice` once. Later guides use `GameSession.setTutorialGuide` and do not call `startPinnedTutorialRound` again.
- Celestial seed 7. Start offers: circle/down, circle/up, diamond/up.
- Move 1: offer 0, tap `[4,2]`, waves 1, combo 1, cumulative `[1]`, score 300.
- Move 2: offer 1, tap `[3,1]`, waves 2, combo 2, cumulative `[1,2]`, score 1200. `BRAVO!`.
- Move 3: offer 1 purple diamond, tap `[0,2]`, waves 5, combo 5, cumulative `[1,2,3,4,5]`, score 5700. Sequential `BRAVO!` → `HARİKA!` → `EFSANE!` → `İNANILMAZ!`. Seam waves may occur; combo labels stay engine-true.

## First launch and replay
- Cold start: splash → tutorial (first install) → Practice or Skip → home.
- `TutorialLaunchPolicy.prepareAndShouldPresent` runs **before** `PracticeIdentityStore.load()` and other bootstrap writes. Fresh `practice-identity.json` is not treated as prior-install evidence.
- Install-local `pzd-tutorial.json` records `started` / `skipped` / `completed`. Incomplete tutorial restarts from the beginning on next launch.
- Existing installs with prior local evidence (`pzd-settings.json`, practice records, identity) are not forced into tutorial.
- Skip and completion persist on device. Skip is not re-forced.
- Settings keeps “Nasıl Oynanır?” / “How to Play” replay. Replay does not change auth or live gameplay records.
- No login required. No home flash. No extra network dependency. Offline. No ads, XP, records, badges, tournament, league, or ad-counter writes.

## Isolation
- Tutorial `GameSession` is in-memory only. `PracticeStore.append`, ad completion, badge ledger, and league projection are not called.
- 60-second league projection lifecycle is untouched.
- No backend, API, DB, or migration change.
- PZD-75 splash files are unchanged.

## Observability
- Named route `tutorial` emits the existing screen breadcrumb for settings replay. First-launch tutorial is the app home after splash/bootstrap and does not add a new `LogCode`.
- Settings Log Gönder remains visible and unchanged. No new report field or allowlist change.

## Tests
- Real bootstrap fresh-install presentation without `debugAutoPresentOverride`.
- Eligibility before identity write; existing-install evidence does not force tutorial.
- Skip/complete persistence, incomplete restart, settings replay, small screen.
- Continuous engine chain and pinned session continuity: cumulative score, real combo labels, no generation reset.
- Three-move widget playthrough on the real board: same board element, cumulative score 300 → 1200 → 5700, BRAVO!/HARİKA!/EFSANE!/İNANILMAZ!, Celestial Flow row entry, same-board ready overlay, Practice CTA, no Flutter framework exception.
- Splash, gameplay layout, auth, ads, league request, diagnostics policy, and Log Gönder helper regressions.

## PZD-79 shared tutorial checkpoint — 2026-12-26
The new guided fixture (seed 7, shared Practice resolver and FIFO) differs from the historical fixture at one initial stone [1,4] (circle/up), and third offer index 2 instead of 1. Guided taps unchanged. TS mirror preflight reproduced historical 300/1200/5700 and new 300/1200/6100, with real 1/2/5 waves and sequential combos; old fixture remains pinned in a regression test. Actual Dart chain and full widget test queued; no physical UAT yet. All original controls, explanations, animation and isolation remain. Ready overlay includes the shared pattern reference.
