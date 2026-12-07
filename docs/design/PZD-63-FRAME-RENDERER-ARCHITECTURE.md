# PZD-63 — Profile frame renderer architecture (binding analysis)

**Date:** 2026-12-07  
**Trigger:** Jira comment 10943 — concept JPG ≠ thin-stroke Flutter golden.  
**Decision:** **Hybrid premium CustomPainter** (production-bound), same family as PZD-56 `BadgeMedallionPainter`. Pre-rendered PNG rings remain a documented fallback, not the default.

## Options compared

| Option | Visual fidelity | Memory (50-row leaderboard) | Repaint / scroll | App size | Notes |
| --- | --- | --- | --- | --- | --- |
| A. Thin stroke CustomPainter (prior V3 candidate) | Low — rejected | Minimal | Cheap; already `RepaintBoundary` | ~0 | Material depth missing |
| B. Pre-rendered transparent PNG × tier × size × DPR | High if authored | Decode cache ~10×2×(2–3) bitmaps; risk of duplicate DPR variants | Cheap blit; scroll-friendly with `RepaintBoundary` | Est. **0.8–2.5 MiB** compressed for 10×2×@3x RGBA rings (estimate, not measured) | Authoring/pipeline cost; footprint lock still requires alpha aperture tests |
| C. **Hybrid premium CustomPainter** (chosen) | High — metallic gradients, bevels, crystals, silhouettes | No bitmap decode; GPU path similar to badges | Static paint; ancestor isolation via existing `RepaintBoundary`; compact `simplify` | **~0** assets | Scales to any DPR; reduced-motion drops specular only; Studio shares geometry |

## Production contract

1. Single painter path: `paintProfileFrameGeometry` ← `ProfileFramePainter` / Studio / UAT sheets.
2. Footprints immutable: photo **104 / 28**, outer **120 / 36**; all ink outside photo radius.
3. No ticker / blur / `saveLayer` continuous glow; static metallic shaders only.
4. Reduced motion: drop specular arcs and nonessential ornament fill intensity.
5. PNG hybrid remains available if owner later supplies locked bitmaps; wiring would load `ImageProvider` under the same outer size with `BlendMode.dstIn` aperture mask — **not implemented unless assets are owner-approved**.

## Cost labels

- App-size PNG figures above are **estimates**.
- Device profile-mode scroll CPU/GPU remains **NOT_RUN** until physical UAT captures evidence.
