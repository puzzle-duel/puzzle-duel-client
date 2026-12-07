# PZD-63 Frame Artwork — production render pack (for owner visual approval)

**Status:** Production hybrid CustomPainter wired (10943 remediation).  
**Approve against production PNGs below — not concept JPGs.**

## Authoritative production renders

| File | What |
| --- | --- |
| `production/production_frame_contact_sheet_dark.png` | All 10 tiers, profile+compact, Lv chips |
| `production/production_frame_contact_sheet_light.png` | Light theme + TR prestige labels |
| `production/production_frame_own_public_preview_dark.png` | Own (with XP) / public / preview |
| `production/production_frame_leaderboard_compact_dark.png` | Compact leaderboard rows |

Same bytes live under `apps/mobile/test/progression/goldens/production_frame_*.png`.

## Architecture

See `docs/design/PZD-63-FRAME-RENDERER-ARCHITECTURE.md` — hybrid CustomPainter chosen vs pre-rendered PNG default.

## Constraints preserved

104/28 photo wells, 120/36 outer, clear aperture punch, reduced-motion specular drop, no badge/gameplay/economy changes.

## Historical (not approval authority)

- `CONTACT_SHEET_V3_PREMIUM_UAT.jpg` — concept only
- `profile_frame_contact_sheet_v3_candidate.png` — superseded thin-stroke candidate
