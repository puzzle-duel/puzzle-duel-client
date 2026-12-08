#!/usr/bin/env python3
"""PZD-65 design renderer — artwork masters only.

Not a production painter and not wired into ProfileFrame.
Emits editable SVG masters and PNG previews at 1× / 2× / 3×.

Geometry (Option A, immutable layout boxes):
  profile  photo 104 (r=52) inside 120
  compact  photo 28  (r=14) inside 36
Ink stays outside the photo radius. Prestige glyphs are separate assets.
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

import cairosvg
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from PIL import Image

ROOT = Path(__file__).resolve().parent
FONT_DIR_CANDIDATES = [
    Path(
        "/Users/gokhanaydin/development/flutter-sdks/flutter-3.50.0/"
        "bin/cache/artifacts/material_fonts"
    ),
    Path.home()
    / "flutter-sdk/flutter-3.50.0/bin/cache/artifacts/material_fonts",
]

# Key light: 225° (upper-left) with y increasing downward.
# 0° = east, 90° = south, 180° = west, 270° = north.


def find_fonts() -> Path:
    for path in FONT_DIR_CANDIDATES:
        if (path / "Roboto-Regular.ttf").exists():
            return path
    sys.exit("Roboto / MaterialIcons not found. Install the Flutter SDK fonts.")


FONTS = find_fonts()
ROBOTO = {
    400: TTFont(FONTS / "Roboto-Regular.ttf"),
    500: TTFont(FONTS / "Roboto-Medium.ttf"),
    700: TTFont(FONTS / "Roboto-Bold.ttf"),
}
ICONS = TTFont(FONTS / "MaterialIcons-Regular.otf")
VISIBILITY_OUTLINED = "\U0000F4A1"
VERIFIED_USER_ROUNDED = "\U000F026F"

# Illustrative own-profile snapshot, not a new economy:
# level 42 cost C(42)=182, into=82, remaining=100 (progression-001.v1).
OWN_LEVEL = 42
OWN_COST = 182
OWN_INTO = 82
OWN_REMAINING = 100


def mix(a: str, b: str, t: float) -> str:
    def parse(h: str) -> tuple[int, int, int]:
        h = h.lstrip("#")
        return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)

    ar, ag, ab = parse(a)
    br, bg, bb = parse(b)
    return "#{:02X}{:02X}{:02X}".format(
        round(ar + (br - ar) * t),
        round(ag + (bg - ag) * t),
        round(ab + (bb - ab) * t),
    )


def darken(h: str, t: float = 0.45) -> str:
    return mix(h, "#07080C", t)


def lighten(h: str, t: float = 0.55) -> str:
    return mix(h, "#FFFFFF", t)


# Material language. Ranges and wire ids are binding.
TIERS = [
    dict(
        id="neutral",
        min_level=1,
        max_level=4,
        en="Neutral",
        tr="Nötr",
        sample_level=3,
        primary="Satin gunmetal",
        secondary="Soft graphite lip",
        hi="#C5CED8",
        mid="#6E7784",
        lo="#343B44",
        groove="#161A20",
        lip="#101318",
        spec=0.16,
        spec_tint="#F4F7FA",
        spec_span=(208, 248),
        groove_bias=0.0,
        ornament="none",
        glyph="ingot",
        reflection="Broad, low-contrast satin. No mirror streak.",
        compact_limit="Rivets and brush are absent. Identity is the cool gray metal plus the blank ingot glyph.",
    ),
    dict(
        id="bronze",
        min_level=5,
        max_level=9,
        en="Bronze",
        tr="Bronz",
        sample_level=7,
        primary="Forged copper",
        secondary="Dark cuprite recess",
        hi="#E0A56E",
        mid="#A15C34",
        lo="#4A2814",
        groove="#241208",
        lip="#140C08",
        spec=0.30,
        spec_tint="#FFE1C2",
        spec_span=(206, 250),
        groove_bias=0.0,
        ornament="rivets",
        brush=True,
        glyph="chevron",
        reflection="Warm brushed body. Specular is short and copper-tinted.",
        compact_limit="Four rivets shrink to specks at 1×. At 3× they remain four dark dots. The chevron glyph carries the tier.",
    ),
    dict(
        id="silver",
        min_level=10,
        max_level=19,
        en="Silver",
        tr="Gümüş",
        sample_level=15,
        primary="Polished silver",
        secondary="Cool graphite recess",
        hi="#F7FAFC",
        mid="#C5CED6",
        lo="#5E6874",
        groove="#2C343E",
        lip="#1A2028",
        spec=0.72,
        spec_tint="#FFFFFF",
        spec_span=(204, 252),
        groove_bias=-0.02,
        ornament="polished-edge",
        glyph="chevron-cut",
        reflection="Crisp white catchlight on the outer bevel. Inner bevel flips the light.",
        compact_limit="The polish reads as a bright upper-left edge against a gray body. Fine edge line softens at 1×.",
    ),
    dict(
        id="gold",
        min_level=20,
        max_level=34,
        en="Gold",
        tr="Altın",
        sample_level=28,
        primary="Champagne gold",
        secondary="Antique recess",
        hi="#F6E2AE",
        mid="#C9963C",
        lo="#6A4A14",
        groove="#2E2208",
        lip="#1A1408",
        spec=0.50,
        spec_tint="#FFF6D8",
        spec_span=(206, 248),
        groove_bias=0.0,
        ornament="facets",
        glyph="rhombus",
        reflection="Facet wedges live inside the body band. Edges stay circular.",
        compact_limit="Eight facets merge into a warm mottled band at 1×. At 2×/3× the cuts remain. Rhombus glyph stays separate.",
    ),
    dict(
        id="platinum",
        min_level=35,
        max_level=49,
        en="Platinum",
        tr="Platin",
        sample_level=42,
        primary="Cool platinum",
        secondary="Ice-gray rails",
        hi="#F4F8FC",
        mid="#C9D3DE",
        lo="#5A6572",
        groove="#1E262E",
        lip="#12181E",
        spec=0.58,
        spec_tint="#FFFFFF",
        spec_span=(206, 248),
        groove_bias=0.06,
        ornament="dual-rail",
        glyph="register",
        reflection="Wider dark channel between two bright rails. One pale gem at north, inside the band.",
        compact_limit="Dual rail survives at 3× as a dark line. The north gem is a speck at 1×. Register glyph is the prestige mark.",
    ),
    dict(
        id="diamond",
        min_level=50,
        max_level=99,
        en="Diamond",
        tr="Elmas",
        sample_level=75,
        primary="Ice crystal",
        secondary="Steel-blue recess",
        hi="#F3FAFF",
        mid="#D5E4EE",
        lo="#5E7384",
        groove="#243038",
        lip="#12181E",
        spec=0.46,
        spec_tint="#D7ECF8",
        spec_span=(204, 252),
        groove_bias=0.0,
        ornament="crystal",
        glyph="hex",
        reflection="Blue catchlight, not cyan bloom. Six ice wedges sit in the body band.",
        compact_limit="Crystal wedges read as a pale broken highlight at 1×. Blue tint and hex glyph separate it from silver.",
    ),
    dict(
        id="legendary",
        min_level=100,
        max_level=249,
        en="Legendary",
        tr="Efsanevi",
        sample_level=140,
        primary="Royal antique gold",
        secondary="Burgundy enamel inlay",
        hi="#F0D59A",
        mid="#B18434",
        lo="#5C4212",
        groove="#2A1C08",
        lip="#140E06",
        spec=0.40,
        spec_tint="#FFF1CC",
        spec_span=(210, 246),
        groove_bias=0.0,
        ornament="enamel",
        enamel="#6E1C32",
        enamel_edge="#E6C56A",
        glyph="shield",
        reflection="One enamel sector at north, inside the ring. The shield is the glyph, not the silhouette.",
        compact_limit="Enamel reads as a dark red cap on the ring at 36 px. The shield glyph is the heraldic identity.",
    ),
    dict(
        id="mythic",
        min_level=250,
        max_level=499,
        en="Mythic",
        tr="Mistik",
        sample_level=320,
        primary="Amethyst metal",
        secondary="Violet cabochon",
        hi="#E6D6F2",
        mid="#8A649E",
        lo="#3A2448",
        groove="#1A1024",
        lip="#100818",
        spec=0.34,
        spec_tint="#F3E8FA",
        spec_span=(206, 248),
        groove_bias=0.0,
        ornament="cabochon",
        gem="#A678C4",
        glyph="crescents",
        reflection="Violet specular, restrained. Cabochon sits at north inside the band.",
        compact_limit="Cabochon becomes a single violet dot at 1×. Twin-crescent glyph is the tier mark. Name stays Mistik, not Mystic.",
    ),
    dict(
        id="immortal",
        min_level=500,
        max_level=999,
        en="Immortal",
        tr="Ölümsüz",
        sample_level=640,
        primary="Titanium",
        secondary="Gold inner rail",
        hi="#E4E8EC",
        mid="#8E959C",
        lo="#3A4046",
        groove="#1A1E22",
        lip="#101214",
        spec=0.28,
        spec_tint="#F7F8F8",
        spec_span=(208, 246),
        groove_bias=0.0,
        ornament="gold-rail",
        gold="#D4B15E",
        glyph="halo",
        reflection="Matte titanium body. Inner bevel is gold. Three gold ticks at the crown hint at the halo; the halo itself is the glyph.",
        compact_limit="Gold rail remains a warm inner edge. Three ticks merge at 1×. Triple-halo glyph separates at 2×/3× and tightens at 1×.",
    ),
    dict(
        id="infinity",
        min_level=1000,
        max_level=None,
        en="Infinity",
        tr="Sonsuzluk",
        sample_level=1200,
        primary="Dark platinum",
        secondary="Mirror inner rail",
        hi="#D5DCE4",
        mid="#4A525C",
        lo="#1A1E24",
        groove="#0C0E12",
        lip="#08090C",
        spec=0.78,
        spec_tint="#FFFFFF",
        spec_span=(216, 240),
        groove_bias=-0.03,
        ornament="mirror-rail",
        glyph="infinity",
        reflection="Darkest body, narrowest and brightest catchlight, near-white inner rail. No ribbon over the photo.",
        compact_limit="The lemniscate is the glyph, not a frame silhouette. At 36 px the ring reads as a dark mirror with a hard white glint.",
    ),
]


def polar(cx: float, cy: float, r: float, deg: float) -> tuple[float, float]:
    a = math.radians(deg)
    return cx + r * math.cos(a), cy + r * math.sin(a)


def annular_sector(cx, cy, r_out, r_in, a0, a1) -> str:
    p0 = polar(cx, cy, r_out, a0)
    p1 = polar(cx, cy, r_out, a1)
    p2 = polar(cx, cy, r_in, a1)
    p3 = polar(cx, cy, r_in, a0)
    delta = (a1 - a0) % 360
    large = 1 if delta > 180 else 0
    return (
        f"M {p0[0]:.2f},{p0[1]:.2f} "
        f"A {r_out:.2f},{r_out:.2f} 0 {large} 1 {p1[0]:.2f},{p1[1]:.2f} "
        f"L {p2[0]:.2f},{p2[1]:.2f} "
        f"A {r_in:.2f},{r_in:.2f} 0 {large} 0 {p3[0]:.2f},{p3[1]:.2f} Z"
    )


def annulus(cx, cy, r_out, r_in) -> str:
    return annular_sector(cx, cy, r_out, r_in, 0, 359.99)


def arc_d(cx, cy, r, a0, a1) -> str:
    p0 = polar(cx, cy, r, a0)
    p1 = polar(cx, cy, r, a1)
    delta = (a1 - a0) % 360
    large = 1 if delta > 180 else 0
    return (
        f"M {p0[0]:.2f},{p0[1]:.2f} "
        f"A {r:.2f},{r:.2f} 0 {large} 1 {p1[0]:.2f},{p1[1]:.2f}"
    )


def layout_box(kind: str) -> dict:
    if kind == "profile":
        size, photo = 120.0, 52.0
        outer = 59.25  # 0.75 px antialias margin inside the 120 box
    else:
        size, photo = 36.0, 14.0
        outer = 17.65
    t = outer - photo
    return dict(kind=kind, size=size, cx=size / 2, cy=size / 2, photo=photo, outer=outer, t=t)


def bands(box: dict, tier: dict) -> dict:
    p, t = box["photo"], box["t"]
    bias = tier["groove_bias"]
    g0 = p + t * (0.30 + bias)
    g1 = p + t * (0.43 + bias)
    return dict(
        lip0=p + 0.15,
        lip1=p + t * 0.10,
        inner0=p + t * 0.10,
        inner1=g0,
        groove0=g0,
        groove1=g1,
        body0=g1,
        body1=p + t * 0.78,
        bevel0=p + t * 0.78,
        bevel1=p + t * 0.91,
        rim0=p + t * 0.91,
        rim1=box["outer"],
    )


def frame_svg(tier: dict, kind: str, reduced: bool) -> str:
    box = layout_box(kind)
    b = bands(box, tier)
    cx, cy = box["cx"], box["cy"]
    uid = f"{tier['id']}-{kind}-{'rm' if reduced else 'full'}"
    s = box["size"]
    hi, mid, lo = tier["hi"], tier["mid"], tier["lo"]
    parts = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{s:.0f}" height="{s:.0f}" '
        f'viewBox="0 0 {s:.0f} {s:.0f}" role="img" aria-label="{tier["en"]} frame">',
        f"<!-- PZD-65 {uid}. Photo aperture r={box['photo']} is unpainted. Not production. -->",
        "<defs>",
        f'<linearGradient id="{uid}-body" x1="0.10" y1="0.06" x2="0.90" y2="0.94">',
        f'<stop offset="0" stop-color="{hi}"/>',
        f'<stop offset="0.42" stop-color="{mid}"/>',
        f'<stop offset="1" stop-color="{lo}"/>',
        "</linearGradient>",
        f'<linearGradient id="{uid}-inner" x1="0.88" y1="0.92" x2="0.12" y2="0.08">',
        f'<stop offset="0" stop-color="{lighten(hi, 0.35)}"/>',
        f'<stop offset="0.55" stop-color="{mid}"/>',
        f'<stop offset="1" stop-color="{darken(lo, 0.25)}"/>',
        "</linearGradient>",
        f'<linearGradient id="{uid}-bevel" x1="0.08" y1="0.04" x2="0.92" y2="0.96">',
        f'<stop offset="0" stop-color="{lighten(hi, 0.75)}"/>',
        f'<stop offset="0.38" stop-color="{hi}"/>',
        f'<stop offset="1" stop-color="{darken(lo, 0.35)}"/>',
        "</linearGradient>",
    ]
    if tier.get("brush") and kind == "profile":
        parts.append(
            f'<pattern id="{uid}-brush" width="2.4" height="2.4" patternUnits="userSpaceOnUse" '
            f'patternTransform="rotate(22)">'
            f'<rect width="2.4" height="2.4" fill="none"/>'
            f'<path d="M0,0 L0,2.4" stroke="{darken(lo, 0.2)}" stroke-width="0.35" opacity="0.55"/>'
            f"</pattern>"
        )
    parts.append("</defs>")

    def ring(r0, r1, fill, opacity=1.0):
        # Stroke-centered band. A full-circle arc path makes CairoSVG divide by zero.
        radius = (r0 + r1) / 2
        width = max(0.2, r1 - r0)
        op = f' opacity="{opacity:.2f}"' if opacity < 0.999 else ""
        parts.append(
            f'<circle cx="{cx:.2f}" cy="{cy:.2f}" r="{radius:.2f}" fill="none" '
            f'stroke="{fill}" stroke-width="{width:.2f}"{op}/>'
        )

    ring(b["rim0"], b["rim1"], tier["lip"])
    ring(b["bevel0"], b["bevel1"], f"url(#{uid}-bevel)")
    ring(b["body0"], b["body1"], f"url(#{uid}-body)")
    if tier.get("brush") and kind == "profile":
        ring(b["body0"], b["body1"], f"url(#{uid}-brush)", 0.55)
    ring(b["groove0"], b["groove1"], tier["groove"])
    ring(b["inner0"], b["inner1"], f"url(#{uid}-inner)")
    ring(b["lip0"], b["lip1"], tier["lip"])

    # Machined hairline where the body meets the groove.
    hair_r = (b["groove1"] + b["body0"]) / 2
    hair_w = 0.45 if kind == "profile" else 0.28
    parts.append(
        f'<circle cx="{cx}" cy="{cy}" r="{hair_r:.2f}" fill="none" '
        f'stroke="{lighten(hi, 0.25)}" stroke-width="{hair_w}" opacity="0.55"/>'
    )

    ornament(parts, tier, box, b, reduced)

    if not reduced and tier["spec"] > 0:
        a0, a1 = tier["spec_span"]
        if kind == "compact" and tier["id"] == "infinity":
            # Wider white glint so Infinity separates from Immortal at 36 px.
            # The wedge stays on the outer bevel, outside the photo.
            a0, a1 = 200, 256
        spec_in, spec_out = b["bevel0"], b["bevel1"]
        parts.append(
            f'<path fill="{tier["spec_tint"]}" opacity="{tier["spec"]:.2f}" '
            f'd="{annular_sector(cx, cy, spec_out, spec_in, a0, a1)}"/>'
        )
        hot0 = a0 + (a1 - a0) * 0.28
        hot1 = a0 + (a1 - a0) * 0.72
        parts.append(
            f'<path fill="#FFFFFF" opacity="{min(0.85, tier["spec"] + 0.25):.2f}" '
            f'd="{annular_sector(cx, cy, spec_out, (spec_in + spec_out) / 2, hot0, hot1)}"/>'
        )
        # Faint opposite bounce. Static reflection, omitted with specular under reduced motion.
        parts.append(
            f'<path fill="{tier["spec_tint"]}" opacity="{tier["spec"] * 0.18:.2f}" '
            f'd="{annular_sector(cx, cy, spec_out, spec_in, 18, 52)}"/>'
        )

    parts.append("</svg>")
    return "\n".join(parts)


def ornament(parts: list[str], tier: dict, box: dict, b: dict, reduced: bool) -> None:
    kind = box["kind"]
    cx, cy = box["cx"], box["cy"]
    fade = 0.72 if reduced else 1.0
    mid_r = (b["body0"] + b["body1"]) / 2
    name = tier["ornament"]
    if name == "rivets":
        # Compact rivets stay inside the body band (mid ≈ 16.2, photo r = 14).
        rad = 1.28 if kind == "profile" else 0.82
        for deg in (0, 90, 180, 270):
            x, y = polar(cx, cy, mid_r, deg)
            hx, hy = polar(x, y, rad * 0.35, 225)
            parts.append(
                f'<circle cx="{x:.2f}" cy="{y:.2f}" r="{rad:.2f}" fill="{tier["lo"]}" opacity="{fade:.2f}"/>'
            )
            parts.append(
                f'<circle cx="{hx:.2f}" cy="{hy:.2f}" r="{rad * 0.38:.2f}" fill="{tier["hi"]}" opacity="{fade:.2f}"/>'
            )
    elif name == "polished-edge":
        parts.append(
            f'<circle cx="{cx}" cy="{cy}" r="{b["bevel1"] - 0.15:.2f}" fill="none" '
            f'stroke="#FFFFFF" stroke-width="{"0.55" if kind == "profile" else "0.62"}" opacity="{0.85 * fade:.2f}"/>'
        )
    elif name == "facets":
        span = 14 if kind == "compact" else 9
        for i, deg in enumerate(range(0, 360, 45)):
            if kind == "compact":
                fill = lighten(tier["hi"], 0.2) if i % 2 == 0 else darken(tier["lo"], 0.4)
            else:
                fill = tier["hi"] if i % 2 == 0 else darken(tier["lo"], 0.15)
            parts.append(
                f'<path fill="{fill}" opacity="{0.9 * fade:.2f}" '
                f'd="{annular_sector(cx, cy, b["body1"], b["body0"], deg - span, deg + span)}"/>'
            )
    elif name == "dual-rail":
        gem_r = 1.55 if kind == "profile" else 1.45
        rail_w = 0.85 if kind == "profile" else 0.85
        # Compact gem is pulled inward so a larger stone still clears the photo.
        place_r = mid_r if kind == "profile" else mid_r - 0.25
        x, y = polar(cx, cy, place_r, 270)
        parts.append(
            f'<circle cx="{cx}" cy="{cy}" r="{(b["bevel0"] + b["bevel1"]) / 2:.2f}" fill="none" '
            f'stroke="{lighten(tier["hi"], 0.55)}" stroke-width="{rail_w}" '
            f'opacity="{0.9 * fade:.2f}"/>'
        )
        # Gem stays inside the body band (compact inner edge ≈ 15.2 > photo 14).
        d = gem_path(x, y, gem_r)
        gem_fill = "#1E3A4A" if kind == "compact" else "#E7F2F8"
        gem_edge = "#0E2430" if kind == "compact" else "#8AA4B4"
        parts.append(f'<path d="{d}" fill="{gem_fill}" stroke="{gem_edge}" stroke-width="{gem_r * 0.18:.2f}" opacity="{fade:.2f}"/>')
        parts.append(
            f'<path d="{gem_path(x, y, gem_r * 0.42)}" fill="#FFFFFF" opacity="{0.9 * fade:.2f}"/>'
        )
    elif name == "crystal":
        span = 16 if kind == "compact" else 8
        for i, deg in enumerate((270, 330, 30, 90, 150, 210)):
            if kind == "compact":
                fill = "#F4FBFF" if i % 2 == 0 else "#102838"
            else:
                fill = "#F7FBFF" if i % 2 == 0 else "#7E9AAD"
            parts.append(
                f'<path fill="{fill}" opacity="{0.95 * fade:.2f}" '
                f'd="{annular_sector(cx, cy, b["body1"], b["body0"], deg - span, deg + span)}"/>'
            )
    elif name == "enamel":
        a0, a1 = (224, 316) if kind == "compact" else (242, 298)
        parts.append(
            f'<path fill="{tier["enamel"]}" opacity="{fade:.2f}" '
            f'd="{annular_sector(cx, cy, b["body1"], b["body0"], a0, a1)}"/>'
        )
        edge_w = 0.55 if kind == "profile" else 0.7
        parts.append(
            f'<path fill="none" stroke="{tier["enamel_edge"]}" stroke-width="{edge_w}" '
            f'opacity="{fade:.2f}" d="{arc_d(cx, cy, mid_r, a0 + 8, a1 - 8)}"/>'
        )
    elif name == "cabochon":
        gem_r = 2.15 if kind == "profile" else 1.18
        x, y = polar(cx, cy, mid_r, 270)
        parts.append(
            f'<circle cx="{x:.2f}" cy="{y:.2f}" r="{gem_r:.2f}" fill="{tier["gem"]}" opacity="{fade:.2f}"/>'
        )
        parts.append(
            f'<circle cx="{x - gem_r * 0.28:.2f}" cy="{y - gem_r * 0.28:.2f}" r="{gem_r * 0.28:.2f}" '
            f'fill="#FFFFFF" opacity="{0.8 * fade:.2f}"/>'
        )
    elif name == "gold-rail":
        parts.append(
            f'<circle cx="{cx}" cy="{cy}" r="{(b["inner0"] + b["inner1"]) / 2:.2f}" fill="none" '
            f'stroke="{tier["gold"]}" stroke-width="{"1.15" if kind == "profile" else "0.85"}" opacity="{fade:.2f}"/>'
        )
        tick_r = 0.72 if kind == "profile" else 0.52
        for deg in (250, 270, 290):
            x, y = polar(cx, cy, mid_r, deg)
            parts.append(
                f'<circle cx="{x:.2f}" cy="{y:.2f}" r="{tick_r:.2f}" fill="{tier["gold"]}" opacity="{fade:.2f}"/>'
            )
    elif name == "mirror-rail":
        parts.append(
            f'<circle cx="{cx}" cy="{cy}" r="{(b["inner0"] + b["inner1"]) / 2:.2f}" fill="none" '
            f'stroke="{lighten(tier["hi"], 0.65)}" stroke-width="{"0.9" if kind == "profile" else "0.8"}" opacity="{fade:.2f}"/>'
        )


def gem_path(x: float, y: float, r: float) -> str:
    pts = [polar(x, y, r, deg) for deg in (270, 0, 90, 180)]
    return "M " + " L ".join(f"{px:.2f},{py:.2f}" for px, py in pts) + " Z"


# Light inks are darker metal, not a pale tint of the dark-theme highlight.
# Every value below is at least 3:1 against Studio light #F3F5F8 (measured in build()).
LIGHT_GLYPH = {
    "neutral": dict(hi="#5A6572", mid="#3A424C", lo="#2A313A"),
    "bronze": dict(hi="#A86A3A", mid="#6B3A1C", lo="#5C3A18"),
    "silver": dict(hi="#2F3A46", mid="#4A5564", lo="#5A6572"),
    "gold": dict(hi="#9A7030", mid="#7A5410", lo="#5C3A18"),
    "platinum": dict(hi="#4E6274", mid="#2F3A46", lo="#3E4C5C"),
    "diamond": dict(hi="#3E5C72", mid="#243848", lo="#1A2C3A", facet="#5E8094"),
    "legendary": dict(hi="#8A6A28", mid="#5A1830", lo="#8A6A28", enamel="#5A1830", edge="#8A6A28"),
    "mythic": dict(hi="#6A4A88", mid="#4A3068", lo="#3E2854"),
    "immortal": dict(hi="#8A6420", mid="#6E5018", lo="#5C4212", gold="#6E5018"),
    "infinity": dict(hi="#3A4450", mid="#2A313A", lo="#1E242C"),
}

LIGHT_BG = "#F3F5F8"
DARK_BG = "#070B14"


def rel_luminance(hex_color: str) -> float:
    h = hex_color.lstrip("#")
    channels = [int(h[i : i + 2], 16) / 255 for i in (0, 2, 4)]

    def channel(value: float) -> float:
        if value <= 0.04045:
            return value / 12.92
        return ((value + 0.055) / 1.055) ** 2.4

    red, green, blue = (channel(value) for value in channels)
    return 0.2126 * red + 0.7152 * green + 0.0722 * blue


def contrast_ratio(a: str, b: str) -> float:
    left, right = rel_luminance(a), rel_luminance(b)
    hi, lo = max(left, right), min(left, right)
    return (hi + 0.05) / (lo + 0.05)


def glyph_ink(tier: dict, dark: bool) -> dict:
    if dark:
        ink = dict(
            hi=tier["hi"],
            mid=tier["mid"],
            lo=tier["lo"],
            gold=tier.get("gold", tier["hi"]),
            enamel=tier.get("enamel", tier["mid"]),
            edge=tier.get("enamel_edge", tier["hi"]),
            facet="#F7FBFF" if tier["id"] == "diamond" else tier["hi"],
        )
        # Frame recesses can stay dark. Glyph fills that sit on #070B14 cannot.
        if tier["id"] == "bronze":
            ink["lo"] = "#C46A3A"
        if tier["id"] == "legendary":
            ink["enamel"] = "#A84858"
        return ink
    base = LIGHT_GLYPH[tier["id"]]
    ink = dict(gold=base["hi"], enamel=base["mid"], edge=base["hi"], facet=base["hi"])
    ink.update(base)
    return ink


def glyph_svg(tier: dict, dark: bool = True) -> str:
    ink = glyph_ink(tier, dark)
    body = _glyph_body(tier["glyph"], ink)
    theme = "dark" if dark else "light"
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" '
        f'role="img" aria-label="{tier["en"]} prestige glyph {theme}">\n'
        f"<!-- PZD-65 glyph {tier['id']} {theme}. Transparent. Beside the photo, never over it. -->\n"
        f"{body}\n</svg>"
    )


def _glyph_body(kind: str, ink: dict) -> str:
    hi, mid, lo = ink["hi"], ink["mid"], ink["lo"]
    if kind == "ingot":
        # One vertical plate. A short horizontal bar was reading as an equals sign.
        return (
            f'<rect x="7.6" y="3.2" width="8.8" height="17.6" rx="2.2" fill="{mid}" stroke="{lo}" stroke-width="0.75"/>'
            f'<path d="M9.4,6.4 H14.6" fill="none" stroke="{hi}" stroke-width="0.9" stroke-linecap="round"/>'
        )
    if kind == "chevron":
        return (
            f'<path fill="{mid}" stroke="{lo}" stroke-width="0.45" stroke-linejoin="round" '
            f'd="M12,3.2 L19.4,12.6 H15.4 L12,8.4 L8.6,12.6 H4.6 Z"/>'
            f'<path fill="{hi}" d="M12,4.8 L15.6,9.4 L12,7.6 L8.4,9.4 Z"/>'
            f'<rect x="6.2" y="15.2" width="11.6" height="2.6" rx="0.6" fill="{lo}"/>'
            f'<rect x="6.2" y="15.2" width="11.6" height="0.7" rx="0.3" fill="{hi}"/>'
        )
    if kind == "chevron-cut":
        return (
            f'<path d="M4.6,15.2 L12,4.2 L19.4,15.2" fill="none" stroke="{hi}" stroke-width="1.7" stroke-linejoin="round" stroke-linecap="round"/>'
            f'<path d="M7.4,15.2 L12,8.4 L16.6,15.2" fill="none" stroke="{lo}" stroke-width="1.15" stroke-linejoin="round" stroke-linecap="round"/>'
        )
    if kind == "rhombus":
        return (
            f'<path fill="{mid}" stroke="{lo}" stroke-width="0.45" d="M12,2.8 L20.4,12 L12,21.2 L3.6,12 Z"/>'
            f'<path fill="{hi}" d="M12,4.2 L16.2,12 L12,10.2 Z" opacity="0.95"/>'
            f'<path fill="{lo}" d="M12,19.6 L16.2,12 L12,13.6 Z" opacity="0.55"/>'
        )
    if kind == "register":
        return (
            f'<circle cx="12" cy="12" r="7.2" fill="none" stroke="{mid}" stroke-width="1.7"/>'
            f'<path d="M12,6.2 V9.1 M12,14.9 V17.8 M6.2,12 H9.1 M14.9,12 H17.8" '
            f'stroke="{hi}" stroke-width="1.35" stroke-linecap="square"/>'
            f'<circle cx="12" cy="12" r="1.15" fill="{lo}"/>'
        )
    if kind == "hex":
        return (
            f'<path fill="{mid}" stroke="{lo}" stroke-width="0.55" stroke-linejoin="round" '
            f'd="M12,2.4 L19.6,7 V17 L12,21.6 L4.4,17 V7 Z"/>'
            f'<path fill="{hi}" d="M12,2.4 L19.6,7 L12,12 L4.4,7 Z"/>'
            f'<path fill="{ink["facet"]}" d="M12,5.2 L15.4,7.4 L12,9.6 L8.6,7.4 Z"/>'
            f'<path d="M12,9.6 V18.4" stroke="{lo}" stroke-width="0.7"/>'
        )
    if kind == "shield":
        return (
            f'<path fill="{ink["enamel"]}" stroke="{ink["edge"]}" stroke-width="1.15" '
            f'stroke-linejoin="round" d="M12,2.4 L20.2,5.8 V13.2 C20.2,17.2 12,21.6 12,21.6 '
            f'C12,21.6 3.8,17.2 3.8,13.2 V5.8 Z"/>'
            f'<path fill="{ink["edge"]}" d="M12,7.2 L16.4,13.4 H13.4 L12,11.2 L10.6,13.4 H7.6 Z"/>'
        )
    if kind == "crescents":
        # Chord must be shorter than the diameter or Cairo drops the arc.
        # Left moon bulges west; right moon bulges east. Computed intersections.
        return (
            f'<path fill="{mid}" d="M10.03,7.22 A6,6 0 1 0 10.03,16.78 A4.8,4.8 0 1 1 10.03,7.22 Z"/>'
            f'<path fill="{hi}" d="M13.97,7.22 A6,6 0 1 1 13.97,16.78 A4.8,4.8 0 1 0 13.97,7.22 Z"/>'
        )
    if kind == "halo":
        gold = ink["gold"]
        # Closed rings. A bottom gap was tested and read as a wifi mark at 14 px.
        return (
            f'<circle cx="12" cy="12" r="9.3" fill="none" stroke="{gold}" stroke-width="1.7"/>'
            f'<circle cx="12" cy="12" r="5.5" fill="none" stroke="{gold}" stroke-width="1.7"/>'
            f'<circle cx="12" cy="12" r="1.7" fill="{gold}"/>'
        )
    if kind == "infinity":
        return (
            f'<path fill="none" stroke="{hi}" stroke-width="2.15" stroke-linecap="round" stroke-linejoin="round" '
            f'd="M6.2,12 C6.2,8.6 8.4,7.4 12,12 C15.6,16.6 17.8,15.4 17.8,12 '
            f'C17.8,8.6 15.6,7.4 12,12 C8.4,16.6 6.2,15.4 6.2,12 Z"/>'
        )
    raise ValueError(kind)


class TextPen:
    def __init__(self, font: TTFont, label: str = ""):
        self.label = label
        self.font = font
        self.cmap = font.getBestCmap()
        self.glyphset = font.getGlyphSet()
        self.upem = font["head"].unitsPerEm

    def paths(self, text: str, size: float, x: float, y: float, anchor: str = "start") -> str:
        glyphs = []
        for ch in text:
            name = self.cmap.get(ord(ch))
            if name is None:
                raise SystemExit(
                    f"Font missing U+{ord(ch):04X} ({ch!r}) in {text!r} "
                    f"font={getattr(self, 'label', '?')}"
                )
            glyphs.append(name)
        scale = size / self.upem
        width = sum(self.glyphset[name].width for name in glyphs) * scale
        if anchor == "middle":
            x -= width / 2
        elif anchor == "end":
            x -= width
        chunks = []
        cursor = x
        for name in glyphs:
            pen = SVGPathPen(self.glyphset)
            transform = TransformPen(pen, (scale, 0, 0, -scale, cursor, y))
            self.glyphset[name].draw(transform)
            commands = pen.getCommands()
            if commands:
                chunks.append(commands)
            cursor += self.glyphset[name].width * scale
        return "".join(f'<path d="{d}"/>' for d in chunks)


TEXT = {weight: TextPen(font, str(weight)) for weight, font in ROBOTO.items()}
ICON_PEN = TextPen(ICONS, "icons")


def text_paths(text: str, size: float, x: float, y: float, weight: int = 400, anchor: str = "start") -> str:
    return TEXT[weight].paths(text, size, x, y, anchor)


def icon_paths(char: str, size: float, x: float, y: float) -> str:
    return ICON_PEN.paths(char, size, x, y, "start")


def avatar(cx: float, cy: float, r: float, hair: str = "#4A3428") -> str:
    # Matches the production UAT painter: disc, hair cap, eyes, smile. Not a photo of a person.
    return (
        f'<circle cx="{cx:.2f}" cy="{cy:.2f}" r="{r:.2f}" fill="#1A2438"/>'
        f'<circle cx="{cx:.2f}" cy="{cy + r * 0.12:.2f}" r="{r * 0.72:.2f}" fill="#E0B08A"/>'
        f'<ellipse cx="{cx:.2f}" cy="{cy - r * 0.28:.2f}" rx="{r * 0.70:.2f}" ry="{r * 0.40:.2f}" fill="{hair}"/>'
        f'<circle cx="{cx - r * 0.22:.2f}" cy="{cy + r * 0.02:.2f}" r="{r * 0.075:.2f}" fill="#1B1B1B"/>'
        f'<circle cx="{cx + r * 0.22:.2f}" cy="{cy + r * 0.02:.2f}" r="{r * 0.075:.2f}" fill="#1B1B1B"/>'
        f'<path d="M {cx - r * 0.18:.2f},{cy + r * 0.22:.2f} Q {cx:.2f},{cy + r * 0.36:.2f} {cx + r * 0.18:.2f},{cy + r * 0.22:.2f}" '
        f'fill="none" stroke="#5A3A2A" stroke-width="{max(0.6, r * 0.045):.2f}" stroke-linecap="round"/>'
    )


def wrap_svg(width: float, height: float, body: str, label: str) -> str:
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width:.2f}" height="{height:.2f}" '
        f'viewBox="0 0 {width:.2f} {height:.2f}" role="img" aria-label="{label}">\n{body}\n</svg>'
    )


def paint_frame_at(tier: dict, kind: str, reduced: bool, x: float, y: float) -> str:
    box = layout_box(kind)
    inner = frame_svg(tier, kind, reduced)
    # Strip outer svg tags and nest.
    inner_body = inner.split(">", 1)[1].rsplit("</svg>", 1)[0]
    return f'<g transform="translate({x:.2f},{y:.2f})">{inner_body}</g>'


def paint_glyph_at(tier: dict, x: float, y: float, size: float, dark: bool = True) -> str:
    raw = glyph_svg(tier, dark)
    body = raw.split(">", 1)[1].rsplit("</svg>", 1)[0]
    return f'<g transform="translate({x:.2f},{y:.2f}) scale({size / 24:.4f})">{body}</g>'


def themed(dark: bool) -> dict:
    if dark:
        return dict(
            bg="#070B14",
            card="#152038",
            card_border="#2E4060",
            text="#F2F6FF",
            secondary="#A8B6D4",
            muted="#6E7F9E",
            chip="#1C2B48",
            chip_border="#2E4060",
            accent="#5CE1E6",
            success="#5CFFB0",
            score="#FFD166",
            track="#1C2B48",
            self_fill="rgba(92,225,230,0.12)",
            self_border="#5CE1E6",
            medal1="#FFD166",
            medal2="#D5DEEF",
            medal3="#E0A36A",
        )
    return dict(
        bg="#F3F5F8",
        card="#FFFFFF",
        card_border="#D5DDE8",
        text="#152038",
        secondary="#3A4A62",
        muted="#5C6B82",
        chip="#E7EDF5",
        chip_border="#C9D3E0",
        accent="#0E7C82",
        success="#0E8F5B",
        score="#8A6414",
        track="#E7EDF5",
        self_fill="rgba(14,124,130,0.10)",
        self_border="#0E7C82",
        medal1="#C8963A",
        medal2="#8A93A3",
        medal3="#A56B3A",
    )


def contact_sheet(kind: str, dark: bool, reduced: bool, locale: str) -> str:
    theme = themed(dark)
    box = layout_box(kind)
    glyph = 22 if kind == "profile" else 14
    cell_w = 168 if kind == "profile" else 132
    cell_h = box["size"] + glyph * 0 + 78
    cols = 5
    rows = 2
    margin = 28
    width = margin * 2 + cols * cell_w
    height = 78 + rows * cell_h + 36
    title = "Profile 104/120" if kind == "profile" else "Compact 28/36"
    motion = "reduced motion" if reduced else "full specular"
    lang = "TR" if locale == "tr" else "EN"
    bg_name = "dark" if dark else "light"
    parts = [
        f'<rect width="{width}" height="{height}" fill="{theme["bg"]}"/>',
        f'<g fill="{theme["text"]}">{text_paths(f"PZD-65 {title} · {bg_name} · {motion} · {lang}", 16, margin, 36, 700)}</g>',
        f'<g fill="{theme["secondary"]}">{text_paths("Exact logical pixels. Glyph sits beside the frame, outside the photo.", 11, margin, 56, 400)}</g>',
    ]
    for index, tier in enumerate(TIERS):
        col, row = index % cols, index // cols
        x = margin + col * cell_w
        y = 78 + row * cell_h
        frame_x = x + (cell_w - box["size"] - 8 - glyph) / 2
        frame_y = y
        parts.append(avatar(frame_x + box["cx"], frame_y + box["cy"], box["photo"]))
        parts.append(paint_frame_at(tier, kind, reduced, frame_x, frame_y))
        parts.append(
            paint_glyph_at(
                tier,
                frame_x + box["size"] + 8,
                frame_y + (box["size"] - glyph) / 2,
                glyph,
                dark,
            )
        )
        label = tier["tr"] if locale == "tr" else tier["en"]
        other = tier["en"] if locale == "tr" else tier["tr"]
        lx = frame_x + box["size"] / 2
        base = frame_y + box["size"] + 18
        parts.append(f'<g fill="{theme["text"]}">{text_paths(label, 13, lx, base, 700, "middle")}</g>')
        parts.append(f'<g fill="{theme["secondary"]}">{text_paths(other, 11, lx, base + 16, 400, "middle")}</g>')
        span = f'{tier["min_level"]}+' if tier["max_level"] is None else f'{tier["min_level"]}–{tier["max_level"]}'
        parts.append(
            f'<g fill="{theme["muted"]}">{text_paths(f"{tier['id']} · L{span}", 10, lx, base + 32, 400, "middle")}</g>'
        )
    return wrap_svg(width, height, "\n".join(parts), f"PZD-65 {title} {bg_name}")


def level_chip(theme: dict, label: str, x: float, y: float, compact: bool = False) -> tuple[str, float]:
    size = 9 if compact else 12
    # Approximate Roboto Bold width: 0.56em average, measured properly via pen width is heavier.
    # Draw chip wide enough for "Sv 1200".
    pad_x = 4 if compact else 10
    text_w = max(28, len(label) * size * 0.58)
    w = text_w + pad_x * 2
    h = 14 if compact else 22
    body = (
        f'<rect x="{x:.2f}" y="{y:.2f}" width="{w:.2f}" height="{h:.2f}" rx="{h}" '
        f'fill="{theme["chip"]}" stroke="{theme["chip_border"]}"/>'
        f'<g fill="{theme["text"]}">{text_paths(label, size, x + w / 2, y + (h + size * 0.72) / 2, 700, "middle")}</g>'
    )
    return body, w


def profile_mock(kind: str, dark: bool, locale: str) -> str:
    """kind: own | public | preview. Layout follows ProfileHero, not a new composition."""
    theme = themed(dark)
    tier = next(t for t in TIERS if t["id"] == ("platinum" if kind == "own" else "legendary" if kind == "public" else "mythic"))
    width, height = 360, 560 if kind == "own" else 500
    nickname = {"own": "Serap Aydın", "public": "Zeynep Kurt", "preview": "Emre Şahin"}[kind]
    level = tier["sample_level"]
    chip = ("Sv " if locale == "tr" else "Lv ") + str(level)
    prestige = tier["tr"] if locale == "tr" else tier["en"]
    verified = "Doğrulanmış hesap" if locale == "tr" else "Verified account"
    showcase = "Rozet vitrini" if locale == "tr" else "Badge showcase"
    empty = "Vitrinde henüz rozet yok." if locale == "tr" else "No badges in the showcase yet."
    xp = f"Sonraki seviyeye {OWN_REMAINING} XP" if locale == "tr" else f"{OWN_REMAINING} XP to next level"
    preview_label = "Önizle" if locale == "tr" else "Preview"
    caption = {"own": "Own profile", "public": "Public profile", "preview": "Public preview"}[kind]
    if locale == "tr":
        caption = {"own": "Kendi profil", "public": "Herkese açık profil", "preview": "Herkese açık önizleme"}[kind]

    cx = width / 2 - 14
    frame_y = 56
    parts = [
        f'<rect width="{width}" height="{height}" fill="{theme["bg"]}"/>',
        f'<g fill="{theme["muted"]}">{text_paths(caption.upper(), 11, width / 2, 28, 700, "middle")}</g>',
        avatar(cx, frame_y + 60, 52),
        paint_frame_at(tier, "profile", False, cx - 60, frame_y),
        paint_glyph_at(tier, cx + 60 + 6, frame_y + (120 - 22) / 2, 22, dark),
    ]
    y = frame_y + 120 + 28
    parts.append(f'<g fill="{theme["text"]}">{text_paths(nickname, 22, width / 2, y, 700, "middle")}</g>')
    y += 14
    chip_body, chip_w = level_chip(theme, chip, width / 2 - 30, y)
    # recenter chip
    chip_body, chip_w = level_chip(theme, chip, (width - chip_w) / 2, y)
    parts.append(chip_body)
    y += 36
    parts.append(f'<g fill="{theme["secondary"]}">{text_paths(prestige, 14, width / 2, y, 700, "middle")}</g>')
    y += 16
    if kind == "own":
        bar_w = 280
        bar_x = (width - bar_w) / 2
        parts.append(f'<rect x="{bar_x}" y="{y}" width="{bar_w}" height="8" rx="4" fill="{theme["track"]}"/>')
        parts.append(
            f'<rect x="{bar_x}" y="{y}" width="{bar_w * OWN_INTO / OWN_COST:.2f}" height="8" rx="4" fill="{theme["accent"]}"/>'
        )
        y += 26
        parts.append(f'<g fill="{theme["secondary"]}">{text_paths(xp, 13, width / 2, y, 400, "middle")}</g>')
        y += 18
    parts.append(f'<g fill="{theme["success"]}">{icon_paths(VERIFIED_USER_ROUNDED, 16, width / 2 - 78, y)}</g>')
    parts.append(f'<g fill="{theme["secondary"]}">{text_paths(verified, 13, width / 2 - 56, y, 400)}</g>')
    y += 18
    if kind == "own":
        btn_w, btn_h = 300, 48
        btn_x = (width - btn_w) / 2
        parts.append(
            f'<rect x="{btn_x}" y="{y}" width="{btn_w}" height="{btn_h}" rx="12" fill="none" stroke="{theme["accent"]}" stroke-width="1.4"/>'
        )
        parts.append(f'<g fill="{theme["accent"]}">{icon_paths(VISIBILITY_OUTLINED, 18, btn_x + 96, y + 32)}</g>')
        parts.append(
            f'<g fill="{theme["accent"]}">{text_paths(preview_label, 14, btn_x + 124, y + 30, 500)}</g>'
        )
        y += 64
    card_x, card_w = 24, width - 48
    parts.append(
        f'<rect x="{card_x}" y="{y}" width="{card_w}" height="92" rx="22" fill="{theme["card"]}" stroke="{theme["card_border"]}"/>'
    )
    parts.append(f'<g fill="{theme["text"]}">{text_paths(showcase, 16, width / 2, y + 32, 700, "middle")}</g>')
    parts.append(f'<g fill="{theme["secondary"]}">{text_paths(empty, 13, width / 2, y + 62, 400, "middle")}</g>')
    return wrap_svg(width, height, "\n".join(parts), caption)


def leaderboard_mock(dark: bool, locale: str, reduced: bool) -> str:
    """Actual _RankRow geometry. Glyph uses the existing 12 px gap and 2 px of outer ring.

    Row box: horizontal padding 12, vertical padding 10, rank circle 44,
    gap 8, avatar 36, gap 12, name column, score at the end.
    Inner height is the 44 px rank circle. Glyph does not increase it.
    Tie: two rows share rank 4 and the same score. No invented tie badge.
    """
    theme = themed(dark)
    width = 390
    row_h = 64  # 10 + 44 + 10
    gap = 8
    height = 36 + 5 * (row_h + gap) + 28
    rows = [
        ("gold", 1, "Elif Arslan", False, 12000, False),
        ("diamond", 2, "Can Öztürk", True, 10630, False),
        ("legendary", 3, "Zeynep Kurt", False, 9260, False),
        ("immortal", 4, "Selin Acar", False, 7890, False),
        ("infinity", 4, "Gökhan Aydın", False, 7890, True),
    ]
    title = "Leaderboard · compact 28/36" if locale == "en" else "Sıralama · compact 28/36"
    note = "Row height unchanged. Tie = shared rank and score." if locale == "en" else "Satır yüksekliği aynı. Beraberlik = aynı sıra ve skor."
    parts = [
        f'<rect width="{width}" height="{height}" fill="{theme["bg"]}"/>',
        f'<g fill="{theme["text"]}">{text_paths(title, 14, 16, 24, 700)}</g>',
        f'<g fill="{theme["muted"]}">{text_paths(note, 10, 16, 40, 400)}</g>',
    ]
    # The note collides with the first row if height starts at 36. Push rows down.
    top = 52
    parts = [
        f'<rect width="{width}" height="{height + 16}" fill="{theme["bg"]}"/>',
        f'<g fill="{theme["text"]}">{text_paths(title, 14, 16, 22, 700)}</g>',
        f'<g fill="{theme["muted"]}">{text_paths(note, 10, 16, 38, 400)}</g>',
    ]
    you = "Sen" if locale == "tr" else "You"
    on_time = "Zamanında" if locale == "tr" else "On-Time"
    for i, (tid, rank, name, ontime, score, is_self) in enumerate(rows):
        tier = next(t for t in TIERS if t["id"] == tid)
        y = top + i * (row_h + gap)
        fill = theme["self_fill"] if is_self else theme["card"]
        border = theme["self_border"] if is_self else theme["card_border"]
        parts.append(
            f'<rect x="0" y="{y}" width="{width}" height="{row_h}" rx="16" fill="{fill}" stroke="{border}"/>'
        )
        medal = {1: theme["medal1"], 2: theme["medal2"], 3: theme["medal3"]}.get(rank, theme["card_border"])
        medal_fill = theme["chip"]
        parts.append(
            f'<circle cx="34" cy="{y + 32}" r="22" fill="{medal_fill}" stroke="{medal}" stroke-width="1.4"/>'
        )
        parts.append(
            f'<g fill="{theme["text"]}">{text_paths(str(rank), 16, 34, y + 38, 700, "middle")}</g>'
        )
        ax, ay = 76, y + 14  # 12 pad + 44 rank + 8 gap = 64, avatar vertically centered: (64-36)/2 + pad = 14 from card top... 
        # card padding is inside the rect. Rank circle is centered in the 44 content box.
        # Content top = y+10. Rank circle center = y+10+22 = y+32. Left of circle = 12, center = 12+22 = 34. OK.
        # Avatar left = 12+44+8 = 64. I used 76. Fix.
        ax = 64
        ay = y + 10 + (44 - 36) / 2
        parts.append(avatar(ax + 18, ay + 18, 14, hair=["#4A3428", "#2C2418", "#5A3A28", "#3A2A22", "#243040"][i]))
        parts.append(paint_frame_at(tier, "compact", reduced, ax, ay))
        # Glyph: 14 px, left edge overlaps outer ring by 2 px, right edge ends where the name begins.
        parts.append(paint_glyph_at(tier, ax + 36 - 2, ay + (36 - 14) / 2, 14, dark))
        name_x = ax + 36 + 12
        shown = you if is_self else name
        parts.append(f'<g fill="{theme["text"]}">{text_paths(shown, 16, name_x, ay + 16, 700)}</g>')
        if ontime:
            parts.append(f'<g fill="{theme["success"]}">{text_paths(on_time, 12, name_x, ay + 32, 400)}</g>')
        score_text = f"{score:,}".replace(",", ".")
        # Production groupedScore uses locale grouping. TR uses dot. EN uses comma.
        score_text = f"{score:,}" if locale == "en" else f"{score:,}".replace(",", ".")
        parts.append(
            f'<g fill="{theme["score"]}">{text_paths(score_text, 18, width - 12, ay + 22, 700, "end")}</g>'
        )
    return wrap_svg(width, height + 16, "\n".join(parts), "leaderboard")


def glyph_sheet(dark: bool) -> str:
    theme = themed(dark)
    width, height = 920, 280
    parts = [f'<rect width="{width}" height="{height}" fill="{theme["bg"]}"/>']
    parts.append(
        f'<g fill="{theme["text"]}">{text_paths("Prestige glyphs · 22 px profile / 14 px compact · transparent masters", 14, 24, 28, 700)}</g>'
    )
    for i, tier in enumerate(TIERS):
        x = 24 + (i % 5) * 180
        y = 48 + (i // 5) * 110
        parts.append(f'<rect x="{x}" y="{y}" width="36" height="36" fill="none"/>')
        parts.append(paint_glyph_at(tier, x, y, 22, dark))
        parts.append(paint_glyph_at(tier, x, y + 40, 14, dark))
        parts.append(f'<g fill="{theme["text"]}">{text_paths(tier["en"], 12, x + 44, y + 16, 700)}</g>')
        parts.append(f'<g fill="{theme["secondary"]}">{text_paths(tier["tr"], 11, x + 44, y + 32, 400)}</g>')
        parts.append(f'<g fill="{theme["muted"]}">{text_paths(tier["glyph"], 10, x + 44, y + 52, 400)}</g>')
    return wrap_svg(width, height, "\n".join(parts), "glyphs")


def write_svg(path: Path, svg: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(svg, encoding="utf-8")


def rasterize(svg: str, path: Path, width_px: int) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    cairosvg.svg2png(bytestring=svg.encode("utf-8"), write_to=str(path), output_width=width_px)


def logical_width(svg: str) -> float:
    # width="123" or width="123.00"
    start = svg.index('width="') + 7
    end = svg.index('"', start)
    return float(svg[end and start : end])


def aperture_clear(path: Path, kind: str) -> tuple[bool, int]:
    box = layout_box(kind)
    image = Image.open(path).convert("RGBA")
    scale = image.width / box["size"]
    cx = box["cx"] * scale
    cy = box["cy"] * scale
    limit = (box["photo"] - 1.0) * scale
    pixels = image.load()
    dirty = 0
    r2 = limit * limit
    for y in range(image.height):
        dy = y + 0.5 - cy
        for x in range(image.width):
            dx = x + 0.5 - cx
            if dx * dx + dy * dy <= r2 and pixels[x, y][3] != 0:
                dirty += 1
    return dirty == 0, dirty


def crop_baselines() -> None:
    """Equal-size comparison. Crops come from the existing UAT PNGs, not a redraw."""
    base = ROOT.parent / "uat-10945"
    production = Image.open(base / "production_frame_contact_sheet_dark.png").convert("RGBA")
    premium = Image.open(base / "PREMIUM_CANDIDATE_CONTACT.png").convert("RGBA")
    # Measured 2026-12-07 on those exact files.
    prod_x = [73.5 + i * 136 for i in range(8)] + [73.5, 209.5]
    prod_profile = [(x, 201.5 if i < 8 else 427.5) for i, x in enumerate(prod_x)]
    prod_compact = [(x, 288 if i < 8 else 514) for i, x in enumerate(prod_x)]
    prem_x = [114.5 + i * 134 for i in range(6)] + [114.5 + i * 134 for i in range(4)]
    prem_profile = [(x, 168 if i < 6 else 360) for i, x in enumerate(prem_x)]
    prem_compact = [(x, 252 if i < 6 else 445) for i, x in enumerate(prem_x)]

    def take(image: Image.Image, cx: float, cy: float, size: int) -> Image.Image:
        left = int(round(cx - size / 2))
        top = int(round(cy - size / 2))
        crop = image.crop((left, top, left + size, top + size))
        if crop.size != (size, size):
            padded = Image.new("RGBA", (size, size), (7, 11, 20, 255))
            padded.paste(crop, (0, 0))
            return padded
        return crop

    out = ROOT / "png" / "compare" / "crops"
    out.mkdir(parents=True, exist_ok=True)
    order = [t["id"] for t in TIERS]
    sources = {
        "profile": (120, prod_profile, prem_profile),
        "compact": (36, prod_compact, prem_compact),
    }
    for kind, (size, prod_pts, prem_pts) in sources.items():
        for i, tid in enumerate(order):
            take(production, *prod_pts[i], size).save(out / f"production-{kind}-{tid}.png")
            take(premium, *prem_pts[i], size).save(out / f"premium-{kind}-{tid}.png")

    from PIL import ImageDraw, ImageFont
    import io

    def punch_photo(image: Image.Image, kind: str) -> Image.Image:
        """Drop the photo disk so a shared avatar can sit under the ring."""
        box = layout_box(kind)
        punched = image.convert("RGBA").copy()
        scale = punched.width / box["size"]
        cx = box["cx"] * scale
        cy = box["cy"] * scale
        limit = box["photo"] * scale
        pixels = punched.load()
        r2 = limit * limit
        for y in range(punched.height):
            dy = y + 0.5 - cy
            for x in range(punched.width):
                dx = x + 0.5 - cx
                if dx * dx + dy * dy <= r2:
                    pixels[x, y] = (0, 0, 0, 0)
        return punched

    def shared_avatar(kind: str, size: int) -> Image.Image:
        box = layout_box(kind)
        svg = wrap_svg(
            box["size"],
            box["size"],
            avatar(box["cx"], box["cy"], box["photo"]),
            "shared avatar",
        )
        png = cairosvg.svg2png(bytestring=svg.encode("utf-8"), output_width=size)
        return Image.open(io.BytesIO(png)).convert("RGBA")

    def compose(ring: Image.Image, face: Image.Image) -> Image.Image:
        canvas = Image.new("RGBA", ring.size, (7, 11, 20, 255))
        canvas.alpha_composite(face)
        canvas.alpha_composite(ring)
        return canvas

    bold = ImageFont.truetype(FONTS / "Roboto-Bold.ttf", 15)
    regular = ImageFont.truetype(FONTS / "Roboto-Regular.ttf", 12)
    small = ImageFont.truetype(FONTS / "Roboto-Medium.ttf", 11)
    mismatches = []
    for kind, size in (("profile", 120), ("compact", 36)):
        box = layout_box(kind)
        face = shared_avatar(kind, size)
        for tier in TIERS:
            svg = wrap_svg(
                box["size"],
                box["size"],
                paint_frame_at(tier, kind, False, 0, 0),
                tier["id"],
            )
            png = cairosvg.svg2png(bytestring=svg.encode("utf-8"), output_width=size)
            ring = punch_photo(Image.open(io.BytesIO(png)), kind)
            compose(ring, face).save(out / f"pzd65-{kind}-{tier['id']}.png")
        for key in ("production", "premium"):
            for tid in order:
                src = Image.open(out / f"{key}-{kind}-{tid}.png")
                compose(punch_photo(src, kind), face).save(out / f"{key}-{kind}-{tid}.png")
        # The face is the only interior. Sample inside the photo, clear of the ring.
        probes = [
            (size // 2, size // 2),
            (int(box["cx"] + box["photo"] * 0.4), int(box["cy"])),
            (int(box["cx"]), int(box["cy"] - box["photo"] * 0.35)),
        ]
        for tid in order:
            colors = []
            for key in ("production", "premium", "pzd65"):
                cell = Image.open(out / f"{key}-{kind}-{tid}.png").convert("RGBA")
                if cell.size != (size, size):
                    mismatches.append(f"{key} {kind} {tid} size {cell.size}")
                colors.append(tuple(cell.getpixel(p)[:3] for p in probes))
            if len(set(colors)) != 1:
                mismatches.append(f"avatar mismatch {kind} {tid} {colors}")
        cell = size + 18
        label_w = 168
        width = label_w + 10 * cell + 8
        row_h = size + 22
        height = 48 + 3 * row_h
        sheet = Image.new("RGBA", (width, height), (7, 11, 20, 255))
        draw = ImageDraw.Draw(sheet)
        draw.text((10, 6), "Same avatar, crop, background and scale", font=bold, fill=(242, 246, 255, 255))
        draw.text((10, 26), f"{kind} · each cell is exactly {size}×{size} px · frame is the only variable", font=regular, fill=(168, 182, 212, 255))
        for row, label in enumerate(("Production", "Rejected premium", "PZD-65")):
            y = 48 + row * row_h
            draw.text((8, y + max(0, size / 2 - 8)), label, font=regular, fill=(168, 182, 212, 255))
            key = ("production", "premium", "pzd65")[row]
            for i, tid in enumerate(order):
                cell_img = Image.open(out / f"{key}-{kind}-{tid}.png").convert("RGBA")
                x = label_w + i * cell
                sheet.alpha_composite(cell_img, (x, y))
                if row == 2:
                    draw.text((x, y + size + 1), tid, font=small, fill=(168, 182, 212, 255))
        dest = ROOT / "png" / "sheets" / "dpr1" / f"compare-{kind}-dark.png"
        dest.parent.mkdir(parents=True, exist_ok=True)
        sheet.save(dest)
    if mismatches:
        print("COMPARISON FAILURES")
        print("\n".join(mismatches))
        sys.exit(1)


def median_glyph_contrast(path: Path, background: str) -> tuple[float, int, str]:
    """Contrast of the painted core, not the antialiased fringe."""
    glyph = Image.open(path).convert("RGBA")
    plate = Image.new("RGBA", glyph.size, background)
    plate.alpha_composite(glyph)
    source = glyph.load()
    painted = plate.load()
    solid: list[float] = []
    visible: list[float] = []
    for y in range(glyph.height):
        for x in range(glyph.width):
            alpha = source[x, y][3]
            if alpha < 128:
                continue
            red, green, blue, _alpha = painted[x, y]
            ratio = contrast_ratio(f"#{red:02X}{green:02X}{blue:02X}", background)
            visible.append(ratio)
            if alpha >= 200:
                solid.append(ratio)
    if len(solid) >= 8:
        solid.sort()
        return solid[len(solid) // 2], len(solid), "core"
    if not visible:
        return 0.0, 0, "empty"
    visible.sort()
    index = min(len(visible) - 1, int(len(visible) * 0.9))
    return visible[index], len(visible), "p90"


def build() -> None:
    svg_root = ROOT / "svg"
    for tier in TIERS:
        for kind in ("profile", "compact"):
            for reduced, folder in ((False, kind), (True, f"{kind}-reduced")):
                svg = frame_svg(tier, kind, reduced)
                write_svg(svg_root / "frames" / folder / f"{tier['id']}.svg", svg)
                box = layout_box(kind)
                for dpr in (1, 2, 3):
                    folder_name = folder if not reduced else f"{kind}-reduced"
                    rasterize(
                        svg,
                        ROOT / "png" / f"dpr{dpr}" / folder_name / f"{tier['id']}.png",
                        int(box["size"] * dpr),
                    )
        for dark, folder_name in ((True, "glyphs"), (False, "glyphs-light")):
            svg = glyph_svg(tier, dark)
            write_svg(svg_root / folder_name / f"{tier['id']}.svg", svg)
            for dpr in (1, 2, 3):
                rasterize(svg, ROOT / "png" / f"dpr{dpr}" / folder_name / f"{tier['id']}.png", 24 * dpr)
                rasterize(
                    svg,
                    ROOT / "png" / f"dpr{dpr}" / f"{folder_name}-14" / f"{tier['id']}.png",
                    14 * dpr,
                )
                rasterize(
                    svg,
                    ROOT / "png" / f"dpr{dpr}" / f"{folder_name}-22" / f"{tier['id']}.png",
                    22 * dpr,
                )

    sheets = {
        "contact-profile-dark-en": contact_sheet("profile", True, False, "en"),
        "contact-profile-dark-tr": contact_sheet("profile", True, False, "tr"),
        "contact-profile-light-en": contact_sheet("profile", False, False, "en"),
        "contact-profile-light-tr": contact_sheet("profile", False, False, "tr"),
        "contact-profile-reduced-dark-en": contact_sheet("profile", True, True, "en"),
        "contact-compact-dark-en": contact_sheet("compact", True, False, "en"),
        "contact-compact-dark-tr": contact_sheet("compact", True, False, "tr"),
        "contact-compact-light-en": contact_sheet("compact", False, False, "en"),
        "contact-compact-light-tr": contact_sheet("compact", False, False, "tr"),
        "contact-compact-reduced-dark-en": contact_sheet("compact", True, True, "en"),
        "glyphs-dark": glyph_sheet(True),
        "glyphs-light": glyph_sheet(False),
        "profile-own-dark-en": profile_mock("own", True, "en"),
        "profile-own-dark-tr": profile_mock("own", True, "tr"),
        "profile-own-light-en": profile_mock("own", False, "en"),
        "profile-public-dark-en": profile_mock("public", True, "en"),
        "profile-public-dark-tr": profile_mock("public", True, "tr"),
        "profile-public-light-en": profile_mock("public", False, "en"),
        "profile-preview-dark-en": profile_mock("preview", True, "en"),
        "profile-preview-dark-tr": profile_mock("preview", True, "tr"),
        "profile-preview-light-tr": profile_mock("preview", False, "tr"),
        "leaderboard-dark-en": leaderboard_mock(True, "en", False),
        "leaderboard-dark-tr": leaderboard_mock(True, "tr", False),
        "leaderboard-light-en": leaderboard_mock(False, "en", False),
        "leaderboard-reduced-dark-en": leaderboard_mock(True, "en", True),
    }
    report = ["# PZD-65 render dimensions", "", "Measured after rasterization. Logical size is the SVG width.", ""]
    for name, svg in sheets.items():
        write_svg(svg_root / "sheets" / f"{name}.svg", svg)
        width = logical_width(svg)
        for dpr in (1, 2, 3):
            dest = ROOT / "png" / "sheets" / f"dpr{dpr}" / f"{name}.png"
            rasterize(svg, dest, int(round(width * dpr)))
            image = Image.open(dest)
            report.append(f"- `{dest.relative_to(ROOT)}` {image.width}×{image.height} px ({dpr}× of {width:.0f} logical)")

    report.append("")
    report.append("## Frame files and aperture")
    failures = []
    for kind in ("profile", "compact"):
        for tier in TIERS:
            for dpr in (1, 2, 3):
                path = ROOT / "png" / f"dpr{dpr}" / kind / f"{tier['id']}.png"
                image = Image.open(path)
                expected = int(layout_box(kind)["size"] * dpr)
                ok_size = image.width == expected and image.height == expected
                clear, dirty = aperture_clear(path, kind)
                status = "PASS" if ok_size and clear else "FAIL"
                if status != "PASS":
                    failures.append(f"{path.name} {kind} {dpr}x size={image.size} dirty={dirty}")
                if dpr == 1:
                    report.append(
                        f"- {kind} {tier['id']} 1× {image.size[0]}×{image.size[1]} aperture {'clear' if clear else 'DIRTY ' + str(dirty)}"
                    )
    report.append("")
    report.append("## Glyph contrast")
    report.append("")
    report.append(
        "WCAG relative luminance. Informative ink must be at least 3:1. "
        "Light background is Studio `#F3F5F8`. Dark background is `#070B14`. "
        "Light palette colors are all required to clear 3:1 against `#F3F5F8`. "
        "Raster rows use the median of pixels with alpha ≥ 200 (the painted core). "
        "A thin 1× stroke with no solid core uses the 90th percentile of visible pixels instead, "
        "so antialiased fringe does not decide the result."
    )
    report.append("")
    contrast_failures = []
    for tier in TIERS:
        for dark, bg, folder_name in ((True, DARK_BG, "glyphs"), (False, LIGHT_BG, "glyphs-light")):
            ink = glyph_ink(tier, dark)
            for name, color in ink.items():
                ratio = contrast_ratio(color, bg)
                mark = "PASS" if ratio >= 3 else "FAIL"
                # Light glyphs have no dark recess: every authored ink must clear 3:1.
                # Dark glyphs keep a dark recess; only the raster core is binding there.
                if not dark and ratio < 3:
                    contrast_failures.append(f"palette {folder_name} {tier['id']} {name} {color} {ratio:.2f}")
                if not dark:
                    report.append(
                        f"- palette {folder_name} {tier['id']} {name} `{color}` vs `{bg}` {ratio:.2f}:1 {mark}"
                    )
            for logical in (14, 22):
                for dpr in (1, 2, 3):
                    path = ROOT / "png" / f"dpr{dpr}" / f"{folder_name}-{logical}" / f"{tier['id']}.png"
                    ratio, count, kind = median_glyph_contrast(path, bg)
                    mark = "PASS" if ratio >= 3 else "FAIL"
                    if ratio < 3:
                        contrast_failures.append(
                            f"raster {folder_name} {tier['id']} {logical}px {dpr}x {ratio:.2f} {kind} n={count}"
                        )
                    if (not dark) or dpr == 3:
                        report.append(
                            f"- raster {folder_name} {tier['id']} {logical}px @{dpr}× {kind} {ratio:.2f}:1 "
                            f"(n={count}) {mark}"
                        )
    (ROOT / "DIMENSIONS.md").write_text("\n".join(report) + "\n", encoding="utf-8")
    if failures or contrast_failures:
        print("VALIDATION FAILURES")
        print("\n".join(failures + contrast_failures))
        sys.exit(1)
    crop_baselines()
    print("rendered", len(list((ROOT / "png").rglob("*.png"))), "pngs")


if __name__ == "__main__":
    # The thin-ring builder remains available as build(). It is the withdrawn candidate.
    import explore_directions

    explore_directions.build(quick="--quick" in sys.argv)
