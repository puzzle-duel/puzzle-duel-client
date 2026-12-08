# PZD-65 material specification — three uncombined directions

The thin circular band is withdrawn. Adjusting its stroke, gradient or highlight is not this revision.

Production thresholds are display-only here. They are not edited.

| Tier | Levels | TR |
| --- | --- | --- |
| Neutral | 1–4 | Nötr |
| Bronze | 5–9 | Bronz |
| Silver | 10–19 | Gümüş |
| Gold | 20–34 | Altın |
| Platinum | 35–49 | Platin |
| Diamond | 50–99 | Elmas |
| Legendary | 100–249 | Efsanevi |
| Mythic | 250–499 | Mistik |
| Immortal | 500–999 | Ölümsüz |
| Infinity | 1000+ | Sonsuzluk |

Mythic stays Mistik. That name is not the PZD-56 badge prestige name. Badge artwork is not modified.

Shared construction rules:

- Photo hole is unpainted. Profile r=34 inside a 120 box. Compact r=10 inside a 36 box.
- Key light is upper left. Reduced motion drops the specular wedge and the cast shadow. Structure stays.
- Light theme uses a darker body of the same metal plus a dark keyline, so the shape survives `#F3F5F8`. Dark theme keeps the bright metal.
- Infinity is the darkest housing and the only tier whose signature is an architectural infinity clasp, not a side glyph.

## Direction A — mechanical

| Tier | Structure |
| --- | --- |
| Neutral | Thick satin case. No ornament. |
| Bronze | Same case, four hex bolts on the wall. |
| Silver | Fluted coin edge. The silhouette is scalloped. |
| Gold | Octagonal case and a crown on the top flat. |
| Platinum | Round case, north and south lugs, one baguette. |
| Diamond | Eight-point brilliant. The outer shape is a star. |
| Legendary | Round case plus a red enamel crest above the photo. |
| Mythic | Case with two crescent shoulders and a cabochon. |
| Immortal | Thick case and eight heavy gold spokes. A turbine, not three hairline rings. |
| Infinity | Soft squircle housing and infinity clasps above and below the photo. |

## Direction B — heraldic

| Tier | Structure |
| --- | --- |
| Neutral | Seal with a beaded rim. |
| Bronze | Seal, square rivets, ribbon under the photo. |
| Silver | Laurel leaves on the sides of a seal. |
| Gold | Heater shield. The photo sits in the shield. |
| Platinum | Octagonal seal with a stone at the top. |
| Diamond | Hexagonal crystal seal with a pale inner cut. |
| Legendary | Shield, crown, burgundy chief above the photo. |
| Mythic | Seal plus one moon in the side margin. |
| Immortal | Seal with set gold stones around it. |
| Infinity | Dark seal and infinity clasps above and below. |

A full diamond (rhombus) cannot keep a thick wall around this photo inside a 120 box. Direction B uses a hexagonal crystal instead of a thin rhombus.

## Direction C — artifact

| Tier | Structure |
| --- | --- |
| Neutral | Graphite rounded-square chassis. |
| Bronze | Chassis with copper corner brackets. |
| Silver | Hexagonal housing. |
| Gold | House plate: a pointed roof over a squared body. |
| Platinum | Hex housing and a sensor bar above the photo. |
| Diamond | Hex crystal with facet seams that stop outside the photo. |
| Legendary | Chassis and a burgundy banner above the photo. |
| Mythic | Core plus angular chevron plates in the side margins. |
| Immortal | Three broken orbital bands with gold edges. Not a closed neon ring. |
| Infinity | Hard rectangle with small corners and infinity clasps. |

## Compact

The 36 px slot is not a scaled screenshot of the 120 px art. Counts drop (fewer flutes, leaves, stones and spokes). The outer family stays recognizable: coin versus shield versus housing. A 20 px photo is the proposal so the compact frame has a wall. The leaderboard row box is not taller because of that.

## Light contrast

Measured on the profile light-theme PNG, 90th percentile of opaque pixels composited on `#F3F5F8`. Silver, platinum, diamond and infinity, all three directions, are between 13.8:1 and 16.3:1. Full lines are in `explore/DIMENSIONS.md`. Pale highlights still exist inside the metal. The keyline is what separates the shape from the Studio background.

## Masters

`explore_directions.py` writes `explore/svg/` and `explore/png/`. `render_pzd65.py build()` still generates the withdrawn thin ring and is not the review entry point. Running `render_pzd65.py` now runs the exploration.

This file is a design tool. It is not the production painter.
