#!/usr/bin/env python3
"""PZD-65 design exploration — three separate directions.

Not a production painter. Not wired into ProfileFrame or Level Frame Studio.

The withdrawn candidate was a thin circular metal band. These three directions
do not share a silhouette. They are rendered at the same photo aperture, the
same avatar, and the same 120 / 36 component box so the owner can compare them.

Proposed wells (exploration only, production Option A is unchanged):
  profile component 120, photo diameter 68 (r=34)
  compact component 36, photo diameter 20 (r=10)
"""

from __future__ import annotations

import io
import sys
from pathlib import Path

import cairosvg
from PIL import Image, ImageDraw, ImageFont

import render_pzd65 as base

ROOT = Path(__file__).resolve().parent
OUT = ROOT / "explore"
PHOTO = {"profile": 34.0, "compact": 10.0}
DIRECTIONS = (
    ("a", "A  Mechanical"),
    ("b", "B  Heraldic"),
    ("c", "C  Artifact"),
)


def box_for(kind: str) -> dict:
    size = 120.0 if kind == "profile" else 36.0
    return dict(kind=kind, size=size, photo=PHOTO[kind], cx=size / 2, cy=size / 2)


def hole(cx: float, cy: float, r: float) -> str:
    return (
        f"M {cx - r:.2f},{cy:.2f} "
        f"A {r:.2f},{r:.2f} 0 1 1 {cx + r:.2f},{cy:.2f} "
        f"A {r:.2f},{r:.2f} 0 1 1 {cx - r:.2f},{cy:.2f} Z"
    )


def poly(cx: float, cy: float, r: float, n: int, rotate: float) -> str:
    pts = [base.polar(cx, cy, r, rotate + 360 * i / n) for i in range(n)]
    return "M " + " L ".join(f"{x:.2f},{y:.2f}" for x, y in pts) + " Z"


def zigzag(cx: float, cy: float, r_out: float, r_in: float, n: int, rotate: float = 0) -> str:
    pts = []
    for i in range(n):
        pts.append(base.polar(cx, cy, r_out, rotate + 360 * i / n))
        pts.append(base.polar(cx, cy, r_in, rotate + 360 * (i + 0.5) / n))
    return "M " + " L ".join(f"{x:.2f},{y:.2f}" for x, y in pts) + " Z"


def roundrect(x: float, y: float, w: float, h: float, r: float) -> str:
    r = min(r, w / 2, h / 2)
    return (
        f"M {x + r:.2f},{y:.2f} H {x + w - r:.2f} "
        f"A {r:.2f},{r:.2f} 0 0 1 {x + w:.2f},{y + r:.2f} "
        f"V {y + h - r:.2f} A {r:.2f},{r:.2f} 0 0 1 {x + w - r:.2f},{y + h:.2f} "
        f"H {x + r:.2f} A {r:.2f},{r:.2f} 0 0 1 {x:.2f},{y + h - r:.2f} "
        f"V {y + r:.2f} A {r:.2f},{r:.2f} 0 0 1 {x + r:.2f},{y:.2f} Z"
    )


def shield_d(cx: float, top: float, half: float, shoulder: float, point: float) -> str:
    return (
        f"M {cx:.2f},{top:.2f} "
        f"L {cx + half:.2f},{top + 12:.2f} "
        f"L {cx + half:.2f},{shoulder:.2f} "
        f"L {cx:.2f},{point:.2f} "
        f"L {cx - half:.2f},{shoulder:.2f} "
        f"L {cx - half:.2f},{top + 12:.2f} Z"
    )


def house_d(cx: float, top: float, half: float, eave: float, bottom: float) -> str:
    return (
        f"M {cx:.2f},{top:.2f} L {cx + half:.2f},{eave:.2f} "
        f"L {cx + half:.2f},{bottom:.2f} L {cx - half:.2f},{bottom:.2f} "
        f"L {cx - half:.2f},{eave:.2f} Z"
    )


def palette(tier_id: str, dark: bool) -> dict:
    # Dark-theme metals stay bright. Light-theme bodies are the darker metal
    # so the silhouette survives #F3F5F8. Highlights stay highlights.
    table = {
        "neutral": ("#E1E6EC", "#7C868F", "#2E353C", "#C5CCD4", "#3E4652"),
        "bronze": ("#F2C7A4", "#B56A38", "#3A2012", "#E0A36A", "#7A4520"),
        "silver": ("#F7FAFC", "#D5DEE8", "#3A4450", "#EEF3F8", "#3E4854"),
        "gold": ("#FFE3A8", "#E2B34E", "#5C3E10", "#F0D48A", "#7A5414"),
        "platinum": ("#F4F7FA", "#D5DDE6", "#2C3844", "#E7EEF4", "#2E3C4A"),
        "diamond": ("#F7FBFF", "#C5D6E4", "#1A3040", "#E7F3FA", "#243848"),
        "legendary": ("#F3DCA0", "#C9A24A", "#3A2208", "#E6C56A", "#6E5018"),
        "mythic": ("#F0E4F8", "#A07CB8", "#2A1838", "#D4B6E4", "#4A3068"),
        "immortal": ("#F4F6F8", "#C5CCD2", "#2A3036", "#E4C98A", "#4A4030"),
        "infinity": ("#F2F5F8", "#4A545E", "#12161C", "#F7FBFF", "#222830"),
    }
    hi, mid, lo, accent, light_body = table[tier_id]
    body = mid if dark else light_body
    edge = "#14181E"
    if tier_id == "infinity":
        edge = "#F2F6FF" if dark else "#14181E"
    elif tier_id == "diamond" and dark:
        edge = "#E7F3FA"
    return dict(hi=hi, mid=body, lo=lo, accent=accent if dark else light_body, edge=edge, lip="#101418")


class Frame:
    def __init__(self, tier: dict, kind: str, dark: bool, reduced: bool):
        self.tier = tier
        self.kind = kind
        self.dark = dark
        self.reduced = reduced
        self.box = box_for(kind)
        self.cx = self.box["cx"]
        self.cy = self.box["cy"]
        self.photo = self.box["photo"]
        self.compact = kind == "compact"
        self.s = self.box["size"] / 120.0
        self.c = palette(tier["id"], dark)
        self.parts: list[str] = []
        self._n = 0

    def uid(self) -> str:
        self._n += 1
        return f"{self.tier['id'][:3]}{self._n}"

    def metal(self) -> str:
        gid = self.uid()
        c = self.c
        self.parts.append(
            f'<linearGradient id="{gid}" x1="0.12" y1="0.04" x2="0.88" y2="0.96">'
            f'<stop offset="0" stop-color="{c["hi"]}"/>'
            f'<stop offset="0.42" stop-color="{c["mid"]}"/>'
            f'<stop offset="1" stop-color="{c["lo"]}"/></linearGradient>'
        )
        return f"url(#{gid})"

    def filled(self, outer: str, fill: str) -> None:
        self.parts.append(
            f'<path fill="{fill}" fill-rule="evenodd" d="{outer} {hole(self.cx, self.cy, self.photo)}"/>'
        )

    def edge(self, outer: str, width: float | None = None) -> None:
        sw = 1.7 if width is None else width
        if self.compact:
            sw = min(sw, 1.15)
        self.parts.append(
            f'<path d="{outer}" fill="none" stroke="{self.c["edge"]}" stroke-width="{sw:.2f}" stroke-linejoin="round"/>'
        )

    def shadow(self, outer: str) -> None:
        if self.reduced:
            return
        dx, dy = (0.7, 1.0) if self.compact else (1.6, 2.2)
        self.parts.append(
            f'<g transform="translate({dx:.2f},{dy:.2f})" opacity="0.30">'
            f'<path fill="#000" fill-rule="evenodd" d="{outer} {hole(self.cx - dx, self.cy - dy, self.photo)}"/>'
            f"</g>"
        )

    def specular(self) -> None:
        if self.reduced:
            return
        reach = 6 if self.compact else 12
        d = base.annular_sector(self.cx, self.cy, self.photo + reach, self.photo + 1.4, 206, 250)
        self.parts.append(f'<path d="{d}" fill="#FFFFFF" opacity="0.42"/>')

    def lip(self) -> None:
        gap = 1.15 if self.compact else 2.2
        sw = 0.9 if self.compact else 1.6
        self.parts.append(
            f'<circle cx="{self.cx:.2f}" cy="{self.cy:.2f}" r="{self.photo + gap:.2f}" '
            f'fill="none" stroke="{self.c["lip"]}" stroke-width="{sw:.2f}"/>'
        )

    def case(self, r_out: float, fill: str | None = None) -> str:
        outer = hole(self.cx, self.cy, r_out)
        self.shadow(outer)
        self.filled(outer, fill or self.metal())
        self.edge(outer)
        self.lip()
        self.specular()
        return outer

    def ornament_ok(self, x: float, y: float, rad: float) -> bool:
        dx, dy = x - self.cx, y - self.cy
        return (dx * dx + dy * dy) ** 0.5 - rad >= self.photo + 0.8


