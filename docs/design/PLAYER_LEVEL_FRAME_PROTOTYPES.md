# PZD-63 — Player Level Profile Frame Prototypes

**Status (2026-12-07, PZD-65):** The owner physically rejected the Studio premium candidate. That painter stays historical only. The replacement design candidate is **artwork only** under [`player-level-frame-prototypes/pzd-65/`](player-level-frame-prototypes/pzd-65/README.md). It is not wired into `ProfileFrame`, the production painter, or the Studio. Owner visual approval is still required before any implementation phase.

**Status (2026-12-07):** Production uses the pre-premium shared geometry. The premium hybrid CustomPainter is **candidate-only** in the staging Level Frame Studio; it is not wired into production pending explicit owner visual approval.  
**Prior:** CONTACT_SHEET_V2 rejected; thin-stroke V3 candidate rejected vs concept depth.  
**Owner decision:** Option A selected for UAT (keep 104/28 photo wells, 120/36 outer); this is a geometry choice, not visual approval. Physical Studio retest and final visual approval remain pending.  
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

## Production baseline goldens (not premium-candidate approval)

These PNGs show the currently wired pre-premium production renderer. They are useful as the neutral/production baseline; they do not show the Studio-only premium candidate and do not constitute final visual approval. The candidate must be reviewed in the current Studio on a physical device at the locked Option A footprints.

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
