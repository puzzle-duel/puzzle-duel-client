# PZD-65 material specification

Binding ids and thresholds are unchanged. Mythic stays Mythic / Mistik. Key light is upper-left (about 225° with y increasing downward) on every tier.

Shared construction, outside the photo, from the outside inward:

1. Dark outer rim.
2. Outer bevel. Bright on the upper left, dark on the lower right.
3. Body metal.
4. Dark groove. This is the layer that stops the ring reading as one flat band.
5. Inner bevel. The light is inverted, because the inner face points the other way.
6. Dark inner lip against the photo.

Reduced motion deletes the upper-left catchlight and the faint lower-right bounce. It does not remove the groove, the bevels, or the inlay. Ornament opacity drops to 0.72.

The glyph is a separate 24×24 master. Profile uses 22 px. Compact uses 14 px. It sits beside the avatar.

| Tier | Levels | Primary | Secondary | Inlay inside the ring | Glyph |
| --- | --- | --- | --- | --- | --- |
| `neutral` | 1–4 | Satin gunmetal | Graphite lip | None | Vertical plate |
| `bronze` | 5–9 | Forged copper | Cuprite recess | Four rivets; brushed body on the profile master | Forged chevron with a base bar |
| `silver` | 10–19 | Polished silver | Cool graphite recess | Crisp outer hairline | Open double chevron |
| `gold` | 20–34 | Champagne gold | Antique recess | Eight facet wedges inside the body band | Faceted rhombus |
| `platinum` | 35–49 | Cool platinum | Wider dark channel | Solid bright rail and one north gem | Machined register |
| `diamond` | 50–99 | Ice crystal | Steel-blue recess | Six ice wedges; blue catchlight | Hex crystal |
| `legendary` | 100–249 | Antique gold | Burgundy enamel | Enamel sector at the north of the band | Heraldic shield |
| `mythic` | 250–499 | Amethyst metal | Violet cabochon | One cabochon inside the band | Twin crescents |
| `immortal` | 500–999 | Titanium | Gold inner rail | Gold rail and three gold ticks at the crown | Three closed gold rings |
| `infinity` | 1000+ | Dark platinum | Near-white inner rail | Narrow white catchlight, no ribbon | Lemniscate |

## Per tier

### Neutral

Satin. Specular opacity 0.16. No rivets, no brush. The plate glyph is intentionally blank. At 36 px the tier is the cool gray metal plus that plate.

### Bronze

Warm copper, short copper-tinted catchlight, brushed lines on the profile master only. Four rivets sit in the body band, clear of the photo. At 1× compact they shrink to specks. At 3× they remain four dots. The chevron glyph is the reliable mark.

### Silver

The highest white catchlight of the early tiers, plus a hairline on the outer bevel. Distinguished from Neutral by polish, not by a different shape. The double open chevron is the glyph so it is not the same mark as Bronze.

### Gold

Facet wedges are tonal cuts inside the body. They do not leave the circle. At 1× compact they merge into a warm broken band. At 2×/3× the cuts remain. The rhombus glyph is separate.

### Platinum

The groove is wider than the shared default, so the two bright rails read as a machined pair. One pale gem sits at north, inside the band. A dashed rail was tried and looked perforated, so the rail is solid. At 1× compact the gem is a speck. The register glyph carries the tier.

### Diamond

Ice wedges alternate white and blue-gray. The catchlight is `#D7ECF8`, not a cyan bloom. At 1× compact the wedges become a pale broken highlight. The hex glyph and the blue tint separate it from Silver.

### Legendary

One burgundy enamel sector at the top of the band, edged in gold. The shield is the glyph, not the frame silhouette. At 36 px the enamel remains a dark red cap.

### Mythic

Violet metal and a restrained violet catchlight. One cabochon at north. The name stays Mistik. The twin-crescent glyph is the prestige mark. At 1× compact the cabochon is a single violet dot.

### Immortal

Titanium body, gold inner bevel, three small gold ticks around the crown. The glyph is three closed gold rings plus a core. An open-ring version was rasterized and read as a wifi mark at 14 px, so the candidate uses closed rings. At 1× compact the two outer rings nearly touch; they separate at 2× and 3×.

### Infinity

Darkest body, narrowest and brightest catchlight, near-white inner rail. There is no lemniscate on the frame. The infinity glyph is beside the photo. At 36 px the ring is a dark mirror with a hard white glint.

## Compact limits that are accepted under Option A

A 4 px radial band cannot hold a shield, a lemniscate, or a readable triple inscription. Those marks are glyphs. The ring's job at 36 px is metal color, the dark groove, and one inlay (enamel cap, gold edge, or glint). Anything thinner than that is documented above rather than drawn larger and then shrunk in the presentation.

## Localization and type

Labels use Roboto Regular / Medium / Bold, converted to paths so the PNG does not depend on the system font. Turkish copy matches `TournamentCopy`: Nötr, Bronz, Gümüş, Altın, Platin, Elmas, Efsanevi, Mistik, Ölümsüz, Sonsuzluk. Preview uses Material Icons `visibility_outlined` (U+F4A1). Verified uses `verified_user_rounded` (U+F026F). Light sheets use the Studio light scaffold `#F3F5F8` and ink `#152038`. Dark sheets use `GameTokens` (`#070B14`, `#F2F6FF`, `#FFD166`).

The own-profile mock shows level 42, cost 182, 82 XP into the level, 100 XP remaining. That is `progression-001.v1` for level 42 (`C(L) = min(100 + 2*(L-1), 200)`). It is an illustration, not a new curve.

## Masters

Editable SVG:

- `svg/frames/profile/{tier}.svg` — 120 viewBox, transparent aperture
- `svg/frames/compact/{tier}.svg` — 36 viewBox
- `svg/frames/profile-reduced/` and `svg/frames/compact-reduced/`
- `svg/glyphs/{tier}.svg` — 24 viewBox, transparent

`render_pzd65.py` regenerates the PNG previews. It is a design tool. It is not the production painter.