def bolt(f: Frame, deg: float, rad: float) -> None:
    band = (f.photo + (15 if not f.compact else 4.6)) / 2 + f.photo / 2
    # Sit on the case wall: midway between photo and the neutral outer.
    wall_r = f.photo + (8 if not f.compact else 2.6)
    x, y = base.polar(f.cx, f.cy, wall_r, deg)
    if not f.ornament_ok(x, y, rad):
        return
    f.parts.append(f'<path d="{poly(x, y, rad, 6, deg)}" fill="{f.c["lo"]}"/>')
    f.parts.append(
        f'<path d="M {x - rad * 0.45:.2f},{y:.2f} H {x + rad * 0.45:.2f}" '
        f'stroke="{f.c["hi"]}" stroke-width="{max(0.4, rad * 0.28):.2f}"/>'
    )


def gem(f: Frame, x: float, y: float, r: float, fill: str) -> None:
    if not f.ornament_ok(x, y, r):
        return
    f.parts.append(f'<path d="{poly(x, y, r, 4, 0)}" fill="{fill}" stroke="{f.c["lo"]}" stroke-width="{max(0.4, r * 0.18):.2f}"/>')
    f.parts.append(f'<path d="{poly(x, y, r * 0.38, 4, 0)}" fill="#FFFFFF" opacity="0.85"/>')


def crown(f: Frame, y: float, w: float, h: float) -> None:
    cx = f.cx
    d = (
        f"M {cx - w / 2:.2f},{y + h:.2f} "
        f"L {cx - w / 2:.2f},{y + h * 0.55:.2f} "
        f"L {cx - w * 0.30:.2f},{y:.2f} "
        f"L {cx - w * 0.12:.2f},{y + h * 0.42:.2f} "
        f"L {cx:.2f},{y + h * 0.08:.2f} "
        f"L {cx + w * 0.12:.2f},{y + h * 0.42:.2f} "
        f"L {cx + w * 0.30:.2f},{y:.2f} "
        f"L {cx + w / 2:.2f},{y + h * 0.55:.2f} "
        f"L {cx + w / 2:.2f},{y + h:.2f} Z"
    )
    f.parts.append(f'<path d="{d}" fill="{f.c["accent"]}" stroke="{f.c["lo"]}" stroke-width="{0.6 if f.compact else 1.1}"/>')


def infinity_clasp(f: Frame, cy: float, w: float, h: float, sw: float) -> None:
    cx = f.cx
    d = (
        f"M {cx - w:.2f},{cy:.2f} "
        f"C {cx - w:.2f},{cy - h:.2f} {cx:.2f},{cy - h:.2f} {cx:.2f},{cy:.2f} "
        f"C {cx:.2f},{cy + h:.2f} {cx + w:.2f},{cy + h:.2f} {cx + w:.2f},{cy:.2f} "
        f"C {cx + w:.2f},{cy - h:.2f} {cx:.2f},{cy - h:.2f} {cx:.2f},{cy:.2f} "
        f"C {cx:.2f},{cy + h:.2f} {cx - w:.2f},{cy + h:.2f} {cx - w:.2f},{cy:.2f}"
    )
    f.parts.append(
        f'<path d="{d}" fill="none" stroke="{f.c["hi"]}" stroke-width="{sw:.2f}" stroke-linecap="round"/>'
    )


