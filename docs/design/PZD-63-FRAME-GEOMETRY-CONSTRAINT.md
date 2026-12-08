# PZD-63 — Frame geometry constraint & owner design decision (binding)

> **2026-12-08 — Superseded production details:** The current owner-approved visual source is [Premium Frame & Gameplay Visual Design Rule](PREMIUM_FRAME_AND_GAMEPLAY_DESIGN_RULE.md), [Artwork V2 / Option C geometry](PZD-65-FINAL-ARTWORK-GEOMETRY.md) and the [Artwork V2 manifest](../../PZD-65_ARTWORK_MANIFEST.md). The older renderer/footprint/candidate statements below are historical only: production uses exact PNG assets, Profile Hero 253/104 and compact 36 (measured aperture, not guaranteed 28). Read the new design rule before PZD-64. Do not resurrect rejected prototypes.

**Date:** 2026-12-07  
**Trigger:** Independent review 10945 — distinctive silhouettes collapse inside 104/28 wells; production was changed before owner visual approval.

## Immutable footprints (current)

| Layout | Photo well | Outer frame | Ring budget |
| --- | ---: | ---: | ---: |
| Profile / public / preview | **104** | **120** | 16 logical px |
| Leaderboard compact | **28** | **36** | 8 logical px |

These sizes were restored after an earlier shrink rejection. Changing them is an **owner product decision**, not an agent default.

## Physical consequence at 104/28

Within an 8–16 px annulus:

- Heraldic shield outlines, infinity lemniscate lobes, and multi-arc ornaments **compress into near-circular rings**.
- Compact (28/36) distinctions become mostly **color + micro-ticks**, not silhouette.
- Concept contact sheets drawn larger than the production annulus **overstate** what production can show.

This is a geometric limit of the approved footprint, not only a painter fidelity issue.

## Owner decision options (pick one — required before Done)

| Option | Meaning |
| --- | --- |
| **A. Keep 104/28** | Accept near-circular frames; differentiate via metal/color + **separate prestige label/glyph** beside the photo (not inside the aperture). Premium candidate may ship only after explicit visual approval of actual 104/28 renders. |
| **B. Revise footprint** | Owner-approved larger outer (and/or photo) sizes so Legendary/Infinity silhouettes remain readable at compact. Requires layout UAT on profile + leaderboard row height. |
| **C. Transparent premium assets** | Owner-supplied locked PNGs at exact 120/36 with clear aperture, hybrid-loaded under the same footprints. Only if assets truly solve fidelity; still need scroll/memory evidence. |

## Current wiring (PZD-65 B-Heraldic production)

- **Production** `ProfileFrame` / `paintProfileFrameGeometryHeraldic` → heraldic prestige silhouettes for live profile/public/preview/leaderboard. Photo wells stay **104 / 28**; layout footprints **120 / 36**; ornaments may extend into a larger paint canvas without shrinking the avatar.
- **Studio compare** `useLegacyGeometry: true` → pre-premium thin-ring `paintProfileFrameGeometry` side-by-side with heraldic (all 10 tiers, profile+compact, light/dark, reduced motion).
- Owner selected **Option A** footprints (keep 104/28) plus **B Heraldic** as the single design language. Exploration wells of 68/20 must not be shipped.

## Fonts / real screens

Golden UAT sheets must load real Roboto + MaterialIcons (no tofu squares) and, for leaderboard acceptance, capture the **actual** leaderboard widget or device screenshot — not only constructed rows. Device captures remain **NOT_RUN** until owner UAT.
