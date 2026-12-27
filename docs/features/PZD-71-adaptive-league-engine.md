# PZD-71 — Adaptive League Engine / Leaderboard V2 / Career Profile V2

Jira: https://puzzle-duel-app.atlassian.net/browse/PZD-71  
Original delivery: `version/0.0.9`; current integration: `version/0.0.10`.  
**Owner 2026-12-27: permanent league, no product flag.** Legacy leaderboard is not selectable in the application.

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
`SCHEMA_NOT_READY`, `LEAGUE_SEASON_MISSING`, `PROJECTION_TAMPERED`. The historical disabled error remains diagnostic-compatible.
League GET never calls the global F2-C leaderboard path and never replays gameplay.
Zirve shows only the highest populated active tier; there is no league selector.

## Staging UAT and distribution

The signed local iOS staging build uses the standard script with no league define. The dedicated iOS distribution workflow still requires the first attempt on the exact release branch, per-package owner approval and the internal-testers group. Native verification and signed iOS/Android packages retain the approved staging environment/feature configuration; no league setting exists. The archive always pins the same validated Flutter defines. Verified release notes must include the cumulative league evidence (PZD-71 or PZD-78) and PZD-79 staging evidence before distribution; never invent readiness. Existing migration 0018, policy/season bootstrap and verified-account requirements remain intact. Physical UAT and Log Gönder/Inspector are separate gates.

## Out of scope

PZD-26 account deletion. Live migration apply, merge, deploy, Firebase
distribution.