def paint_a(f: Frame) -> None:
    """Luxury mechanical cases. Silhouette changes with the tier."""
    p = f.photo
    tid = f.tier["id"]
    wall = 5.0 if f.compact else 16.0
    if tid == "neutral":
        f.case(p + wall)
    elif tid == "bronze":
        f.case(p + wall)
        rad = 1.15 if f.compact else 3.3
        for deg in (45, 135, 225, 315):
            bolt(f, deg, rad)
    elif tid == "silver":
        n = 12 if f.compact else 28
        outer = zigzag(f.cx, f.cy, p + wall + (1.2 if f.compact else 3.5), p + wall - (0.6 if f.compact else 2.0), n, 0)
        f.shadow(outer)
        f.filled(outer, f.metal())
        f.edge(outer, 1.1)
        f.lip()
        f.specular()
    elif tid == "gold":
        outer = poly(f.cx, f.cy, p + wall + (0.4 if f.compact else 2), 8, 22.5)
        f.shadow(outer)
        f.filled(outer, f.metal())
        f.edge(outer)
        f.lip()
        f.specular()
        crown(f, 1.2 if f.compact else 3.0, 10 if f.compact else 28, 5.5 if f.compact else 14)
    elif tid == "platinum":
        f.case(p + wall - (0.4 if f.compact else 1.5))
        lug_w = 6 if f.compact else 16
        lug_h = 3.2 if f.compact else 8
        for sign in (-1, 1):
            y = f.cy + sign * (p + wall - (0.2 if f.compact else 1)) - lug_h / 2
            x = f.cx - lug_w / 2
            if sign < 0:
                y = f.cy - (p + wall) - lug_h * 0.15
            else:
                y = f.cy + (p + wall) - lug_h * 0.85
            f.parts.append(
                f'<rect x="{x:.2f}" y="{y:.2f}" width="{lug_w:.2f}" height="{lug_h:.2f}" rx="1" '
                f'fill="{f.c["hi"]}" stroke="{f.c["lo"]}" stroke-width="{0.5 if f.compact else 0.8}"/>'
            )
        gem(f, f.cx, f.cy - (p + wall * 0.55), 1.3 if f.compact else 3.4, "#D5E4EE")
    elif tid == "diamond":
        outer = zigzag(f.cx, f.cy, p + wall + (1.4 if f.compact else 4), p + (3.2 if f.compact else 9), 8, 0)
        f.shadow(outer)
        f.filled(outer, f.metal())
        f.edge(outer, 1.0)
        f.lip()
        if not f.reduced:
            f.parts.append(
                f'<path d="{base.annular_sector(f.cx, f.cy, p + (4 if f.compact else 10), p + 1.6, 250, 290)}" '
                f'fill="#F7FBFF" opacity="0.85"/>'
            )
    elif tid == "legendary":
        f.case(p + (4.2 if f.compact else 12))
        # Crest sits entirely above the photo. A full shield path adds a fixed
        # 12 px shoulder and would cross the compact well.
        bottom = f.cy - p - 1.8
        top = 0.7 if f.compact else 2.0
        half = 4.6 if f.compact else 14
        if bottom - top > (2.4 if f.compact else 8):
            mid = (top + bottom) / 2
            d = (
                f"M {f.cx:.2f},{top:.2f} L {f.cx + half:.2f},{mid:.2f} "
                f"L {f.cx:.2f},{bottom:.2f} L {f.cx - half:.2f},{mid:.2f} Z"
            )
            f.parts.append(f'<path d="{d}" fill="#6E1C32" stroke="#E6C56A" stroke-width="{0.55 if f.compact else 1.15}"/>')
    elif tid == "mythic":
        f.case(p + (4.4 if f.compact else 13))
        wing_r = 3.4 if f.compact else 11
        # Whole wing stays outside the photo, including the cutting circle.
        shift = p + wing_r + (1.6 if f.compact else 4.0)
        for sign in (-1, 1):
            ox = f.cx + sign * shift
            cut = ox - sign * wing_r * 0.35
            f.parts.append(
                f'<path fill="{f.c["accent"]}" fill-rule="evenodd" '
                f'd="{hole(ox, f.cy, wing_r)} {hole(cut, f.cy, wing_r * 0.62)}"/>'
            )
        gem(f, f.cx, f.cy - (p + (2.4 if f.compact else 7.2)), 1.15 if f.compact else 3.2, "#C49AD4")
    elif tid == "immortal":
        # Stepped turbine: one thick case plus eight heavy spokes. Not three hairline rings.
        f.case(p + (3.6 if f.compact else 11))
        n = 6 if f.compact else 8
        sw = 1.5 if f.compact else 4.6
        r0 = p + (3.8 if f.compact else 11)
        r1 = p + (5.6 if f.compact else 20)
        for i in range(n):
            deg = 360 * i / n
            x0, y0 = base.polar(f.cx, f.cy, r0, deg)
            x1, y1 = base.polar(f.cx, f.cy, r1, deg)
            f.parts.append(
                f'<path d="M {x0:.2f},{y0:.2f} L {x1:.2f},{y1:.2f}" stroke="#D4B15E" '
                f'stroke-width="{sw:.2f}" stroke-linecap="square"/>'
            )
    elif tid == "infinity":
        m = 1.2 if f.compact else 5
        outer = roundrect(m, m, f.box["size"] - 2 * m, f.box["size"] - 2 * m, 6 if f.compact else 26)
        f.shadow(outer)
        f.filled(outer, f.metal())
        f.edge(outer, 1.3 if f.compact else 2.0)
        f.lip()
        if not f.reduced:
            f.parts.append(
                f'<path d="{base.annular_sector(f.cx, f.cy, p + (3.5 if f.compact else 9), p + 1.5, 214, 246)}" '
                f'fill="#FFFFFF" opacity="0.8"/>'
            )
        if f.compact:
            infinity_clasp(f, 4.2, 4.2, 1.7, 1.15)
        else:
            infinity_clasp(f, 13.5, 16, 7.2, 3.4)
            infinity_clasp(f, 106.5, 16, 6.4, 3.2)
    else:
        f.case(p + wall)


def paint_b(f: Frame) -> None:
    """Heraldic insignias. The outer shape is the prestige, not a recolored ring."""
    p = f.photo
    tid = f.tier["id"]
    if tid == "neutral":
        f.case(p + (4.2 if f.compact else 11))
        n = 10 if f.compact else 22
        br = 0.85 if f.compact else 2.15
        rr = p + (3.3 if f.compact else 13.5)
        for i in range(n):
            x, y = base.polar(f.cx, f.cy, rr, 360 * i / n)
            if f.ornament_ok(x, y, br):
                f.parts.append(f'<circle cx="{x:.2f}" cy="{y:.2f}" r="{br:.2f}" fill="{f.c["hi"]}" stroke="{f.c["lo"]}" stroke-width="0.4"/>')
    elif tid == "bronze":
        f.case(p + (3.6 if f.compact else 10))
        n = 4 if f.compact else 8
        rad = 0.9 if f.compact else 2.4
        for i in range(n):
            x, y = base.polar(f.cx, f.cy, p + (2.4 if f.compact else 6.5), 360 * i / n + 22)
            if f.ornament_ok(x, y, rad):
                f.parts.append(
                    f'<rect x="{x - rad:.2f}" y="{y - rad:.2f}" width="{rad * 2:.2f}" height="{rad * 2:.2f}" '
                    f'fill="{f.c["lo"]}" stroke="{f.c["hi"]}" stroke-width="0.4"/>'
                )
        bw = 20 if f.compact else 74
        bh = 4.6 if f.compact else 15
        y = f.cy + p + (0.8 if f.compact else 2.4)
        x = f.cx - bw / 2
        if y + bh < f.box["size"] - 0.4:
            f.parts.append(
                f'<path d="M {x:.2f},{y:.2f} L {x + 6 if f.compact else x + 14:.2f},{y + bh:.2f} '
                f'H {x + bw - (6 if f.compact else 14):.2f} L {x + bw:.2f},{y:.2f} Z" '
                f'fill="{f.c["mid"]}" stroke="{f.c["lo"]}" stroke-width="{0.5 if f.compact else 1}"/>'
            )
    elif tid == "silver":
        f.case(p + (3.2 if f.compact else 8))
        angles = (150, 180, 210) if f.compact else (130, 150, 170, 190, 210, 230)
        rr = p + (3.6 if f.compact else 14)
        for sign in (-1, 1):
            for deg in angles:
                x, y = base.polar(f.cx, f.cy, rr, deg if sign < 0 else -deg)
                if not f.ornament_ok(x, y, 2.2):
                    continue
                rot = deg + 90 if sign < 0 else -deg + 90
                rx = 2.4 if f.compact else 6.4
                ry = 1.15 if f.compact else 2.5
                f.parts.append(
                    f'<g transform="translate({x:.2f},{y:.2f}) rotate({rot:.1f})">'
                    f'<ellipse cx="0" cy="0" rx="{rx:.2f}" ry="{ry:.2f}" fill="{f.c["hi"]}" '
                    f'stroke="{f.c["lo"]}" stroke-width="0.45"/>'
                    f"</g>"
                )
    elif tid == "gold":
        if f.compact:
            outer = shield_d(f.cx, 1.0, 15.5, 24, 34.6)
        else:
            outer = shield_d(f.cx, 8, 50, 78, 114)
        f.shadow(outer)
        f.filled(outer, f.metal())
        f.edge(outer, 1.2 if f.compact else 2)
        f.lip()
        f.specular()
    elif tid == "platinum":
        outer = poly(f.cx, f.cy, (16.2 if f.compact else 54), 8, 22.5)
        f.shadow(outer)
        f.filled(outer, f.metal())
        f.edge(outer)
        f.lip()
        f.specular()
        gem(f, f.cx, (2.6 if f.compact else 10), 1.5 if f.compact else 4.2, "#D5E4EE")
    elif tid == "diamond":
        # Crystal hex, not a thin rhombus. A rhombus cannot keep a thick wall
        # around this photo inside the 120 box.
        outer = poly(f.cx, f.cy, (16.4 if f.compact else 56), 6, 30)
        f.shadow(outer)
        f.filled(outer, f.metal())
        inner = poly(f.cx, f.cy, f.photo + (2.4 if f.compact else 7), 6, 30)
        f.parts.append(f'<path d="{inner}" fill="none" stroke="#F7FBFF" stroke-width="{0.6 if f.compact else 1.3}" opacity="0.9"/>')
        f.edge(outer, 1.0)
        f.lip()
    elif tid == "legendary":
        if f.compact:
            # Wider than the well so the shield stroke does not cross the photo.
            outer = shield_d(f.cx, 0.8, 16.2, 26, 35.2)
            crown(f, 0.2, 11, 4.6)
        else:
            outer = shield_d(f.cx, 16, 48, 80, 114)
            crown(f, 1.5, 42, 15)
        f.shadow(outer)
        f.filled(outer, f.metal())
        f.edge(outer, 1.15 if f.compact else 2)
        # Enamel chief stays above the photo.
        band_top = (f.cy - f.photo) - (3.2 if f.compact else 8)
        band_h = 2.0 if f.compact else 5
        if band_top > (4 if f.compact else 14) and band_top + band_h < f.cy - f.photo - 0.8:
            f.parts.append(
                f'<path d="M {f.cx - (7 if f.compact else 20):.2f},{band_top:.2f} '
                f'H {f.cx + (7 if f.compact else 20):.2f} '
                f'L {f.cx + (5 if f.compact else 14):.2f},{band_top + band_h:.2f} '
                f'H {f.cx - (5 if f.compact else 14):.2f} Z" fill="#6E1C32"/>'
            )
        f.lip()
    elif tid == "mythic":
        # Moon lives in the side margin. A moon painted through the photo
        # cannot be punched with evenodd once two circles already cover the well.
        f.case(p + (3.0 if f.compact else 8))
        if f.compact:
            mx, mr, cut_r = 4.2, 2.6, 1.9
        else:
            mx, mr, cut_r = 13, 11, 7.5
        f.parts.append(
            f'<path fill="{f.c["accent"]}" fill-rule="evenodd" '
            f'd="{hole(mx, f.cy, mr)} {hole(mx + mr * 0.45, f.cy, cut_r)}"/>'
        )
        gem(f, mx, f.cy - mr * 0.15, 1.0 if f.compact else 2.8, "#E6D6F2")
    elif tid == "immortal":
        # Jeweled seal. Direction A already uses spokes; these are set stones.
        f.case(p + (3.4 if f.compact else 9))
        n = 6 if f.compact else 10
        rr = p + (4.2 if f.compact else 15)
        gr = 1.05 if f.compact else 3.1
        for i in range(n):
            x, y = base.polar(f.cx, f.cy, rr, -90 + 360 * i / n)
            if f.ornament_ok(x, y, gr):
                f.parts.append(
                    f'<path d="{poly(x, y, gr, 4, 0)}" fill="#F0D48A" stroke="#5C4212" stroke-width="0.45"/>'
                )
    elif tid == "infinity":
        f.case(p + (3.6 if f.compact else 10))
        if f.compact:
            infinity_clasp(f, 4.3, 4.4, 1.6, 1.2)
        else:
            infinity_clasp(f, 12, 18, 6.5, 3.6)
            infinity_clasp(f, 108, 18, 6.0, 3.4)
        if not f.reduced:
            f.parts.append(
                f'<path d="{base.annular_sector(f.cx, f.cy, p + (3 if f.compact else 8), p + 1.6, 210, 242)}" '
                f'fill="#FFFFFF" opacity="0.75"/>'
            )
    else:
        f.case(p + 10)


