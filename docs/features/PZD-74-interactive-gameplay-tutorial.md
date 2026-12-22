# PZD-74 — Interactive Gameplay Tutorial

**Status:** Implemented on `feature/PZD-74-75-tutorial-celestial-splash`. Physical iPhone UAT, Log Gönder HTTP 201 + reportId, and Inspector correlation remain NOT_RUN.  
**Date:** 2026-12-23.  
**Target:** client `version/0.0.9`.  
**Jira:** [PZD-74](https://puzzle-duel-app.atlassian.net/browse/PZD-74).  
**Sibling:** PZD-75 splash shares the same client branch/PR.

## Approved design
- Not a swipe onboarding carousel. The player learns on the real Practice board.
- Three guided legal moves, target 30–45 seconds.
- Reuse `GameSession`, `CelestialPlayBoard`, offer tray, score HUD, Dual Line LED, `Gameplay2PracticeFeedbackController`, combo copy, audio, haptics, and Celestial Flow Z→Y row entry.
- No parallel engine or renderer. No fake combo labels, hardcoded scores, or feedback independent of the engine result.
- First match has no special combo headline. Move 2 is a real 2-wave `BRAVO!`. Move 3 is a real 5-wave finale: `BRAVO!` → `HARİKA!` → `EFSANE!` → `İNANILMAZ!` plus lightning. `DURDURULAMAZ!` (6+) stays unchanged.

## Fixtures
- Deterministic CORE-001 boards, validated with `applyMove` and, because tutorial uses Celestial Flow, with `applyCelestialPracticeMove`.
- Tutorial celestial start uses `startPinnedCelestialPractice` so a fixture board can enter the existing flow envelope without generating a Practice E challenge. Match/score/flow rules stay the same.
- Stage changes load the next fixture; they are not presented as a spontaneous mid-game board reset.
- Move 1: circle-up tap `[0,2]`, waves 1, combo 1, cumulative `[1]`, score 300. Celestial seed 0, 1 row, no seam.
- Move 2: fixture-10 cascade lifted to `core-001.v2`, tap `[0,2]`, waves 2, combo 2, cumulative `[1,2]`, score 900. Celestial seed 0, 2 rows, no seam.
- Move 3: production search board, diamond-down offer 1 tap `[1,2]`, waves 5, combo 5, cumulative `[1,2,3,4,5]`, score 4500. Celestial seed 2, 5 rows, no seam.

## First launch and replay
- Cold start: splash → tutorial (first install) → existing home / Practice.
- Existing installs with prior local evidence (`pzd-settings.json`, practice records, identity) are not forced into tutorial.
- Skip and completion persist on device. Skip is not re-forced.
- Settings gains “Nasıl Oynanır?” / “How to Play” replay. Replay does not change auth or live gameplay records.
- No login required. Offline. No ads, XP, records, badges, tournament, league, or ad-counter writes.
- Existing named-route navigation is reused (`tutorial`, then `practice`).

## Isolation
- Tutorial `GameSession` is in-memory only. `PracticeStore.append`, ad completion, badge ledger, and league projection are not called.
- 60-second league projection lifecycle is untouched.
- No backend, API, DB, or migration change.

## Observability
- Named route `tutorial` emits the existing screen breadcrumb.
- Settings Log Gönder remains visible and unchanged.

## Tests
- First/subsequent launch, splash routing, skip/complete persistence, settings replay.
- Guest/verified, offline, three legal engine fixtures including real 2× and 5× combo.
- Three-move widget playthrough on the real board: legal moves, BRAVO!/HARİKA!/EFSANE!/İNANILMAZ!, Celestial Flow row entry, ready screen, Practice CTA, no Flutter framework exception.
- Combo feedback parity, Practice CTA, isolation of XP/records/badges/league/ads.
- Rapid tap / single-flight, background/resume, Reduced Motion, TR/EN, small screen.
- Log Gönder settings entry remains present.
