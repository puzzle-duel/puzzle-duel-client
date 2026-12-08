# PZD-63 — Profile frame renderer architecture (binding analysis)

> **2026-12-08 — Superseded production details:** The current owner-approved visual source is [Premium Frame & Gameplay Visual Design Rule](PREMIUM_FRAME_AND_GAMEPLAY_DESIGN_RULE.md), [Artwork V2 / Option C geometry](PZD-65-FINAL-ARTWORK-GEOMETRY.md) and the [Artwork V2 manifest](../../PZD-65_ARTWORK_MANIFEST.md). The older renderer/footprint/candidate statements below are historical only: production uses exact PNG assets, Profile Hero 253/104 and compact 36 (measured aperture, not guaranteed 28). Read the new design rule before PZD-64. Do not resurrect rejected prototypes.

**Date:** 2026-12-07  
**Trigger:** Jira comments 10943 / 10945 — concept JPG ≠ thin-stroke Flutter golden; uncontrolled production premium swap rejected.  
**Decision status (10945):** Hybrid premium CustomPainter remains the **preferred candidate architecture**, but it is **not production-wired** until explicit owner visual approval. Production uses the pre-premium shared geometry (no `saveLayer`). See `PZD-63-FRAME-GEOMETRY-CONSTRAINT.md`.

## Options compared

| Option | Visual fidelity | Memory (50-row leaderboard) | Repaint / scroll | App size | Notes |
| --- | --- | --- | --- | --- | --- |
| A. Thin stroke CustomPainter (**production now**) | Lower silhouette fidelity inside 104/28 | Minimal | Cheap; `RepaintBoundary` | ~0 | Distinctive heraldic shapes compress in the ring budget |
| B. Pre-rendered transparent PNG × tier × size × DPR | High if authored | Decode cache ~10×2×(2–3) bitmaps | Cheap blit with `RepaintBoundary` | Est. **0.8–2.5 MiB** | Only with owner-locked assets |
| C. Hybrid premium CustomPainter (**candidate only**) | High — metallic gradients, bevels, crystals | No bitmap decode | Static paint + one bounded `saveLayer` for aperture punch | **~0** assets | Studio/UAT via `paintProfileFrameGeometryPremiumCandidate` |

## Production contract (current)

1. Production path: `paintProfileFrameGeometry` ← `ProfileFramePainter` / Studio default / production UAT sheets.
2. Premium candidate path: `paintProfileFrameGeometryPremiumCandidate` / `ProfileFrameV3CandidatePainter` — **not** used by production `ProfileFrame`.
3. Footprints immutable until Option B/C owner decision: photo **104 / 28**, outer **120 / 36**; all ink outside photo radius.
4. Production: no ticker / blur / `saveLayer`. Candidate: one bounded `saveLayer` for clear aperture punch — device cost **NOT_RUN**.
5. Reduced motion: drop specular / nonessential ornament intensity on candidate.
6. PNG hybrid remains available if owner later supplies locked bitmaps under the same footprints.

## Cost labels

- App-size PNG figures above are **estimates**.
- Device profile-mode scroll CPU/GPU / `saveLayer` cost remains **NOT_RUN** until physical UAT captures evidence.