def paint_c(f: Frame) -> None:
    """Futuristic prestige artifacts. Hard housings, not glowing rings."""
    p = f.photo
    tid = f.tier["id"]
    m = 1.4 if f.compact else 8
    size = f.box["size"]

    def chassis(outer: str, sw: float = 1.6) -> None:
        f.shadow(outer)
        f.filled(outer, f.metal())
        f.edge(outer, sw if not f.compact else min(sw, 1.15))
        f.lip()
        f.specular()

    if tid == "neutral":
        chassis(roundrect(m, m, size - 2 * m, size - 2 * m, 5 if f.compact else 22))
    elif tid == "bronze":
        chassis(roundrect(m + (0.4 if f.compact else 2), m + (0.4 if f.compact else 2), size - 2 * m - (0.8 if f.compact else 4), size - 2 * m - (0.8 if f.compact else 4), 4 if f.compact else 18))
        arm = 5 if f.compact else 16
        t = 1.3 if f.compact else 3.4
        inset = 1.0 if f.compact else 6
        for sx, sy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
            x = f.cx + sx * (size / 2 - inset - t)
            y = f.cy + sy * (size / 2 - inset - t)
            # L bracket opening toward the photo. Keep it in the corner.
            hx = -sx
            hy = -sy
            d = (
                f"M {x:.2f},{y:.2f} H {x + hx * arm:.2f} V {y + hy * t:.2f} "
                f"H {x + hx * t:.2f} V {y + hy * arm:.2f} H {x:.2f} Z"
            )
            f.parts.append(f'<path d="{d}" fill="{f.c["accent"]}" stroke="{f.c["lo"]}" stroke-width="0.4"/>')
    elif tid == "silver":
        chassis(poly(f.cx, f.cy, 16.4 if f.compact else 56, 6, 30))
    elif tid == "gold":
        if f.compact:
            outer = house_d(f.cx, 1.2, 15.5, 10, 34.2)
        else:
            outer = house_d(f.cx, 6, 52, 32, 112)
        chassis(outer, 1.8)
    elif tid == "platinum":
        chassis(poly(f.cx, f.cy, 16.2 if f.compact else 55, 6, 30))
        bw = 14 if f.compact else 44
        bh = 2.6 if f.compact else 7
        y = 1.2 if f.compact else 6
        f.parts.append(
            f'<rect x="{f.cx - bw / 2:.2f}" y="{y:.2f}" width="{bw:.2f}" height="{bh:.2f}" rx="1" '
            f'fill="{f.c["lo"]}" stroke="{f.c["hi"]}" stroke-width="{0.45 if f.compact else 0.8}"/>'
        )
        gem(f, f.cx, y + bh / 2, 1.0 if f.compact else 2.6, "#D5E4EE")
    elif tid == "diamond":
        outer = poly(f.cx, f.cy, 16.5 if f.compact else 56, 6, 30)
        chassis(outer, 1.1)
        # Facet seams, stopped outside the photo.
        for deg in (30, 90, 150, 210, 270, 330):
            x0, y0 = base.polar(f.cx, f.cy, p + 1.8, deg)
            x1, y1 = base.polar(f.cx, f.cy, (15.4 if f.compact else 52), deg)
            f.parts.append(
                f'<path d="M {x0:.2f},{y0:.2f} L {x1:.2f},{y1:.2f}" stroke="#F7FBFF" '
                f'stroke-width="{0.45 if f.compact else 0.9}" opacity="0.85"/>'
            )
    elif tid == "legendary":
        chassis(roundrect(m, m + (2 if f.compact else 8), size - 2 * m, size - 2 * m - (2 if f.compact else 8), 4 if f.compact else 16))
        bw = 16 if f.compact else 56
        bh = 3.4 if f.compact else 10
        f.parts.append(
            f'<path d="M {f.cx - bw / 2:.2f},{1 if f.compact else 4:.2f} '
            f'H {f.cx + bw / 2:.2f} L {f.cx + bw / 2 - (2 if f.compact else 6):.2f},{1 + bh if f.compact else 4 + bh:.2f} '
            f'H {f.cx - bw / 2 + (2 if f.compact else 6):.2f} Z" fill="#6E1C32" stroke="#E6C56A" '
            f'stroke-width="{0.45 if f.compact else 0.9}"/>'
        )
    elif tid == "mythic":
        f.case(p + (3.2 if f.compact else 8))
        # Angular chevron plates in the side margins, outside the photo.
        reach = 1.2 if f.compact else 4
        arm = 6 if f.compact else 18
        thick = 3.2 if f.compact else 10
        for sign in (-1, 1):
            tip_x = f.cx + sign * (p + (2.4 if f.compact else 8))
            # Keep the plate outside the photo: tip is just outside the photo,
            # the body extends away from center.
            outer_x = f.cx + sign * (size / 2 - reach)
            y0 = f.cy - thick
            y1 = f.cy + thick
            d = (
                f"M {tip_x:.2f},{f.cy:.2f} L {outer_x:.2f},{y0:.2f} "
                f"L {outer_x:.2f},{y0 + thick * 0.45:.2f} L {tip_x - sign * arm * 0.25:.2f},{f.cy:.2f} "
                f"L {outer_x:.2f},{y1 - thick * 0.45:.2f} L {outer_x:.2f},{y1:.2f} Z"
            )
            # Only draw if the tip is outside the photo.
            if abs(tip_x - f.cx) >= p + 0.8:
                f.parts.append(f'<path d="{d}" fill="{f.c["accent"]}" stroke="{f.c["lo"]}" stroke-width="0.5"/>')
    elif tid == "immortal":
        spans = ((200, 300), (320, 60), (80, 180)) if not f.compact else ((210, 300), (330, 50), (80, 170))
        radii = ((p + 2.2, p + 4.2), (p + 4.6, p + 6.4)) if f.compact else ((p + 4, p + 8), (p + 10, p + 15), (p + 17, p + 22))
        for r0, r1 in radii:
            for a0, a1 in spans:
                f.parts.append(
                    f'<path d="{base.annular_sector(f.cx, f.cy, r1, r0, a0, a1)}" fill="{f.c["mid"]}"/>'
                )
                f.parts.append(
                    f'<path d="{base.annular_sector(f.cx, f.cy, r0 + (r1 - r0) * 0.35, r0, a0, a1)}" fill="#D4B15E" opacity="0.95"/>'
                )
        f.lip()
    elif tid == "infinity":
        outer = roundrect(1.0 if f.compact else 4, 1.0 if f.compact else 4, size - (2 if f.compact else 8), size - (2 if f.compact else 8), 2.2 if f.compact else 8)
        chassis(outer, 1.4 if f.compact else 2.2)
        if f.compact:
            infinity_clasp(f, 4.2, 4.6, 1.6, 1.25)
        else:
            infinity_clasp(f, 14, 20, 7.4, 4.0)
            infinity_clasp(f, 106, 20, 6.6, 3.6)
        if not f.reduced:
            f.parts.append(
                f'<path d="{base.annular_sector(f.cx, f.cy, p + (3.2 if f.compact else 8), p + 1.5, 212, 248)}" '
                f'fill="#FFFFFF" opacity="0.82"/>'
            )
    else:
        chassis(roundrect(m, m, size - 2 * m, size - 2 * m, 16))


