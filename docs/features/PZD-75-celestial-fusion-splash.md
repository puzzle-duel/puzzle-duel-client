# PZD-75 — Celestial Fusion Splash Screen

**Status:** Implemented on `feature/PZD-74-75-tutorial-celestial-splash`. Physical iPhone UAT, Log Gönder HTTP 201 + reportId, and Inspector correlation remain NOT_RUN.  
**Date:** 2026-12-23.  
**Target:** client `version/0.0.9`.  
**Jira:** [PZD-75](https://puzzle-duel-app.atlassian.net/browse/PZD-75).  
**Sibling:** PZD-74 tutorial shares the same client branch/PR.

## Approved design
- Dark Celestial atmosphere (`GameTokens.bgDeep` `#070B14`) matching native launch.
- Original Puzzle Duel logo: `assets/branding/share_logo_transparent.png`.
- Existing premium pieces via `ProtoPremiumPiece`: green circle, purple diamond, gold triangle/polygon. Geometry and brand identity stay unchanged.
- Three pieces enter from different directions, fuse at center, form a restrained energy ring, then the logo appears with a short light sweep.
- Target visual duration ~1100 ms: 0–250 appear, 250–650 fuse, 650–850 ring+logo, 850–1100 light sweep.
- Duration is not an artificial minimum wait. When startup is ready, the animation may finish or shorten at a safe transition point. No `Future.delayed` startup stall.

## Architecture
- Cold launch currently paints `StagingStartupLoadingScreen` (spinner + “Connecting to tournament…”) after a white native splash. That path is replaced by the Celestial Fusion splash as the first Flutter frame.
- Native iOS `LaunchScreen.storyboard` and Android `launch_background` move from white to `#070B14` with no logo, so Flutter does not flash, double-logo, or jump.
- Splash is shown only from `main()` before `runTournamentUatApp`. Background/foreground, auth callback, and in-app navigation do not remount it.
- Firebase init, guest/session recovery, environment isolation, and startup error screens stay on the existing `main()` path.
- Reduced Motion uses a static brand frame (logo + three pieces, no travel/sweep).
- No new network request, ad, or dependency.
- Staging/production bundle, signing, Firebase, AdMob, and OAuth flags stay unchanged.

## Observability
- Splash is pre-navigator; no new HTTP. Existing `applicationStarted` bootstrap log remains.
- Log Gönder / Inspector contracts are untouched.

## Tests
- Cold launch shows splash, not the legacy spinner copy.
- Reduced Motion is static.
- Startup error screen still renders explicit codes.
- Native/Flutter color continuity is covered by widget + launch resource checks.
