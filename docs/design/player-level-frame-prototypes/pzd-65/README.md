# PZD-65 — Heraldic prestige (B) production integration

**Status:** Owner selected **B Heraldic** as the single design language. Production Flutter wiring lives in `ProfileFrame` / `paintProfileFrameGeometryHeraldic` with locked photo wells **104 / 28** (exploration 68/20 wells are **not** shipped). Studio compares legacy rings vs heraldic.

Historical note below documents the three-direction exploration package that led to the B decision.

The thin circular metal-band candidate is withdrawn. It remains on disk under `png/` and `svg/` only as a negative reference. The review package is `explore/`.

Three directions are rendered separately. They are not a blend.

| Direction | Idea |
| --- | --- |
| A Mechanical | Watch cases, fluted coin, octagon, turbine spokes |
| B Heraldic | Seal, shield, laurel, jeweled medallion |
| C Artifact | Hard housings: squircle, hex, chevrons, broken orbits |

## Look here first

| Question | File |
| --- | --- |
| Are the three directions actually different? | `explore/png/sheets/dpr1/directions-profile-dark.png` and `directions-compact-dark.png` |
| Same portrait against production and the rejected premium | `explore/png/sheets/dpr1/compare-a-profile.png` (also `-b-`, `-c-`, and `-compact`) |
| Actual size and the same pixels enlarged | `explore/png/sheets/dpr1/detail-profile.png` |
| One direction, 10 tiers, TR/EN, light/dark | `explore/png/sheets/dpr1/contact-{a,b,c}-profile-dark-en.png` and the `-tr`, `-light-` siblings |
| Compact 36 | `explore/png/sheets/dpr1/contact-a-compact-dark-en.png` (b and c the same way) |
| Reduced motion | `explore/png/sheets/dpr1/contact-a-profile-reduced-dark-en.png` |
| Own / public / preview | `explore/png/sheets/dpr1/mock-a-own-dark-en.png`, `mock-a-public-dark-tr.png`, `mock-a-preview-light-tr.png` |
| Leaderboard | `explore/png/sheets/dpr1/leaderboard-a-dark-en.png` |
| Rules | [`MATERIAL_SPEC.md`](MATERIAL_SPEC.md) |
| Measurements | [`explore/DIMENSIONS.md`](explore/DIMENSIONS.md) |

`dpr3` sheets are the same vectors at 3×. They are not a larger design.

## Geometry in this exploration

Production Option A is unchanged in the app: photo 104 / outer 120, compact photo 28 / outer 36.

This package proposes a smaller well inside the same component box, so the frame can have real mass:

| | Component | Proposed photo | Production photo, unchanged |
| --- | ---: | ---: | ---: |
| Profile | 120 | 68 (r=34) | 104 |
| Compact | 36 | 20 (r=10) | 28 |

The comparison sheets say this in the caption. Production and the rejected premium keep a 104 well. Directions A, B and C share the 68 well, the same avatar drawing, the same center and the same background. The face is smaller because the well is smaller. It is not a different person.

Nothing is painted inside the photo. Higher tiers may extend toward the edge of the 120 or 36 box. They do not cover the photograph.

## Compact

Compact art is a reduced silhouette of the same direction, not a uniform shrink of every profile detail. Rank circle, score, tie and row box in the leaderboard mock stay on the existing row: 44 px rank, 36 px frame slot, trailing score, two rows sharing rank 4 and score 7890.

## Out of scope

No `ProfileFrame` change, no Studio wiring, no XP or threshold change, no backend, no migration, no flag, no PZD-56 badge artwork, no gameplay change. Log Gönder was not exercised. Device review is NOT_RUN.

Pick a direction, or reject all three, before any implementation. Approval of a direction would still not authorize merge or deploy.