PAINT = {"a": paint_a, "b": paint_b, "c": paint_c}


def frame_svg(direction: str, tier: dict, kind: str, dark: bool, reduced: bool) -> str:
    f = Frame(tier, kind, dark, reduced)
    PAINT[direction](f)
    label = f"{direction} {tier['en']} {kind}"
    body = "\n".join(f.parts)
    return base.wrap_svg(f.box["size"], f.box["size"], body, label)


def raster(svg: str, path: Path, width: int) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    cairosvg.svg2png(bytestring=svg.encode("utf-8"), write_to=str(path), output_width=width)


def aperture_dirty(path: Path, kind: str) -> int:
    box = box_for(kind)
    image = Image.open(path).convert("RGBA")
    scale = image.width / box["size"]
    limit = (box["photo"] - 1.15) * scale
    cx = box["cx"] * scale
    cy = box["cy"] * scale
    px = image.load()
    dirty = 0
    r2 = limit * limit
    for y in range(image.height):
        dy = y + 0.5 - cy
        for x in range(image.width):
            dx = x + 0.5 - cx
            if dx * dx + dy * dy <= r2 and px[x, y][3] > 16:
                dirty += 1
    return dirty


def max_reach(path: Path, kind: str) -> float:
    """Logical radius of the furthest opaque pixel. Thin rings fail this."""
    box = box_for(kind)
    image = Image.open(path).convert("RGBA")
    scale = image.width / box["size"]
    cx = box["cx"] * scale
    cy = box["cy"] * scale
    px = image.load()
    furthest = 0.0
    for y in range(image.height):
        dy = y + 0.5 - cy
        for x in range(image.width):
            if px[x, y][3] < 200:
                continue
            dx = x + 0.5 - cx
            furthest = max(furthest, (dx * dx + dy * dy) ** 0.5)
    return furthest / scale


def contact(direction: str, kind: str, dark: bool, locale: str, reduced: bool) -> str:
    theme = base.themed(dark)
    box = box_for(kind)
    cell_w = 168 if kind == "profile" else 92
    cell_h = box["size"] + 62
    margin = 24
    width = margin * 2 + 5 * cell_w
    height = 72 + 2 * cell_h
    name = dict(a="Mechanical", b="Heraldic", c="Artifact")[direction]
    title = f"Direction {direction.upper()} · {name} · {kind} · {'light' if not dark else 'dark'} · {'TR' if locale == 'tr' else 'EN'}"
    if reduced:
        title += " · reduced motion"
    parts = [
        f'<rect width="{width}" height="{height}" fill="{theme["bg"]}"/>',
        f'<g fill="{theme["text"]}">{base.text_paths(title, 15, margin, 28, 700)}</g>',
        f'<g fill="{theme["secondary"]}">{base.text_paths("Proposal. Component 120/36. Photo 68/20. Not production.", 11, margin, 48, 400)}</g>',
    ]
    for index, tier in enumerate(base.TIERS):
        col, row = index % 5, index // 5
        x = margin + col * cell_w + (cell_w - box["size"]) / 2
        y = 64 + row * cell_h
        parts.append(base.avatar(x + box["cx"], y + box["cy"], box["photo"]))
        inner = frame_svg(direction, tier, kind, dark, reduced)
        body = inner.split(">", 1)[1].rsplit("</svg>", 1)[0]
        parts.append(f'<g transform="translate({x:.2f},{y:.2f})">{body}</g>')
        label = tier["tr"] if locale == "tr" else tier["en"]
        other = tier["en"] if locale == "tr" else tier["tr"]
        span = f'{tier["min_level"]}+' if tier["max_level"] is None else f'{tier["min_level"]}–{tier["max_level"]}'
        lx = x + box["size"] / 2
        base_y = y + box["size"] + 16
        parts.append(f'<g fill="{theme["text"]}">{base.text_paths(label, 12, lx, base_y, 700, "middle")}</g>')
        parts.append(f'<g fill="{theme["secondary"]}">{base.text_paths(f"{other} · L{span}", 10, lx, base_y + 14, 400, "middle")}</g>')
    return base.wrap_svg(width, height, "\n".join(parts), title)


