# PZD-65 Final Artwork Source Package — Artwork V2

Owner-approved Artwork V2 (edge-repaired RGBA PNGs) plus independent celestial cloud atmosphere.

## Installation location

Assets live at:

- `apps/mobile/assets/level_frames/` — ten tier frames
- `apps/mobile/assets/branding/celestial_clouds.webp` — shared non-gameplay ArcadeBackdrop atmosphere

## Tier mapping

| Asset key | Display name | File |
|---|---|---|
| neutral | Nötr | `neutral.png` |
| bronze | Bronz | `bronze.png` |
| silver | Gümüş | `silver.png` |
| gold | Altın | `gold.png` |
| platinum | Platin | `platinum.png` |
| diamond | Elmas | `diamond.png` |
| legendary | Efsanevi | `legendary.png` |
| mythic | Mistik | `mythic.png` |
| immortal | Ölümsüz | `immortal.png` |
| infinity | Sonsuzluk | `infinity.png` |

## Rendering contract

- Use these exact individual PNG files. Do not slice, crop, stretch, recolor, redraw, or replace them.
- Preserve each file's aspect ratio; use `BoxFit.contain`.
- Files are RGBA PNGs with transparency. The central aperture is transparent.
- Cloud atmosphere is an independent background layer (`celestial_clouds.webp`); never bake clouds into frame PNGs.
- Profile Hero (Option C): outer/paint **253**, inscribed photo **104**.
- Compact / leaderboard: layout **36** (unchanged).
- Badge prestige frames reuse the same six PNG keys (bronze…mythic) over preserved centers.

## Artwork V2 edge QA

Source: `~/Desktop/pzd65-v2/EDGE_QA.json`. Alpha mask (`alpha > 8`) is **identical** to V1 pixel-for-pixel; only near-neutral fringe RGB/alpha on the silhouette boundary was repaired. Geometry measurements in `docs/design/PZD-65-ALPHA-GEOMETRY-MEASUREMENTS.json` remain valid. Worst-case S@104 = **252.38** → shared square **253**.

## Asset metadata and SHA-256 (Artwork V2)

- `neutral.png` — 333×375 — SHA-256: `ccfe9ec1c4ee684403b2c6e59e287b6a7c6a27c949e2c8c4172a407490df5b3f`
- `bronze.png` — 354×367 — SHA-256: `6f188917468f403064fbed1b5349e26a00602ac6c468cb4142d8b93a166bfd28`
- `silver.png` — 348×355 — SHA-256: `cfcee3f89a6d35ae7ae5fd2c120a747d6a20c55836797b3cede8dd03ca4782d8`
- `gold.png` — 349×405 — SHA-256: `7476a37fb133e48fb96a23a0f3cc84a80ce8448cc7f99847b0cfea4bf6df302c`
- `platinum.png` — 341×392 — SHA-256: `042fce4637c45ce486b716924dc715961f4f5dcf2b1247763b06a327d30753b2`
- `diamond.png` — 362×403 — SHA-256: `de0969e87b62ad8d2002898babd4203b88b3eaad425cc0fadac4be7708eccf8b`
- `legendary.png` — 353×396 — SHA-256: `9c13bedbd640d917ea8e7e1a1a28eae869b19e3fbafd80b4182522e02d520054`
- `mythic.png` — 356×396 — SHA-256: `22ed17b14242555dc538a0cf95dd715a7b76cb681946715eb827d89750f4e01d`
- `immortal.png` — 359×406 — SHA-256: `09b334ec483f7850ae95d521dddd2f7696ac752c7c9571e50b899e58752dc9fa`
- `infinity.png` — 355×381 — SHA-256: `bcba50eacfc86ee2e758f9d36909a44ca352a7fdc3ca151f341aa81225219d3e`
- `celestial_clouds.webp` — SHA-256: `0ed7950c547734a24f446f80940dae7d8afae946cb98efa1db9240919b44c494`

## Scope and safeguards

- Artwork / presentation only. No XP economy, prestige threshold, migration 0014, flag activation, or backend schema change from this package.
- Log Gönder / Crash / Inspector untouched.
