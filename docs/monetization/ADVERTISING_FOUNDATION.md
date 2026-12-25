# PZD-32 / PZD-33 / PZD-44 — advertising foundation (in progress)

Baseline: version/0.0.3 at ff914aa83e2902e75ec2b1f72d5ea59d5734d337. Target release: version/0.0.4.
SDK-independent configuration and persistence are now integrated with the
Google Mobile Ads Flutter plugin in the staging-only app lifecycle. Final
CI, independent review, and physical UAT remain required.

## Test traffic isolation

All non-production ad requests must use Google's demo publisher
`ca-app-pub-3940256099942544`. Confirmed 2026-11-29:
[Flutter](https://developers.google.com/admob/flutter/test-ads),
[iOS](https://developers.google.com/admob/ios/test-ads),
[Android](https://developers.google.com/admob/android/test-ads).
The test resolver requires explicit opt-in and known development/staging
conditions. Staging URL or staging environment has precedence; no remote
configuration can grant a production ID. Automated tests and unknown/production
environments return null. Production activation is intentionally not implemented
until owner approval and native environment parity validation.

| Placement | iOS demo suffix | Android demo suffix |
|---|---|---|
| Home / Leaderboard / Tournament Results adaptive | 2435281174 | 9214589741 |
| Home Native Advanced | 3986624511 | 2247696110 |
| Practice Selection fixed MREC | 2934735716 | 6300978111 |
| Interstitial | 4411468910 | 1033173712 |

Owner-provided production mapping (documentation only, not used at runtime):
publisher `ca-app-pub-2182941611607413`.

| | iOS | Android |
|---|---|---|
| App ID suffix (~) | 3570781475 | 9118621627 |
| Home banner, historical (/) | 4444879449 | 8655587193 |
| Home Native Advanced (/) | 2790609310 | 8771216817 |
| Practice MREC (/) | 9038730574 | 9552193904 |
| Leaderboard (/) | 6120602396 | 6029423853 |
| Tournament Results (/) | 2488092101 | 9469654619 |
| Interstitial (/) | 8555194046 | 2149567799 |

Tournament Results mapping confirmed from owner-provided AdMob creation screenshots (iOS App ID ~3570781475, Android App ID ~9118621627, 2026-11-29). Other Android mapping follows creation order; verify with owner before activation.
iOS `GADApplicationIdentifier` is flavor-specific:
- Staging (`app.puzzleduel.puzzleDuelMobile.staging`): Google sample App ID
  `ca-app-pub-3940256099942544~1458002511` plus the demo unit IDs above.
  Debug, profile and release staging builds never request production ads.
  Testers do not need manual AdMob test-device registration.
- Production (`app.puzzleduel.puzzleDuelMobile`): owner App ID
  `ca-app-pub-2182941611607413~3570781475`. Production unit IDs stay in
  `PzdAdConfiguration.productionIosUnits`. Runtime serving remains locked;
  Remote Config and missing config cannot fall back to those production IDs.

Android manifests stay on Google's demo App ID
`ca-app-pub-3940256099942544~3347511713`. Android is unflavored.

## Frequency

Owner-approved cadence 10, then 8, then 6. Store a single atomic installation
record using the existing LocalKvStore; use AppStateDirectory.resolve(), never
a guest-specific or account-specific root. One controller instance must own it.
Do not persist raw identifiers; pass a stable domain-separated 64-hex digest of
each actual terminal Practice/accepted Tournament board. Integration must prove
identity correctness and crash/restart replay, including the gap between game
persistence and ad counter persistence.

No-fill does not consume a stage; a successful ad on game 11 schedules game 19
then 25 (operational proposal pending review). Reserve a loaded ad's exact
completed-game boundary atomically before presenting. Only confirmed SDK show
advances the stage. Failed shows skip the rest of the current boundary.
An ambiguous process death after reservation defers a retry by 8 (first stage)
or 6 games without inventing a confirmed show. This conservative recovery is
also an operational proposal pending review. Corrupt/unrecognized persistence
disables the controller rather than resetting state or increasing frequency.
A bounded 100,000 identity ledger fails closed at capacity rather than evicting
deduplication history; future migration must preserve valid state.

## Architecture and layout

- The native entrypoint constructs one manager only for the test-only resolver.
- `PzdAdSdk` isolates Google plugin types; `PzdAdManager` owns consent,
  Remote Config, lifecycle, and a single preloaded interstitial; `PzdAdSlot`
  owns one banner per visible placement. No direct SDK calls from game screens.
- Home: one Native Advanced card inside the scroll, after the daily challenge
  and before Leaderboard / Practice. Sticky bottom banner is removed. iOS and
  Android `homeNative` factories render media, icon, headline, CTA, localized
  Reklam/Advertisement and the SDK AdChoices view. While a permitted request
  is in flight the reserved card shows a skeleton. No-fill, timeout and load
  failure keep the same card height and show the Puzzle Duel motto fallback.
  A later successful retry replaces the fallback with the NativeAd. Ads that
  are not requested still collapse to the previous 32dp gap.
- Practice: fixed 300×250 MREC in remaining safe space, no extra ad-only scroll.
- Leaderboard: fixed bottom adaptive banner outside independently scrolling ranks.
- Tournament Results: compact adaptive banner after the Return Home action,
  24dp separation, existing 20dp list side padding, published results only.
  On small screens scroll naturally; no ad or extra gap if unavailable.
  Dedicated production unit IDs are documented above; production remains locked.
- Only persisted Practice completion and authoritative accepted Tournament move
  paths record a boundary. Never record on start, abort or result-screen reopen.
  Practice session ID and Tournament series+ordinal are domain-separated hashes.
  Practice and Tournament share the installation counter. No ads during moves.
- Tournament intermediate continuation always skips presentation for now:
  the client cannot establish a sufficient margin against every authoritative
  server cutoff. It still records accepted boards in the shared ledger.
  Final result or a later Practice result can consume pending eligibility.
  This conservative policy avoids risking an active ranked attempt.
  No automatic overlay; no-fill never waits for load.
- The ledger is atomically updated. Practice recovery scans only committed local
  records since advertising activation, before the new boot, across supported
  guest slots. Recovered events never create a presentation boundary.
  Tournament process death between server commit and client observation can
  conservatively undercount, especially the legacy nonprediction path; it
  cannot double-count or introduce extra ads. This remains a review limitation.
- Consent request starts from active Home, form load is fenced before presentation,
  SDK may request ads only when UMP canRequestAds permits. Settings shows privacy
  entry point when required. No ATT prompt is added. SKAdNetwork and audience
  classification remain production gates.
- Logs reuse DiagnosticRuntime's typed adLifecycle event/operation format;
  manual report projection maps to the existing diagnosticFailure backend
  code and strips incompatible error codes. No raw SDK errors, account
  identifiers, digests, ad IDs or consent strings.

## Remote Config

Test-only defaults: master and all individual placements true (production
remains locked). Existing staging Firebase project may set these keys; cache
activation + live updates are handled without blocking application startup.

| Key | Default |
|---|---|
| pzd_ads_enabled | true (test environment only) |
| pzd_ads_home_banner_enabled | true |
| pzd_ads_home_native_enabled | true |
| pzd_ads_practice_mrec_enabled | true |
| pzd_ads_leaderboard_banner_enabled | true |
| pzd_ads_tournament_results_banner_enabled | true |
| pzd_ads_interstitial_enabled | true |
| pzd_ads_interstitial_first_game | 10 |
| pzd_ads_interstitial_second_gap | 8 |
| pzd_ads_interstitial_recurring_gap | 6 |

Only safe minimums or larger gaps are accepted. A remote master/placement
disable invalidates cached ads. Remote values cannot change ad IDs.
If Remote Config itself cannot be configured, requests remain blocked when
the configured Firebase client is expected but local configuration is unavailable.

## Staging UAT

See ADVERTISING_UAT_CHECKLIST.md. Add `--dart-define=PZD_TEST_ADS=true`
(explicit false disables all traffic). Optional
`--dart-define=PZD_AD_UAT_SEED_COMPLETED_GAMES=9` is accepted only when
a staging API URL and staging diagnostics environment are both set. It uses
an isolated advertising-only directory, seeds nine synthetic digest identities
idempotently and leaves normal Practice/Tournament stats and normal ad counter
unchanged. Remove it for genuine 10/8/6 UAT. It is not a production override.

## Remaining release gates

- Final SHA analyze/test and iOS/Android build including resolved lockfile.
- Physical device UAT and Log Gönder 201 + Report ID/Inspector correlation;
  Crashlytics verification. NOT_RUN.
- Review privacy-safe logging, timer boundaries, lifecycle and cross-store
  recovery. No engine/backend change.
- Age classification, payment profile, store association/review, app-ads.txt,
  privacy disclosures, UMP message setup, SKAdNetwork configuration, store data
  safety, production native config, Android mapping, and explicit owner approval
  block production activation.

Do not merge, deploy, or mark the tasks Done before UAT.