def direction_board(kind: str, dark: bool) -> str:
    theme = base.themed(dark)
    box = box_for(kind)
    cell = box["size"] + 16
    label_w = 150
    width = label_w + 10 * cell + 12
    height = 56 + 3 * (box["size"] + 28)
    parts = [
        f'<rect width="{width}" height="{height}" fill="{theme["bg"]}"/>',
        f'<g fill="{theme["text"]}">{base.text_paths("Three directions · same avatar, same photo, same box", 15, 16, 24, 700)}</g>',
        f'<g fill="{theme["secondary"]}">{base.text_paths(f"{kind} · photo {int(box['photo'] * 2)} inside {int(box['size'])} · not a thin ring", 11, 16, 42, 400)}</g>',
    ]
    order = [t["id"] for t in base.TIERS]
    for row, (direction, label) in enumerate(DIRECTIONS):
        y = 56 + row * (box["size"] + 28)
        parts.append(f'<g fill="{theme["secondary"]}">{base.text_paths(label, 12, 8, y + box["size"] / 2, 700)}</g>')
        for i, tier in enumerate(base.TIERS):
            x = label_w + i * cell
            parts.append(base.avatar(x + box["cx"], y + box["cy"], box["photo"]))
            inner = frame_svg(direction, tier, kind, dark, False)
            body = inner.split(">", 1)[1].rsplit("</svg>", 1)[0]
            parts.append(f'<g transform="translate({x:.2f},{y:.2f})">{body}</g>')
            if row == 2:
                parts.append(
                    f'<g fill="{theme["muted"]}">{base.text_paths(order[i], 10, x + box["size"] / 2, y + box["size"] + 14, 400, "middle")}</g>'
                )
    return base.wrap_svg(width, height, "\n".join(parts), f"directions {kind}")


def profile_mock(direction: str, kind: str, dark: bool, locale: str) -> str:
    theme = base.themed(dark)
    tier_id = {"own": "platinum", "public": "legendary", "preview": "mythic"}[kind]
    tier = next(t for t in base.TIERS if t["id"] == tier_id)
    width, height = 360, 520 if kind == "own" else 470
    nickname = {"own": "Serap Aydın", "public": "Zeynep Kurt", "preview": "Emre Şahin"}[kind]
    caption = {"own": "Own profile", "public": "Public profile", "preview": "Public preview"}[kind]
    if locale == "tr":
        caption = {"own": "Kendi profil", "public": "Herkese açık profil", "preview": "Herkese açık önizleme"}[kind]
    prestige = tier["tr"] if locale == "tr" else tier["en"]
    chip = ("Sv " if locale == "tr" else "Lv ") + str(tier["sample_level"])
    cx = width / 2
    frame_y = 48
    parts = [
        f'<rect width="{width}" height="{height}" fill="{theme["bg"]}"/>',
        f'<g fill="{theme["muted"]}">{base.text_paths(caption.upper(), 11, cx, 26, 700, "middle")}</g>',
        base.avatar(cx, frame_y + 60, 34),
    ]
    inner = frame_svg(direction, tier, "profile", dark, False)
    body = inner.split(">", 1)[1].rsplit("</svg>", 1)[0]
    parts.append(f'<g transform="translate({cx - 60:.2f},{frame_y:.2f})">{body}</g>')
    y = frame_y + 132
    parts.append(f'<g fill="{theme["text"]}">{base.text_paths(nickname, 22, cx, y, 700, "middle")}</g>')
    y += 28
    parts.append(f'<g fill="{theme["text"]}">{base.text_paths(chip, 12, cx, y, 700, "middle")}</g>')
    y += 22
    parts.append(f'<g fill="{theme["secondary"]}">{base.text_paths(prestige, 14, cx, y, 700, "middle")}</g>')
    y += 20
    if kind == "own":
        parts.append(f'<rect x="40" y="{y}" width="280" height="8" rx="4" fill="{theme["track"]}"/>')
        parts.append(f'<rect x="40" y="{y}" width="126" height="8" rx="4" fill="{theme["accent"]}"/>')
        y += 22
        xp = "Sonraki seviyeye 100 XP" if locale == "tr" else "100 XP to next level"
        parts.append(f'<g fill="{theme["muted"]}">{base.text_paths(xp, 11, cx, y, 400, "middle")}</g>')
        y += 28
    verified = "Doğrulanmış hesap" if locale == "tr" else "Verified account"
    parts.append(f'<g fill="{theme["success"]}">{base.text_paths(verified, 12, cx, y, 400, "middle")}</g>')
    if kind == "own":
        y += 36
        preview = "Önizle" if locale == "tr" else "Preview"
        parts.append(
            f'<rect x="110" y="{y}" width="140" height="36" rx="18" fill="none" stroke="{theme["accent"]}"/>'
        )
        parts.append(f'<g fill="{theme["accent"]}">{base.text_paths(preview, 13, cx, y + 23, 700, "middle")}</g>')
    y += 48
    showcase = "Rozet vitrini" if locale == "tr" else "Badge showcase"
    empty = "Vitrinde henüz rozet yok." if locale == "tr" else "No badges in the showcase yet."
    parts.append(f'<g fill="{theme["text"]}">{base.text_paths(showcase, 13, 28, y, 700)}</g>')
    parts.append(f'<g fill="{theme["muted"]}">{base.text_paths(empty, 11, 28, y + 20, 400)}</g>')
    note = dict(a="Mechanical", b="Heraldic", c="Artifact")[direction]
    parts.append(f'<g fill="{theme["muted"]}">{base.text_paths(f"Direction {direction.upper()} · {note} · proposal", 10, cx, height - 16, 400, "middle")}</g>')
    return base.wrap_svg(width, height, "\n".join(parts), f"{direction} {kind}")


def leaderboard(direction: str, dark: bool, locale: str, reduced: bool) -> str:
    theme = base.themed(dark)
    width = 390
    rows = [
        (1, "Elif Arslan", "gold", 12450, False, False),
        (2, "Can Öztürk", "diamond", 10990, True, False),
        (3, "Zeynep Kurt", "legendary", 9800, False, False),
        (4, "Selin Acar", "immortal", 7890, False, False),
        (4, "Sen" if locale == "tr" else "You", "infinity", 7890, False, True),
    ]
    row_h = 64
    height = 48 + len(rows) * row_h + 16
    title = "Sıralama" if locale == "tr" else "Leaderboard"
    if reduced:
        title += " · reduced"
    parts = [
        f'<rect width="{width}" height="{height}" fill="{theme["bg"]}"/>',
        f'<g fill="{theme["text"]}">{base.text_paths(title, 16, 16, 28, 700)}</g>',
    ]
    on_time = "Zamanında" if locale == "tr" else "On time"
    for i, (rank, name, tid, score, ontime, is_self) in enumerate(rows):
        y = 44 + i * row_h
        if is_self:
            parts.append(
                f'<rect x="8" y="{y + 4}" width="{width - 16}" height="56" rx="8" '
                f'fill="{theme["self_fill"]}" stroke="{theme["self_border"]}"/>'
            )
        medal = {1: theme["medal1"], 2: theme["medal2"], 3: theme["medal3"]}.get(rank, theme["chip"])
        parts.append(f'<circle cx="34" cy="{y + 32}" r="22" fill="{medal}"/>')
        parts.append(f'<g fill="{theme["text"]}">{base.text_paths(str(rank), 16, 34, y + 38, 700, "middle")}</g>')
        ax, ay = 64, y + 14
        tier = next(t for t in base.TIERS if t["id"] == tid)
        parts.append(base.avatar(ax + 18, ay + 18, 10))
        inner = frame_svg(direction, tier, "compact", dark, reduced)
        body = inner.split(">", 1)[1].rsplit("</svg>", 1)[0]
        parts.append(f'<g transform="translate({ax:.2f},{ay:.2f})">{body}</g>')
        nx = ax + 36 + 12
        parts.append(f'<g fill="{theme["text"]}">{base.text_paths(name, 16, nx, ay + 16, 700)}</g>')
        if ontime:
            parts.append(f'<g fill="{theme["success"]}">{base.text_paths(on_time, 12, nx, ay + 32, 400)}</g>')
        score_text = f"{score:,}" if locale == "en" else f"{score:,}".replace(",", ".")
        parts.append(f'<g fill="{theme["score"]}">{base.text_paths(score_text, 18, width - 12, ay + 22, 700, "end")}</g>')
    return base.wrap_svg(width, height, "\n".join(parts), f"leaderboard {direction}")


