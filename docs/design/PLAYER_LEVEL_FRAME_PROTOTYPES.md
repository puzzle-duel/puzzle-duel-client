# PZD-63 — Player Level Profile Frame Prototypes

**Status:** V2 artwork **REJECTED**. V3 **candidate** pack prepared for owner visual approval.  
**Production wiring:** Still on prior geometry until owner explicitly approves V3 (or a revised pack).  
**Economy:** Binding `progression-001.v1` (see ADR-P63) — unchanged.  
**Scope:** Cosmetic rings around the ProviderPhoto / person icon. Do **not**
alter PZD-56 badge medallion geometry. Photo wells remain **104 / 28**.

## Binding tier list (thresholds approved; look pending V3 approval)

| Min level | Wire id | EN | TR |
| ---: | --- | --- | --- |
| 1 | `neutral` | Neutral | Nötr |
| 5 | `bronze` | Bronze | Bronz |
| 10 | `silver` | Silver | Gümüş |
| 20 | `gold` | Gold | Altın |
| 35 | `platinum` | Platinum | Platin |
| 50 | `diamond` | Diamond | Elmas |
| 100 | `legendary` | Legendary | Efsanevi |
| 250 | `mythic` | Mythic | Mistik |
| 500 | `immortal` | Immortal | Ölümsüz |
| 1000 | `infinity` | Infinity | Sonsuzluk |

After Level 1000 the Infinity frame remains while Level continues.

## V3 candidate pack (current UAT target)

Authoritative notes + concept JPGs: [`player-level-frame-prototypes/v3/README.md`](player-level-frame-prototypes/v3/README.md).

Exact-size Flutter candidate golden (profile 104/120 + compact 28/36 per tier):
`apps/mobile/test/progression/goldens/profile_frame_contact_sheet_v3_candidate.png`

Candidate painter only: `profile_frame_geometry_v3.dart` + `ProfileFrameV3CandidatePainter`.  
**Not** used by production `ProfileFrame` until owner visual approval.

| Tier | V3 title | Geometry intent |
| --- | --- | --- |
| `neutral` | Matte Hairline | Single thin steel ring |
| `bronze` | Riveted Dual Band | Dual metal + hex rivets |
| `silver` | Beveled Coin | Thick coin + specular arc |
| `gold` | Faceted Hex | Hex outer + inner rail |
| `platinum` | Twin Rail Diamonds | Parallel rails + diamond ticks |
| `diamond` | Crystal Hex Gems | Hex crystal + facet gems |
| `legendary` | Heraldic Shield | Pointed shield + crown |
| `mythic` | Twin Crescent | Left/right crescents + gems |
| `immortal` | Triple Halo | Nested arcs + flares |
| `infinity` | Lemniscate Ribbon | Ring + horizontal ∞ lobes |

### Shared layout constraints (all candidates)

- Production photo well: **104** logical px (profile) / **28** (leaderboard compact).
- Outer frame: **120** profile / **36** compact.
- Photo aperture stays fully open; frame ink outside photo radius (pixel/alpha tests).
- Strokes scale with outer radius; compact uses simplified ornament density.
- Static art only; no continuous glow, ticker, blur, or `saveLayer`.
- Never imply purchase, boost, or competitive advantage.

## Rejected history (do not resurrect as approved)

- V1 SVG sketches under `docs/design/player-level-frame-prototypes/proto_*.svg`
- V2 contact sheet `CONTACT_SHEET_V2_UAT.png` / golden `profile_frame_contact_sheet_v2.png`

## Production activation gate

1. Owner visual approval of V3 candidate sheet (or successor) at profile + compact sizes.
2. Wire approved geometry into shared production renderer + Studio; regenerate production goldens.
3. Runtime flag `PZD_PLAYER_PROGRESSION_ENABLED` defaults **off** until separate activation gate.
4. Server initial projection (revision=0) + award activation remain separate gates.
