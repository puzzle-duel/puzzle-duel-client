# PZD-65 — Premium prestige frame, design candidate

**Status:** Design only. Not approved. Not wired into production.

The owner rejected the Level Frame Studio premium candidate on a physical iPhone. This directory is the replacement artwork for an explicit APPROVE / REJECT / REVISE decision. It does not change `ProfileFrame`, XP, progression contracts, feature flags, migration 0014, or PZD-56 badges.

## Look here first

| Question | File |
| --- | --- |
| Are the new rings actually better at the same size? | `png/sheets/dpr1/compare-profile-dark.png` and `compare-compact-dark.png`. All three rows share one avatar, one crop, one `#070B14` background and one scale. The frame is the only variable. |
| Profile 104/120, all 10 tiers | `png/sheets/dpr1/contact-profile-dark-en.png` (also `-tr`, `-light-`) |
| Compact 28/36, all 10 tiers | `png/sheets/dpr1/contact-compact-dark-en.png` |
| iPhone-scale pixels of those sheets | same names under `png/sheets/dpr3/` |
| Glyphs | `png/sheets/dpr1/glyphs-dark.png`, `glyphs-light.png`, `svg/glyphs/` (dark) and `svg/glyphs-light/` |
| Own / public / preview | `png/sheets/dpr1/profile-own-dark-en.png`, `profile-public-dark-en.png`, `profile-preview-dark-en.png` |
| Leaderboard row | `png/sheets/dpr1/leaderboard-dark-en.png` |
| Reduced motion | `png/sheets/dpr1/contact-profile-reduced-dark-en.png` |
| Material rules | [`MATERIAL_SPEC.md`](MATERIAL_SPEC.md) |
| Measured pixels | [`DIMENSIONS.md`](DIMENSIONS.md) |

The `dpr1` sheets are the evidence. Each profile frame in them is 120×120 logical pixels and each compact frame is 36×36. The `dpr3` files are the same vectors rasterized at 3× (360 and 108 device pixels). They are not a larger design.

## Geometry

Option A, unchanged:

| Use | Photo aperture | Outer box | Radial metal |
| --- | ---: | ---: | ---: |
| Profile / public / preview | 104 | 120 | 8 logical px, with 0.75 px antialias margin |
| Leaderboard compact | 28 | 36 | 4 logical px |

The frame is near-circular on purpose. Prestige that cannot fit in the ring is a separate glyph beside the photo. Nothing is painted inside the photo radius. The aperture check on the 1×/2×/3× frame PNGs reported a clear hole (see `DIMENSIONS.md`).

## Glyph placement

- Profile mockups: 22 px glyph, 6 px to the right of the 120 box, vertically centered. It does not cover the photo.
- Leaderboard: 14 px glyph in the existing 12 px gap between the 36 px avatar and the name, overlapping 2 px of the outer ring only. Rank circle stays 44 px. Row padding stays 10 px. Score stays trailing. A tie is two rows with the same rank and the same score. Row height is not increased.

## What was rejected, and what this changes

The production frame is a thin stroke. The rejected premium candidate is a single colored band with a highlight. The comparison sheets punch the photo disk out of those two crops and place the same illustrated avatar under all three frames, so a different face cannot be mistaken for a better ring.

PZD-65 keeps the circle and puts the difference in the metal: outer rim, outer bevel, body, dark groove, inverted inner bevel, inner lip, one material-specific inlay, and a separate glyph. Light comes from the upper left on every tier. Reduced motion removes the catchlight and the faint opposite bounce. Bevels and inlays stay.

## Out of scope

No production painter, no Studio wiring, no XP or threshold change, no backend, no migration, no flag, no badge artwork, no profile privacy change, no gameplay change. Log Gönder was not exercised; this commit does not touch diagnostic code. Device UAT is NOT_RUN.

Owner approval of this artwork is required before any implementation phase. Approval would still not authorize merge or deploy.