def logical_width(svg: str) -> float:
    start = svg.index('width="') + 7
    end = svg.index('"', start)
    return float(svg[start:end])


def punch(image: Image.Image, radius: float) -> Image.Image:
    punched = image.convert("RGBA").copy()
    cx = cy = punched.width / 2
    px = punched.load()
    r2 = radius * radius
    for y in range(punched.height):
        dy = y + 0.5 - cy
        for x in range(punched.width):
            dx = x + 0.5 - cx
            if dx * dx + dy * dy <= r2:
                px[x, y] = (0, 0, 0, 0)
    return punched


def shared_face(kind: str, radius: float, size: int) -> Image.Image:
    box = box_for(kind) if False else None
    # The production crop is `size` pixels and its photo radius is `radius`.
    svg = base.wrap_svg(size, size, base.avatar(size / 2, size / 2, radius), "face")
    png = cairosvg.svg2png(bytestring=svg.encode("utf-8"), output_width=size)
    return Image.open(io.BytesIO(png)).convert("RGBA")


def compose(ring: Image.Image, face: Image.Image) -> Image.Image:
    canvas = Image.new("RGBA", ring.size, (7, 11, 20, 255))
    canvas.alpha_composite(face)
    canvas.alpha_composite(ring)
    return canvas


def production_compare(direction: str, kind: str) -> Image.Image:
    """Production and rejected premium keep their real wells. The candidate uses the proposal."""
    base_dir = ROOT.parent / "uat-10945"
    production = Image.open(base_dir / "production_frame_contact_sheet_dark.png").convert("RGBA")
    premium = Image.open(base_dir / "PREMIUM_CANDIDATE_CONTACT.png").convert("RGBA")
    prod_x = [73.5 + i * 136 for i in range(8)] + [73.5, 209.5]
    prem_x = [114.5 + i * 134 for i in range(6)] + [114.5 + i * 134 for i in range(4)]
    if kind == "profile":
        size, prod_r, prem_r = 120, 52, 52
        prod_pts = [(x, 201.5 if i < 8 else 427.5) for i, x in enumerate(prod_x)]
        prem_pts = [(x, 168 if i < 6 else 360) for i, x in enumerate(prem_x)]
    else:
        size, prod_r, prem_r = 36, 14, 14
        prod_pts = [(x, 288 if i < 8 else 514) for i, x in enumerate(prod_x)]
        prem_pts = [(x, 252 if i < 6 else 445) for i, x in enumerate(prem_x)]

    def take(image: Image.Image, cx: float, cy: float) -> Image.Image:
        left = int(round(cx - size / 2))
        top = int(round(cy - size / 2))
        crop = image.crop((left, top, left + size, top + size))
        if crop.size != (size, size):
            padded = Image.new("RGBA", (size, size), (7, 11, 20, 255))
            padded.paste(crop, (0, 0))
            return padded
        return crop

    face_old = shared_face(kind, prod_r, size)
    proposal = box_for(kind)
    face_new = shared_face(kind, proposal["photo"], size)
    font = ImageFont.truetype(base.FONTS / "Roboto-Regular.ttf", 12)
    bold = ImageFont.truetype(base.FONTS / "Roboto-Bold.ttf", 14)
    cell = size + 14
    label_w = 168
    width = label_w + 10 * cell
    height = 64 + 3 * (size + 18)
    sheet = Image.new("RGBA", (width, height), (7, 11, 20, 255))
    draw = ImageDraw.Draw(sheet)
    well = int(proposal["photo"] * 2)
    draw.text((8, 8), f"Production / rejected premium / direction {direction.upper()}", font=bold, fill=(242, 246, 255, 255))
    draw.text((8, 28), f"{kind} · same portrait drawing · wells  {int(prod_r * 2)} / {int(prod_r * 2)} / {well}", font=font, fill=(168, 182, 212, 255))
    draw.text((8, 46), "Aperture change is labeled. It is not a different person.", font=font, fill=(168, 182, 212, 255))
    labels = (
        f"Production {int(prod_r * 2)}",
        f"Rejected {int(prem_r * 2)}",
        f"Dir {direction.upper()} {well}",
    )
    for row, label in enumerate(labels):
        y = 64 + row * (size + 18)
        draw.text((6, y + size / 2 - 8), label, font=font, fill=(168, 182, 212, 255))
        for i, tier in enumerate(base.TIERS):
            x = label_w + i * cell
            if row == 0:
                ring = punch(take(production, *prod_pts[i]), prod_r)
                cell_img = compose(ring, face_old)
            elif row == 1:
                ring = punch(take(premium, *prem_pts[i]), prem_r)
                cell_img = compose(ring, face_old)
            else:
                svg = base.wrap_svg(
                    proposal["size"],
                    proposal["size"],
                    base.avatar(proposal["cx"], proposal["cy"], proposal["photo"]),
                    tier["id"],
                )
                # Frame only, then composite the same way.
                frame = frame_svg(direction, tier, kind, True, False)
                png = cairosvg.svg2png(bytestring=frame.encode("utf-8"), output_width=size)
                ring = Image.open(io.BytesIO(png)).convert("RGBA")
                cell_img = compose(ring, face_new)
            sheet.alpha_composite(cell_img, (x, y))
    return sheet


