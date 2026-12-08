# PZD-65 Final Artwork — Alpha geometry (owner review)

**Status:** Owner **approved Option C** for Production Profile Hero (2026-12-08).  
**Artwork:** **V2** edge-repaired PNGs (SHA-256 in `PZD-65_ARTWORK_MANIFEST.md` / `LevelFrameAssetCatalog`).  
**EDGE_QA:** `alpha_gt_8_mask_identical = true` vs V1 — aperture/outer geometry unchanged; fringe RGB/alpha only.  
**Production Profile:** outer/paint **253**, inscribed photo **104**, `BoxFit.contain`.  
**Compact / leaderboard:** outer **36** unchanged (not Hero geometry).  
**Atmosphere:** `assets/branding/celestial_clouds.webp` — independent profile background layer only.  
**Assets:** `apps/mobile/assets/level_frames/*.png` — not cropped, resized, recolored, or redrawn.  
**Raw JSON:** [`PZD-65-ALPHA-GEOMETRY-MEASUREMENTS.json`](./PZD-65-ALPHA-GEOMETRY-MEASUREMENTS.json)

## Method

Alpha threshold **> 8**. For each PNG:

| Field | Definition |
| --- | --- |
| Outer ink | Bounding box of non-transparent pixels |
| Aperture bbox | Central transparent well (axis-aligned) |
| min Ø | Inscribed transparent diameter through well center (safe circular photo) |
| avg Ø | Mean transparent chord through center |
| **S@104** | Outer square so min Ø maps to **104** under `BoxFit.contain`: `104 / minØ × max(W,H)` |

Do **not** use the obsolete 157–192 estimate.

## Per-tier table — outer square required for 104 px inscribed photo

| Tier | Intrinsic px | Outer ink | Aperture bbox | min Ø | avg Ø | **Outer square for 104 photo (S@104)** | Photo @ layout 120 | Photo @ paint 148 | Photo @ layout 36 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| neutral | 333×375 | 317×358 | 222×195 | 183 | 219.0 | **213.11** | 58.56 | 72.22 | 17.57 |
| bronze | 354×367 | 338×351 | 212×198 | 176 | 219.0 | **216.86** | 57.55 | 70.98 | 17.26 |
| silver | 348×355 | 332×339 | 222×199 | 163 | 218.3 | **226.50** | 55.10 | 67.96 | 16.53 |
| gold | 349×405 | 333×389 | 224×196 | 190 | 219.6 | **221.68** | 56.30 | 69.43 | 16.89 |
| platinum | 341×392 | 325×376 | 221×186 | 177 | 219.3 | **230.33** | 54.18 | 66.83 | 16.26 |
| diamond | 362×403 | 346×387 | 222×187 | 171 | 218.7 | **245.10** | 50.92 | 62.80 | 15.28 |
| legendary | 353×396 | 337×380 | 216×184 | 183 | 216.7 | **225.05** | 55.45 | 68.39 | 16.64 |
| mythic | 356×396 | 340×380 | 223×185 | 178 | 218.4 | **231.37** | 53.94 | 66.52 | 16.18 |
| immortal | 359×406 | 343×390 | 223×187 | 178 | 218.1 | **237.21** | 52.61 | 64.89 | 15.78 |
| infinity | 355×381 | 339×365 | 210×191 | 157 | 214.0 | **252.38** | 49.45 | 60.99 | 14.83 |

**Shared production square if every tier must keep 104 inscribed + full PNG:**  
`ceil(max S@104) = ceil(252.38) = **253**`  
Catalog constant (measurement only): `LevelFrameAssetCatalog.profileArtworkSquareFor104 = 253`.

## Compact / leaderboard

| Target | Required outer (min–max over tiers) | Compatible with 36? |
| --- | ---: | --- |
| 28 px inscribed photo + full PNG | **57.38 – 67.95** | **NO** |

Owner approval required before changing row height, avatar size, or score position.

## Production vs rejected options

| Mode | Layout outer | Paint | Photo | Status |
| --- | ---: | ---: | ---: | --- |
| A — Option A | 120 | 148 (`Clip.none`) | aperture @ 148 (~61–72) | Rejected for Profile Hero |
| B — Strict 120 | 120 | 120 | aperture @ 120 (~49–59) | Rejected for Profile Hero |
| **C — Alpha 104** | **253** | **253** | **104** | **Production Profile Hero** |

Sizing comparison evidence (pre-approval):  
`docs/design/player-level-frame-prototypes/pzd-65/sizing-compare-evidence/`

## Badge mapping (unchanged)

bronze…mythic → same six PNG keys. Locked = no PNG. Centers/thresholds PZD-56.
