# PZD-63 Frame Artwork V3 — Candidate pack (pending owner visual approval)

**Status:** Candidate references for owner UAT. **Not approved.**  
**Do not** treat these files as production artwork authority.  
**Rejected prior pack:** `CONTACT_SHEET_V2_UAT.png` / `profile_frame_contact_sheet_v2.png` — do not reuse as approved.

## Binding constraints (unchanged)

| Item | Value |
| --- | --- |
| Economy | `progression-001.v1` |
| Photo wells | **104** profile / **28** compact |
| Outer footprints | **120** / **36** |
| Aperture | Fully clear — no ink inside photo radius |
| Motion | Static; reduced-motion drops specular/extra ornaments only |
| Production wiring | Remains on prior geometry until **explicit owner visual approval** |

## Files in this folder

| File | Role |
| --- | --- |
| `CONTACT_SHEET_V3_PREMIUM_UAT.jpg` | Concept contact sheet (directional look) |
| `PZD63_V3_OWN_PROFILE_MOCKUP.jpg` | Own-profile placement concept (directional) |
| `PZD63_V3_LEADERBOARD_COMPACT_MOCKUP.jpg` | Compact leaderboard differentiation concept |
| Exact Flutter golden | `apps/mobile/test/progression/goldens/profile_frame_contact_sheet_v3_candidate.png` (+ reduced-motion twin) — **authoritative for 104/28 footprints** |

Concept JPGs may include decorative chrome for mood; **footprint / aperture authority is the Flutter candidate golden**, rendered from `profile_frame_geometry_v3.dart` via `ProfileFrameV3CandidatePainter` (Studio/UAT only).

## V3 silhouette language (10 tiers)

| Tier | Working title | Distinctive silhouette |
| --- | --- | --- |
| neutral | Matte Hairline | Single thin steel ring |
| bronze | Riveted Dual Band | Outer+inner metal + hex rivets |
| silver | Beveled Coin | Thick coin rim + specular arc |
| gold | Faceted Hex | Hex outer (+ rotated accent hex) + inner rail |
| platinum | Twin Rail Diamonds | Parallel rails + cardinal diamond ticks |
| diamond | Crystal Hex Gems | Hex crystal + orbit facet gems |
| legendary | Heraldic Shield | Pointed shield path + crown chevron |
| mythic | Twin Crescent | Left/right crescents + apex gems |
| immortal | Triple Halo | Nested arcs + three flares |
| infinity | Lemniscate Ribbon | Clear ring + horizontal ∞ lobes |

## Owner decision needed

Approve / reject / request revisions on the **Flutter candidate sheet** (and optional concept JPGs).  
Only after approval: wire V3 into production `ProfileFramePainter` / shared Studio path, regenerate production goldens, then continue staging activation sequence.
