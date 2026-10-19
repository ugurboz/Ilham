#!/usr/bin/env python3
"""Namaz sekmesi ikonu: uygulamadaki PrayerFigure'ün secde duruşu (erkek), tek renk şablon olarak.

Geometri PrayerFigure.swift ile aynı formüllerle hesaplanır (aynı eklem açıları ve uzunluklar); küçük boyutta
okunsun diye çizgiler biraz kalınlaştırılır, takke ve ayrım çizgisi gibi ince detaylar atılır.
Çıktı: IlhamUI asset kataloğundaki şablon (template) imageset'in SVG'si.

    python3 docs/design/symbols/make_namaz_tab_icon.py
"""
from __future__ import annotations

import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "Packages/IlhamUI/Sources/IlhamUI/Resources/Media.xcassets/namaz.secde.imageset/namaz-secde.svg"

# PrayerPose.secde.vector (erkek): x, y, torso, upper, fore, reach, thigh, shin, neck
X, Y, TORSO, UPPER, FORE, REACH, THIGH, SHIN, NECK = 112, 200, 105, -28.8, -134.9, 1, -16, 106, 60

Point = tuple[float, float]

# Sekme çubuğu görseli doğal boyutunda çizer; ~27 pt yükseklik SF Symbol sekme ikonlarının görsel ağırlığına denk.
POINTS_PER_UNIT = 1 / 3


def up(a: float) -> Point:
    r = math.radians(a)
    return math.sin(r), -math.cos(r)


def down(a: float) -> Point:
    r = math.radians(a)
    return -math.sin(r), math.cos(r)


def add(p: Point, d: Point, length: float) -> Point:
    return p[0] + d[0] * length, p[1] + d[1] * length


def figure() -> dict[str, object]:
    hip = (X, Y)
    td = up(TORSO)
    shoulder_top, shoulder, neck_top = add(hip, td, 64), add(hip, td, 58), add(hip, td, 74)
    head_dir = up(TORSO + NECK)
    head = add(neck_top, head_dir, 15 + NECK * 0.1)
    knee = add(hip, down(THIGH), 52)
    ankle = add(knee, down(THIGH + SHIN), 50)
    elbow = add(shoulder, down(TORSO + UPPER), 34)
    hand = add(elbow, down(TORSO + UPPER + FORE), 48 * REACH)
    shin_dir = down(THIGH + SHIN)
    normal = (-shin_dir[1], shin_dir[0])
    flare = 17 + 8 * max(0.0, shin_dir[1])
    hem = [add(knee, normal, 17), add(ankle, normal, flare), add(ankle, normal, -flare), add(knee, normal, -17)]
    return {
        "hip": hip, "knee": knee, "torso_end": add(hip, td, 46), "shoulder_top": shoulder_top,
        "neck_top": neck_top, "head": head, "shoulder": shoulder, "elbow": elbow, "hand": hand, "hem": hem,
    }


def fmt(p: Point) -> str:
    return f"{p[0]:.2f},{p[1]:.2f}"


def svg() -> str:
    f = figure()
    # Kutu figürün sınırlarına göre (secde yatay bir duruş; ikon yatay dikdörtgen).
    box_x, box_y, width, height = 60.0, 178.0, 156.0, 82.0
    floor_y = 252.0
    hem = " ".join(fmt(p) for p in f["hem"])  # type: ignore[union-attr]
    stroke = 'stroke="#000" stroke-linecap="round" stroke-linejoin="round" fill="none"'
    head = f["head"]  # type: ignore[assignment]
    # Uygulamadaki kol (dirsek geriye) bu boyutta okunmuyor; ikon için secdenin klasik yan görünümü kullanılır:
    # omuzdan inen kol, yere yaslanan önkol ve başın yanında avuç. Uygulamadaki beyaz ayrım çizgisinin karşılığı
    # olarak kol gövdeden boşlukla ayrılır.
    shoulder = f["shoulder"]  # type: ignore[assignment]
    arm_elbow = (shoulder[0] - 10, floor_y - 12)
    arm_hand = (shoulder[0] + 8, floor_y - 9)
    arm = f"{fmt(shoulder)} {fmt(arm_elbow)} {fmt(arm_hand)}"
    defs = (
        f'<clipPath id="ground"><rect x="{box_x}" y="{box_y}" width="{width}" height="{floor_y - 6 - box_y:.2f}"/></clipPath>'
        f'<mask id="arm-gap" maskUnits="userSpaceOnUse" x="{box_x}" y="{box_y}" width="{width}" height="{height}">'
        f'<rect x="{box_x}" y="{box_y}" width="{width}" height="{height}" fill="#fff"/>'
        f'<polyline points="{arm}" stroke="#000" stroke-linecap="round" stroke-linejoin="round" fill="none" stroke-width="23"/>'
        f"</mask>"
    )
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="{box_x} {box_y} {width} {height}" width="{width * POINTS_PER_UNIT:g}" height="{height * POINTS_PER_UNIT:g}">
  <defs>{defs}</defs>
  <g clip-path="url(#ground)">
    <g mask="url(#arm-gap)">
      <polygon points="{hem}" fill="#000"/>
      <polyline points="{fmt(f['hip'])} {fmt(f['knee'])}" {stroke} stroke-width="40"/>
      <polyline points="{fmt(f['hip'])} {fmt(f['torso_end'])}" {stroke} stroke-width="40"/>
      <circle cx="{head[0] - 4:.2f}" cy="{head[1] - 3:.2f}" r="18" fill="#000"/>
    </g>
    <polyline points="{arm}" {stroke} stroke-width="13"/>
  </g>
  <rect x="{box_x + 2}" y="{floor_y - 1}" width="{width - 4}" height="7" rx="3.5" fill="#000"/>
</svg>
"""


def main() -> None:
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(svg())
    print(OUT.relative_to(ROOT))


if __name__ == "__main__":
    main()
