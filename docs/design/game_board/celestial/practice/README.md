# Celestial practice board — archived design sources

Owner decision 2026-12-11: the metallic Practice GameBoard is not production. Practice uses the original square board, original cells and the original three-slot tray, with `ArcadeBackdrop` (`celestial_clouds.webp`) and a translucent outer tray (background 0.15, border 0.20). These SVG and preview files stay as design archive. They are not in the app bundle.

The Downloads pack `pzd_practice_responsive_assets_v2_final` was not modified.

`svg/` here is the design source. The three base frames (`board_frame_base`, `piece_tray_frame_base`, `practice_plaque_base`) replace the solid shadow path with an evenodd cutout: the shadow's outer rounded rect, shifted down 7px, minus the metal's inner hole. Metal gradients, strokes and crystals are unchanged.

Runtime PNGs live in `apps/mobile/assets/game_board/celestial/practice/` at logical 1x plus `2.0x/` and `3.0x/`. `@3x` source rasters (3072² board, 5400×1800 tray) are not bundled.

Measured on the 1x export, not taken from the pack manifest:

- Thin-frame pass (2026-12-11): the metal band is narrower and the crystals sit inside it. Crystal tips end at y=30 of 400. The rounded inner corner still covers a square at 32–34, so the grid inset is 36/400 on every side. The square from that inset is fully transparent in both base and accent. Max board side is 400 logical px. The frame is scaled uniformly. Cells stay square.
- The center motif is not decoded or drawn. Practice blocked cells are a flat fill; `blocked_overlay.png` is not bundled. Tournament cell plates are unchanged.
- Tray logical size 360×120. Transparent hole (21,21)–(338,98). Corner chevrons are removed. Production center slice `28,24,332,96`. Content inset `24,22,24,22`. Slot height follows the board cell and is clamped to 56–68.
- Plaque logical size 196×52. The side diamonds hang outside the metal (text well from x=32 is clear). End cap 28 keeps the corner from stretching. Title inset is 32, so the inner text gap matches the previous plaque. Ends scale uniformly; only the middle rail grows in width.
- `crystal_gem.svg` stays here. Crystals are already in the frame art, so the gem is not in the app bundle.

Widget previews from the runtime assets: `previews/`.
