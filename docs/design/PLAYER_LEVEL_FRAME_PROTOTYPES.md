# PZD-63 — Player Level Profile Frame Prototypes

> **2026-12-08 — Superseded production details:** The current owner-approved visual source is [Premium Frame & Gameplay Visual Design Rule](PREMIUM_FRAME_AND_GAMEPLAY_DESIGN_RULE.md), [Artwork V2 / Option C geometry](PZD-65-FINAL-ARTWORK-GEOMETRY.md) and the [Artwork V2 manifest](../../PZD-65_ARTWORK_MANIFEST.md). The older renderer/footprint/candidate statements below are historical only: production uses exact PNG assets, Profile Hero 253/104 and compact 36 (measured aperture, not guaranteed 28). Read the new design rule before PZD-64. Do not resurrect rejected prototypes.

**Status (2026-12-07):** Production uses the pre-premium shared geometry. The premium hybrid CustomPainter remains **candidate-only** in the staging Level Frame Studio and is not wired into production. Owner performed physical iPhone Studio UAT and **REJECTED the current premium candidate** as below the agreed material depth, prestige differentiation and visual quality. New artwork remediation is tracked in [PZD-65](https://puzzle-duel-app.atlassian.net/browse/PZD-65). The thin-ring artwork under [`player-level-frame-prototypes/pzd-65/`](player-level-frame-prototypes/pzd-65/README.md) was **not accepted**. Three separate directions (mechanical, heraldic, artifact) are an unapproved exploration in `pzd-65/explore/`. They propose a smaller photo inside the same 120 and 36 component boxes. That proportion is not production geometry.

**Prior:** CONTACT_SHEET_V2 rejected; thin-stroke V3 candidate rejected vs concept depth; current physical-device premium candidate rejected by owner.

**Owner decision:** Option A remains binding (104/120 profile, 28/36 compact). This is a geometry choice, not visual approval. New artwork is required; production remains pre-premium until explicit approval.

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

**Option A interpretation (binding):** The silhouette column above is design vocabulary, not permission to enlarge or protrude the actual frame. At the locked 104/120 and 28/36 footprints the frame ring stays near-circular. Tier recognition must come from the material/finish treatment and a separate prestige label/glyph beside the photo; never place the glyph over or inside the photo aperture. Any motif that disappears at the real 28/36 render must not be claimed as a compact-frame distinction.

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
