# PZD-73 — Leaderboard UI Parity & Public Player Profile Preview

Jira: https://puzzle-duel-app.atlassian.net/browse/PZD-73  
Target: `version/0.0.9`

League Leaderboard and Summit share one layout skeleton and `LeaguePlayerRow`.
Tapping another verified player opens a read-only Celestial bottom sheet that
reuses `ProfileHero`, the existing level/league frame mapping, and the persisted
badge showcase. Competitive rank/score come from additive public-profile
`competition` fields. Public XP totals stay omitted. No ranking, XP, or prestige
threshold changes.

Each player appears once. The current player stays in their real rank row and
shows nickname plus the `Sen` label. The pinned self card is shown only when
that player is outside the currently displayed page. League and Summit keep the
same row slots. No extra API request is issued for this presentation.
