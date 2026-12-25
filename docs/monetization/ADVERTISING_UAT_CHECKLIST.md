# PZD Monetization — staging device UAT
Status: NOT_RUN. Run on iOS and Android. Only Google demo ads; do not click live ads.
Build the final reviewed PR SHA with the existing staging runbook (Firebase,
staging URL, Google OAuth, diagnostics). Optional PZD_AD_UAT_SEED_COMPLETED_GAMES=9
uses an isolated staging ledger to exercise first interstitial after one
actual completed board. No account/record/badge changes. Use normal build
without seed for actual 10/8/6 and restart/account continuity.

- [ ] Startup and login work even if SDK/Firebase Remote Config is unavailable.
- [ ] Home Native Advanced test card: inside scroll, after daily challenge,
  before Leaderboard / Practice; localized Reklam/Advertisement, media, icon,
  headline, CTA and AdChoices visible; no sticky bottom banner; loading shows
  a skeleton and no-fill shows the Puzzle Duel motto fallback in the same
  reserved card.
- [ ] Practice MREC 300×250 centered below unchanged difficulty buttons; hide
  on small height/width, large text, consent failure or no-fill.
- [ ] Leaderboard test banner stays fixed; scroll to last row, change weekly/
  daily, date, difficulty and paginate without reloading the active banner.
- [ ] Published Tournament Results: compact adaptive banner below Return Home,
  24dp separation, no change to verified score, buttons, badges or interstitial
  cadence; no banner on pending/error results, no gap on no-fill, dedicated RC switch.
- [ ] No banners on game board, authentication, profile, badges, settings or
  tournament selection; no startup interstitial.
- [ ] Normal count first nine exempt, #10 eligible, subsequent #18 #24 #30.
- [ ] Complete a Practice game and see results first; tap New/Home/Difficulty,
  observe one test interstitial if loaded, dismiss and navigate once.
  Staging celestial practice completions must advance the same 10/8/6 ledger.
- [ ] Fast interstitial UAT: `PZD_AD_UAT_SEED_COMPLETED_GAMES=9 bash scripts/ios_staging_release_build.sh --install`,
  then finish one practice game and continue from results. Isolated seed ledger
  only; remove the seed for genuine 10/8/6.
- [ ] Tournament accepted terminal board counts once, pending/retry does not
  count; intermediate timed unsafe boundary skips, final result tap can show.
- [ ] No-fill, offline, rapid taps, background, kill/relaunch, sign-out/login,
  resumed game, duplicate/stale callback, consent withdrawal, kill switches.
- [ ] No real ad traffic; all creatives marked Test Ad. iOS staging must show
  sample App ID `ca-app-pub-3940256099942544~1458002511` and demo unit IDs.
  Production App ID `ca-app-pub-2182941611607413~3570781475` must not appear
  in a staging build. Android stays on the demo App ID. UMP may block if
  consent is unavailable.
- [ ] Log Gönder succeeds HTTP 201; Inspector correlation, Crashlytics ad
  breadcrumbs; existing records, badges, ranked state and animations unchanged.

Production remains disabled. Do not merge/deploy until owner UAT approval.
