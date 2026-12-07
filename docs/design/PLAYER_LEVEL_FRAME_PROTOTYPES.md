# PZD-63 — Player Level Profile Frame Prototypes

**Status:** Artwork **STOPPED**. `CONTACT_SHEET_V2_UAT.png` was independently reviewed and **visually rejected**.  
**Prior owner-approved frame artwork:** **NOT FOUND**. Do not implement further look changes until owner provides approved premium design references.  
**Economy:** Binding `progression-001.v1` (see ADR-P63) — unchanged.  
**Scope:** Cosmetic rings around the ProviderPhoto / person icon. Do **not**
alter PZD-56 badge medallion geometry. Photo wells remain **104 / 28**.

## Binding tier list (thresholds approved; look not approved)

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

## Ten artwork prototypes v2 (Studio ids `proto_01`…`proto_10`)

Owner rejected v1 production painters. v2 geometries are **distinct prestige silhouettes** with a clear photo aperture; Legendary / Mythic / Immortal / Infinity are intentionally denser. Still **not approved**.

| Id | Working title | Geometry intent | Prestige note |
| --- | --- | --- | --- |
| `proto_01` | Hairline Ring | Single scaled ring in band | Starter / Neutral |
| `proto_02` | Dual Band | Outer + inner metal bands | Bronze |
| `proto_03` | Beveled Coin | Thick outer + inner highlight arc | Silver |
| `proto_04` | Faceted Octagon | Octagon outside photo + inner ring | Gold |
| `proto_05` | Laurel Notch | Ring + radial ticks (4 compact / 8 profile) | Platinum |
| `proto_06` | Orbit Dots | Ring + orbit dots outside photo | Diamond |
| `proto_07` | Crest Shield | Shield silhouette + crown chevron | **Legendary (L100)** |
| `proto_08` | Twin Crescent | Offset crescents + gem points | **Mythic (L250)** |
| `proto_09` | Triple Halo | Base ring + dual outer arcs + star ticks | **Immortal (L500)** |
| `proto_10` | Infinity Ribbon | Clear ring + lemniscate lobes in band | **Infinity (L1000)** |

Legacy SVGs under `docs/design/player-level-frame-prototypes/` remain v1 sketches for history only.

### Shared layout constraints (all prototypes)

- Production photo well: **104** logical px (profile) / **28** (leaderboard compact) — approved PZD-61 sizes; do not shrink without owner approval.
- Outer frame: **120** profile / **36** compact (ring band outside the photo).
- Photo aperture stays fully open; frame ink is clamped outside the photo radius (pixel/alpha tests).
- Strokes scale with outer radius; compact uses simplified ornament density.
- Studio previews use the same `ProfileFrame` production sizes (no separate 168/40 painter).
- Contact sheet golden: `apps/mobile/test/progression/goldens/profile_frame_contact_sheet_v2.png` (UAT artifact; **not** approved artwork).
- Level chip sits below the frame (profile) or adjacent without changing row height (leaderboard).
- Static art only; no continuous glow, ticker, blur, or `saveLayer`.
- Never imply purchase, boost, or competitive advantage.

## Tier → production geometry

| Tier wire | Studio prototype | Geometry |
| --- | --- | --- |
| `neutral` | `proto_01` | Hairline ring |
| `bronze` | `proto_02` | Dual band |
| `silver` | `proto_03` | Beveled coin |
| `gold` | `proto_04` | Faceted octagon |
| `platinum` | `proto_05` | Laurel notch |
| `diamond` | `proto_06` | Orbit dots |
| `legendary` | `proto_07` | Crest shield |
| `mythic` | `proto_08` | Twin crescent |
| `immortal` | `proto_09` | Triple halo |
| `infinity` | `proto_10` | Infinity ribbon |

Shared renderer: `profile_frame_geometry.dart` ← `ProfileFramePainter` / Studio.

## Production activation gate

1. Owner physical visual UAT for all ten tiers at profile + leaderboard sizes.
2. Runtime flag `PZD_PLAYER_PROGRESSION_ENABLED` defaults **off**.
3. Server initial projection (revision=0) + award activation remain separate gates.
