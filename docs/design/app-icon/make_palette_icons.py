"""Uygulama içi renk paletlerine (Lacivert, Antrasit) uygun alternatif simgeleri üretir.

icon-light.svg temel alınır; yalnızca renkler değişir, şekiller aynı kalır. Renkler IlhamColor.swift ile eşleşir.
Çalıştırma: python3 docs/design/app-icon/make_palette_icons.py   (rsvg-convert + Pillow gerekir)
"""
import json
import pathlib
import subprocess
import tempfile

from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[3]
SOURCE = ROOT / "docs/design/app-icon/icon-light.svg"
ASSETS = ROOT / "App/Resources/Assets.xcassets"

# Açık simgedeki renk → paletteki karşılığı.
PALETTES = {
    "Navy": {
        "#FFFFFF\" />\n      <stop offset=\"100%\" stop-color=\"#F4F1EA": "#15263D\" />\n      <stop offset=\"100%\" stop-color=\"#0A1422",
        "#228A7C": "#2B4E80",   # heroGradientStart (navy), zeminden ayrışsın diye bir ton açık
        "#186156": "#1A3253",   # heroGradientEnd (navy)
        "#E2DCD0": "#08111D",   # kemer gölgesi
        "#E8E2D2": "#D4B06A",   # hilal altı: altın vurgu
        "#5CC8B4": "#D4B06A",   # yıldız, parıltı, çerçeve: altın
    },
    "Charcoal": {
        "#FFFFFF\" />\n      <stop offset=\"100%\" stop-color=\"#F4F1EA": "#2A2C31\" />\n      <stop offset=\"100%\" stop-color=\"#17181B",
        "#228A7C": "#3A3D44",
        "#186156": "#1F2024",
        "#E2DCD0": "#0D0E10",
        "#E8E2D2": "#D4B06A",
        "#5CC8B4": "#D4B06A",
    },
}


def render(svg_text, target):
    with tempfile.TemporaryDirectory() as tmp:
        svg = pathlib.Path(tmp) / "icon.svg"
        png = pathlib.Path(tmp) / "icon.png"
        svg.write_text(svg_text)
        subprocess.run(["rsvg-convert", "-w", "1024", "-h", "1024", str(svg), "-o", str(png)], check=True)
        # App Store: simge saydamlık içermemeli.
        Image.open(png).convert("RGB").save(target)


def preview(png, name):
    folder = ASSETS / f"IconPreview-{name}.imageset"
    folder.mkdir(exist_ok=True)
    Image.open(png).convert("RGB").resize((180, 180), Image.LANCZOS).save(folder / f"IconPreview-{name}.png")
    (folder / "Contents.json").write_text(json.dumps(
        {"images": [{"idiom": "universal", "filename": f"IconPreview-{name}.png"}],
         "info": {"author": "xcode", "version": 1}}, indent=2) + "\n")


def main():
    base = SOURCE.read_text()
    preview(ASSETS / "AppIcon.appiconset/AppIcon.png", "Standard")
    for name, mapping in PALETTES.items():
        svg = base
        for old, new in mapping.items():
            assert old in svg, (name, old)
            svg = svg.replace(old, new)
        (SOURCE.parent / f"icon-{name.lower()}.svg").write_text(svg)
        iconset = ASSETS / f"AppIcon-{name}.appiconset"
        iconset.mkdir(exist_ok=True)
        render(svg, iconset / f"AppIcon-{name}.png")
        contents = {"images": [{"idiom": "universal", "platform": "ios", "size": "1024x1024",
                                "filename": f"AppIcon-{name}.png"}],
                    "info": {"author": "xcode", "version": 1}}
        (iconset / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")
        # Ayarlar'daki önizleme için (alternatif simgeler UIImage ile okunamaz).
        preview(iconset / f"AppIcon-{name}.png", name)


if __name__ == "__main__":
    main()
