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

The glyph is a separate 24×24 master. Profile uses 22 px. Compact uses 14 px. It sits beside the avatar. Dark and light each have their own ink. Light ink is a darker metal of the same family, not a pale tint, so it stays readable on Studio `#F3F5F8`. No plate or chip is added behind the glyph.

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

Warm copper, short copper-tinted catchlight, brushed lines on the profile master only. Four rivets sit in the body band, clear of the photo. Compact rivets are larger (radius 0.82) so the four dark dots survive at 36 px. The chevron glyph is still the prestige mark.

### Silver

The highest white catchlight of the early tiers, plus a hairline on the outer bevel. Compact hairline stroke is 0.62. Distinguished from Neutral by that white edge: Neutral’s brightest ring pixels stay near `#A8A8C0`, Silver’s sit near white. The double open chevron is the glyph so it is not the same mark as Bronze.

### Gold

Facet wedges are tonal cuts inside the body. They do not leave the circle. Compact wedges are wider (±14°) and alternate a light champagne with a dark antique cut, so the band reads as faceted rather than one flat gold ring. The rhombus glyph is separate.

### Platinum

The groove is wider than the shared default, so the two bright rails read as a machined pair. The rail stroke is 0.85 on both sizes. Compact uses a dark stone (about 1.45 radius, pulled inward so it stays outside the photo) with a white facet, which separates Platinum from Silver’s plain bright hairline. A dashed rail was tried and looked perforated, so the rail is solid. The register glyph carries the tier.

### Diamond

Ice wedges alternate white and blue-gray on the profile master. Compact wedges are wider (±16°) and the dark cut is `#102838`, so the ice breaks stay visible at 36 px and Platinum’s bright rail does not look like Diamond. The catchlight is `#D7ECF8`, not a cyan bloom. The hex glyph is separate.

### Legendary

One burgundy enamel sector at the top of the band, edged in gold. Compact widens that sector to 224–316° so the red cap is the largest inlay at 36 px. The shield is the glyph, not the frame silhouette. The frame enamel stays `#6E1C32`. The dark-theme glyph shield uses `#A84858` so the badge itself clears 3:1 on `#070B14`.

### Mythic

Violet metal and a restrained violet catchlight. One cabochon at north. Compact radius is 1.18, still outside the photo. The name stays Mistik. The twin-crescent glyph is the prestige mark.

### Immortal

Titanium body, gold inner bevel, three gold ticks around the crown. Compact gold rail stroke is 0.85 and the ticks are 0.52, which is what separates Immortal from Infinity’s white rail. The glyph is three closed gold rings plus a core. An open-ring version was rasterized and read as a wifi mark at 14 px, so the candidate uses closed rings. Light-theme rings use antique gold `#6E5018` (6.81:1 on `#F3F5F8`).

### Infinity

Darkest body, near-white inner rail (compact stroke 0.8). The compact catchlight is widened to 200–256° so the white glint survives 36 px. There is no lemniscate on the frame. The infinity glyph is beside the photo. Light-theme glyph stroke is charcoal `#3A4450` (9.06:1 on `#F3F5F8`), not the pale dark-theme highlight.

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
- `svg/glyphs/{tier}.svg` — 24 viewBox, dark-theme ink, transparent
- `svg/glyphs-light/{tier}.svg` — same drawing, light-theme ink

## Light glyph contrast

Measured against Studio `#F3F5F8`. The binding number is the authored ink and the median of raster pixels with alpha ≥ 200. Full table is in `DIMENSIONS.md`. Lowest light ink in the set is Diamond’s ice facet `#5E8094` at 3.85:1. Every light palette entry and every 14 px / 22 px raster at DPR 1, 2 and 3 is at least 3:1.

| Glyph | Light primary | Contrast vs `#F3F5F8` | 14 px core @1× |
| --- | --- | ---: | ---: |
| Silver | `#2F3A46` | 10.60:1 | 7.75:1 |
| Platinum | `#2F3A46` | 10.60:1 | 7.93:1 |
| Diamond | `#243848` | 11.09:1 | 11.09:1 |
| Infinity | `#3A4450` | 9.06:1 | 8.64:1 |

`render_pzd65.py` regenerates the PNG previews. It is a design tool. It is not the production painter.