def detail_sheet() -> Image.Image:
    """Actual 120 frame beside a 2× nearest-neighbor enlargement of the same pixels."""
    ids = ["gold", "legendary", "infinity"]
    tile = 120
    big = 240
    pad = 14
    width = pad + 3 * (tile + big + 28)
    height = pad + 36 + 3 * (big + 24)
    sheet = Image.new("RGBA", (width, height), (7, 11, 20, 255))
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.truetype(base.FONTS / "Roboto-Bold.ttf", 13)
    draw.text((pad, 8), "Close-up · actual 120 and the same pixels enlarged 2×", font=font, fill=(242, 246, 255, 255))
    for col, (direction, label) in enumerate(DIRECTIONS):
        draw.text((pad + col * (tile + big + 28), 26), label, font=font, fill=(168, 182, 212, 255))
        for row, tid in enumerate(ids):
            src = Image.open(OUT / "png" / "dpr1" / direction / "profile" / f"{tid}.png").convert("RGBA")
            face = shared_face("profile", 34, 120)
            cell = compose(src, face)
            x = pad + col * (tile + big + 28)
            y = 48 + row * (big + 16)
            sheet.alpha_composite(cell, (x, y + (big - tile) // 2))
            enlarged = cell.resize((big, big), Image.Resampling.NEAREST)
            sheet.alpha_composite(enlarged, (x + tile + 10, y))
    return sheet


def light_contrast(path: Path) -> float:
    glyph = Image.open(path).convert("RGBA")
    plate = Image.new("RGBA", glyph.size, "#F3F5F8")
    plate.alpha_composite(glyph)
    src = glyph.load()
    painted = plate.load()
    ratios = []
    for y in range(glyph.height):
        for x in range(glyph.width):
            if src[x, y][3] < 200:
                continue
            red, green, blue, _a = painted[x, y]
            ratios.append(base.contrast_ratio(f"#{red:02X}{green:02X}{blue:02X}", "#F3F5F8"))
    if len(ratios) < 20:
        return 0.0
    ratios.sort()
    return ratios[int(len(ratios) * 0.9)]


def build(quick: bool = False) -> None:
    failures: list[str] = []
    report = [
        "# PZD-65 exploration dimensions",
        "",
        "Three directions. Production geometry is not changed.",
        "Profile component 120, proposed photo 68 (r=34).",
        "Compact component 36, proposed photo 20 (r=10).",
        "The previous thin-ring PNGs under `png/` are the withdrawn candidate.",
        "",
    ]
    dprs = (1,) if quick else (1, 2, 3)
    for direction, _label in DIRECTIONS:
        for tier in base.TIERS:
            for kind in ("profile", "compact"):
                for reduced in (False, True):
                    svg = frame_svg(direction, tier, kind, True, reduced)
                    folder = f"{kind}-reduced" if reduced else kind
                    svg_path = OUT / "svg" / direction / folder / f"{tier['id']}.svg"
                    svg_path.parent.mkdir(parents=True, exist_ok=True)
                    svg_path.write_text(svg, encoding="utf-8")
                    use_dprs = (1, 3) if reduced and not quick else dprs
                    if reduced and quick:
                        use_dprs = ()
                    box = box_for(kind)
                    for dpr in use_dprs:
                        dest = OUT / "png" / f"dpr{dpr}" / direction / folder / f"{tier['id']}.png"
                        raster(svg, dest, int(box["size"] * dpr))
                        if not reduced and dpr == 1:
                            dirty = aperture_dirty(dest, kind)
                            reach = max_reach(dest, kind)
                            need = box["photo"] + (4.2 if kind == "compact" else 13.5)
                            if dirty:
                                failures.append(f"aperture {direction} {kind} {tier['id']} dirty={dirty}")
                            if reach < need:
                                failures.append(f"thin {direction} {kind} {tier['id']} reach={reach:.1f} need={need:.1f}")
                            report.append(
                                f"- {direction} {kind} {tier['id']} {int(box['size'])}px photo {int(box['photo'] * 2)} "
                                f"aperture {'clear' if not dirty else 'DIRTY'} reach {reach:.1f}"
                            )
                    if not reduced and not quick:
                        light_svg = frame_svg(direction, tier, kind, False, False)
                        light_path = OUT / "svg" / direction / f"{kind}-light" / f"{tier['id']}.svg"
                        light_path.parent.mkdir(parents=True, exist_ok=True)
                        light_path.write_text(light_svg, encoding="utf-8")
                        light_png = OUT / "png" / "dpr1" / direction / f"{kind}-light" / f"{tier['id']}.png"
                        raster(light_svg, light_png, int(box["size"]))
                        if kind == "profile" and tier["id"] in ("silver", "platinum", "diamond", "infinity"):
                            ratio = light_contrast(light_png)
                            mark = "PASS" if ratio >= 3 else "FAIL"
                            report.append(f"- light edge {direction} {tier['id']} p90 {ratio:.2f}:1 {mark}")
                            if ratio < 3:
                                failures.append(f"contrast {direction} {tier['id']} {ratio:.2f}")

    sheets: list[tuple[str, str]] = []
    if quick:
        sheets.append(("directions-profile-dark", direction_board("profile", True)))
        sheets.append(("directions-compact-dark", direction_board("compact", True)))
    else:
        for kind in ("profile", "compact"):
            for dark in (True, False):
                sheets.append((f"directions-{kind}-{'dark' if dark else 'light'}", direction_board(kind, dark)))
        for direction, _label in DIRECTIONS:
            for kind in ("profile", "compact"):
                for dark in (True, False):
                    for locale in ("en", "tr"):
                        name = f"contact-{direction}-{kind}-{'dark' if dark else 'light'}-{locale}"
                        sheets.append((name, contact(direction, kind, dark, locale, False)))
                sheets.append(
                    (f"contact-{direction}-{kind}-reduced-dark-en", contact(direction, kind, True, "en", True))
                )
            for kind, dark, locale in (
                ("own", True, "en"),
                ("own", True, "tr"),
                ("own", False, "en"),
                ("public", True, "en"),
                ("public", True, "tr"),
                ("public", False, "en"),
                ("preview", True, "en"),
                ("preview", False, "tr"),
            ):
                sheets.append(
                    (f"mock-{direction}-{kind}-{'dark' if dark else 'light'}-{locale}", profile_mock(direction, kind, dark, locale))
                )
            for dark, locale, reduced in ((True, "en", False), (True, "tr", False), (False, "en", False), (True, "en", True)):
                name = f"leaderboard-{direction}-{'dark' if dark else 'light'}-{locale}"
                if reduced:
                    name = f"leaderboard-{direction}-reduced-dark-en"
                sheets.append((name, leaderboard(direction, dark, locale, reduced)))

    for name, svg in sheets:
        svg_path = OUT / "svg" / "sheets" / f"{name}.svg"
        svg_path.parent.mkdir(parents=True, exist_ok=True)
        svg_path.write_text(svg, encoding="utf-8")
        width = logical_width(svg)
        for dpr in ((1,) if quick else (1, 3)):
            dest = OUT / "png" / "sheets" / f"dpr{dpr}" / f"{name}.png"
            raster(svg, dest, int(round(width * dpr)))
            image = Image.open(dest)
            report.append(f"- sheet `{dest.relative_to(ROOT)}` {image.width}×{image.height}")

    if not quick:
        for direction, _label in DIRECTIONS:
            for kind in ("profile", "compact"):
                image = production_compare(direction, kind)
                dest = OUT / "png" / "sheets" / "dpr1" / f"compare-{direction}-{kind}.png"
                dest.parent.mkdir(parents=True, exist_ok=True)
                image.save(dest)
                report.append(f"- compare `{dest.relative_to(ROOT)}` {image.width}×{image.height}")
        detail = detail_sheet()
        dest = OUT / "png" / "sheets" / "dpr1" / "detail-profile.png"
        detail.save(dest)
        report.append(f"- detail `{dest.relative_to(ROOT)}` {detail.width}×{detail.height}")

    text = "\n".join(report) + "\n"
    if failures:
        print("EXPLORATION FAILURES")
        print("\n".join(failures))
        (OUT / "DIMENSIONS.md").write_text(text + "\n## Failures\n" + "\n".join(f"- {f}" for f in failures) + "\n", encoding="utf-8")
        sys.exit(1)
    (OUT / "DIMENSIONS.md").write_text(text, encoding="utf-8")
    # The review document at the package root points at this exploration.
    (ROOT / "DIMENSIONS.md").write_text(
        "# PZD-65 dimensions\n\n"
        "The thin-ring measurement log is withdrawn as a candidate.\n"
        "Current exploration measurements:\n\n"
        + text,
        encoding="utf-8",
    )
    print("exploration ok", "quick" if quick else "full")


if __name__ == "__main__":
    build(quick="--quick" in sys.argv)
