# PZD-71 — Adaptive League Engine / Leaderboard V2 / Career Profile V2

Jira: https://puzzle-duel-app.atlassian.net/browse/PZD-71  
Target: `version/0.0.9`  
Flag: `PZD_ADAPTIVE_LEAGUE_ENABLED` default **OFF** on client and backend.

## Contract

Jira PZD-71 is the product contract. Level/XP stay independent of league.
Weekly UTC tournament calendar, Monday 00:00 cutoff, Monday 01:00 grace, and
trusted F2-C FINAL are unchanged. League movement happens only after FINAL.

## Lottery / remainder design

- Display rank remains shared-score competition rank.
- Equal-score quota cuts use a season CSPRNG seed commitment at season open and
  reveal at FINAL. Duration, early play, and playerId are not competitive
  tie-breakers.
- Group quotas use Hamilton allocation by eligible group population, then
  deterministic remainder redistribution.

## Hiçlik capacity

- Quota `floor(N/10000)` is pinned for the next season from finalized N.
- Promotion only from the top Infinity tier.
- If incumbents exceed a later smaller quota, the current week stays frozen,
  inbound promotion stops, and the engine approaches the quota by normal
  relegation. No mass demotion and no silent seat deletion.

## Delayed FINAL

If week W is not FINAL when week W+1 starts, W+1 keeps W memberships. Settlement
does not reassign a week that already has members or scores.

## Observability

Leaderboard V2 has two tabs only: Lig Sıralaması and Zirve.
The new client flow does not request daily, category, or `league/today` boards.
Legacy daily/category/On-Time APIs remain for old clients.

New routes: `GET /v1/tournament/league/standings`, `GET /v1/tournament/league/summit`.
`GET /v1/tournament/league/today` stays available for legacy compatibility and is unused by Leaderboard V2.
Log routes: `league_standings`, `league_today`, `league_summit`. Fail-closed codes include
`LEAGUE_DISABLED`, `LEAGUE_SEASON_MISSING`, `PROJECTION_TAMPERED`.
League GET never calls the global F2-C leaderboard path and never replays gameplay.
Zirve shows only the highest populated active tier; there is no league selector.

## iOS staging UAT opt-in

`apps/mobile/scripts/ios_staging_release_build.sh` keeps
`PZD_ADAPTIVE_LEAGUE_ENABLED` default OFF. Staging-only opt-in:

```sh
PZD_ADAPTIVE_LEAGUE_ENABLED=true bash scripts/ios_staging_release_build.sh --install
```

CI signing permits the opt-in only with the dedicated `ios-firebase-staging.yml` owner-approved first-attempt dispatch on `version/0.0.9` for `internal-testers` and `adaptive_league_enabled=true`. Production and ordinary CI remain OFF. The signed archive pins the validated staging Dart defines. A distribution requires the verified 0.0.9 manifest to include PZD-71 with backend staging readiness evidence; a flag-OFF package cannot list PZD-71. Do not submit until live preflight/bootstrap/reconcile and backend flag ON are verified.
Do not enable the client flag before the matching backend source is deployed and
the owner opens the runtime flag.

## Out of scope

PZD-26 account deletion. Live migration apply, flag ON, merge, deploy, Firebase
distribution.
