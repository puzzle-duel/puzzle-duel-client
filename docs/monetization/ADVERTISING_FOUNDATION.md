# PZD-32 / PZD-33 / PZD-44 — advertising foundation (in progress)

Baseline: version/0.0.3 at ff914aa83e2902e75ec2b1f72d5ea59d5734d337. Target release: version/0.0.4.
This commit contains SDK-independent configuration and persistence only. It
does **not** integrate AdMob, activate requests or add screen placements.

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
| Home / Leaderboard adaptive | 2435281174 | 9214589741 |
| Practice Selection fixed MREC | 2934735716 | 6300978111 |
| Interstitial | 4411468910 | 1033173712 |

Owner-provided production mapping (documentation only, not used at runtime):
publisher `ca-app-pub-2182941611607413`.

| | iOS | Android |
|---|---|---|
| App ID suffix (~) | 3570781475 | 9118621627 |
| Home (/) | 4444879449 | 8655587193 |
| Practice MREC (/) | 9038730574 | 9552193904 |
| Leaderboard (/) | 6120602396 | 6029423853 |
| Interstitial (/) | 8555194046 | 2149567799 |

Android mapping follows creation order, verify with owner before activation.
No actual traffic, SDK initialization or native ID insertion in this commit.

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

## Remaining implementation / release gates

- SDK dependency and resolved lockfiles, native App ID isolation, UMP/privacy
  options, ATT assessment, SKAdNetwork, Remote Config and kill switches.
- App startup/lifecycle, centralized manager/adapter, banner ownership, all
  three layout placements, completion identity adapters and safe result
  navigation gate. No changes to game engine/animation or backend contract.
- Integrate privacy-safe diagnostics using existing typed logger; do not
  change report allowlists without explicit contract work.
- Real device staging UAT, Log Gönder 201 + Report ID/Inspector correlation,
  Crashlytics, regression suite and final SHA CI. All currently NOT_RUN.
- Audience age classification, payment profile, store association/review,
  app-ads.txt, privacy disclosures, configured UMP messages, store data
  safety, production configuration and explicit owner approval block
  production activation.

Do not merge, deploy, or mark these Jira tasks Done based on this foundation.
