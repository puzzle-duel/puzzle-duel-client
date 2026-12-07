# PZD-63 — Player Level Profile Frame Prototypes

**Status:** Production **premium hybrid CustomPainter** wired (Jira 10943 remediation).  
**Prior:** CONTACT_SHEET_V2 rejected; thin-stroke V3 candidate rejected vs concept depth.  
**Owner visual approval:** still required on **production render goldens** (not concept JPGs).  
**Economy:** Binding `progression-001.v1` — unchanged. Photo wells **104 / 28**, outer **120 / 36**.

## Architecture

See [`PZD-63-FRAME-RENDERER-ARCHITECTURE.md`](PZD-63-FRAME-RENDERER-ARCHITECTURE.md): hybrid CustomPainter chosen over pre-rendered PNG default (memory/size/DPR). PNG hybrid remains a documented fallback only.

## Binding tiers

| Min level | Wire id | EN | TR | Silhouette |
| ---: | --- | --- | --- | --- |
| 1 | `neutral` | Neutral | Nötr | Matte metal annulus + bevel |
| 5 | `bronze` | Bronze | Bronz | Dual band + rivets |
| 10 | `silver` | Silver | Gümüş | Thick beveled coin |
| 20 | `gold` | Gold | Altın | Faceted octagon + inner rail |
| 35 | `platinum` | Platinum | Platin | Twin rails + diamond gems |
| 50 | `diamond` | Diamond | Elmas | Crystal hex + orbit gems |
| 100 | `legendary` | Legendary | Efsanevi | Heraldic shield + crown |
| 250 | `mythic` | Mythic | Mistik | Twin crescents + apex gems |
| 500 | `immortal` | Immortal | Ölümsüz | Triple halo + star flares |
| 1000 | `infinity` | Infinity | Sonsuzluk | Metal ring + lemniscate ribbon |

## Production UAT goldens (authoritative for approval)

| File | Content |
| --- | --- |
| `apps/mobile/test/progression/goldens/production_frame_contact_sheet_dark.png` | All 10 tiers profile+compact, realistic avatars, Lv labels |
| `apps/mobile/test/progression/goldens/production_frame_contact_sheet_light.png` | Light theme + TR prestige labels |
| `apps/mobile/test/progression/goldens/production_frame_own_public_preview_dark.png` | Own (XP) / public / preview heroes |
| `apps/mobile/test/progression/goldens/production_frame_leaderboard_compact_dark.png` | Compact leaderboard rows |

Concept JPGs under `player-level-frame-prototypes/v3/` are directional only.

## Constraints

- Aperture clear; ink outside photo radius (RGBA bounds tests).
- Static only; reduced-motion drops specular.
- No PZD-56 badge artwork changes.
- Flag `PZD_PLAYER_PROGRESSION_ENABLED` default off until activation gate.
