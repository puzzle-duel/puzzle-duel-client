# PZD-63 — Player Level Profile Frame Prototypes

**Status:** Prototypes promoted to production `ProfileFramePainter` candidates
pending physical UAT. Staging Studio remains for comparison; shipping client uses
the tier→geometry map below when `PZD_PLAYER_PROGRESSION_ENABLED` is on.  
**Economy:** Binding `progression-001.v1` (see ADR-P63).  
**Scope:** Cosmetic rings around the ProviderPhoto / person icon. Do **not**
alter PZD-56 badge medallion geometry.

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

## Ten artwork prototypes (Studio ids `proto_01`…`proto_10`)

These are **alternate look candidates** for the ten tiers (and Infinity variants).
Owner may mix-and-match or reject all. Staging Studio renders them with a
placeholder circular photo well — no live XP mutation.

| Id | Working title | Geometry intent | Accessibility notes |
| --- | --- | --- | --- |
| `proto_01` | Hairline Ring | Single 2.5 px stroke; flat metal | Closest to PZD-61 neutral; high contrast edge |
| `proto_02` | Dual Band | Outer thick + inner thin gap | Shape, not only color |
| `proto_03` | Beveled Coin | Soft outer bevel + inner highlight arc | Reduced-motion: static bevel |
| `proto_04` | Faceted Octagon | Circular photo clipped; octagonal outer frame | Distinct silhouette vs circle |
| `proto_05` | Laurel Notch | Circle with 8 short radial ticks | Ticks readable at 28 px leaderboard |
| `proto_06` | Orbit Dots | Primary ring + 6 orbit dots | Dot count encodes prestige without text |
| `proto_07` | Crest Shield | Rounded shield silhouette framing the photo | Distinct from badge medallion crest |
| `proto_08` | Prism Split | Two-tone split ring (upper/lower metals) | Color + position cue |
| `proto_09` | Halo Arc | Partial upper arc + full base ring | Works in monochrome via arc length |
| `proto_10` | Infinity Ribbon | Möbius / figure-eight ribbon motif at cardinal points | Reserved candidate for Infinity tier |

### Shared layout constraints (all prototypes)

- Photo well diameter: **104** logical px (profile) / **28** logical px (leaderboard thumbnail).
- Outer frame must fit inside a square ≤ photo + 16 px padding profile / ≤ photo + 6 px leaderboard.
- Level chip sits **below** the frame (profile) or adjacent without changing row height (leaderboard).
- 4–6+ digit level labels: use `FittedBox` / ellipsis-free shrink; tabular figures preferred; no thousands separators.
- Static art only; no continuous glow animation. Respect reduced motion.
- Contrast: frame edge ≥ 3:1 against ArcadeBackdrop card surface in both light accents used today.
- Never imply purchase, boost, or competitive advantage.

## Tier → production geometry (client `ProfileFramePainter`)

| Tier wire | Studio prototype | Geometry |
| --- | --- | --- |
| `neutral` | `proto_01` | Hairline ring |
| `bronze` | `proto_02` | Dual band |
| `silver` | `proto_03` | Beveled coin |
| `gold` | `proto_04` | Faceted octagon |
| `platinum` | `proto_05` | Laurel notch |
| `diamond` | `proto_06` | Orbit dots |
| `legendary` | `proto_07` | Crest shield |
| `mythic` | `proto_08` | Prism split |
| `immortal` | `proto_09` | Halo arc |
| `infinity` | `proto_10` | Infinity ribbon |

Goldens: `test/progression/goldens/profile_frame_*_{profile,compact}.png`.

## Production activation gate

1. Owner physical UAT on device for all ten tiers at profile + leaderboard sizes.
2. Runtime flag `PZD_PLAYER_PROGRESSION_ENABLED` defaults **off**; neutral PZD-61
   ring when off or when server omits progression fields.
3. Server projection + award activation remain separate backend gates (ADR-P63).

## Studio entry

Staging Settings → **Level Frame Studio (STAGING)** (beside Badge Evolution Studio).
Studio never mutates real progression state.
