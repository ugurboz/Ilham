"""App Store pazarlama görselleri: Photos/ altındaki ekran görüntülerini başlıklı, uygulama paletli kartlara yerleştirir.

Çıktı: docs/app-store/screenshots/01.png … (1290×2796, iPhone 6.7"/6.9" boyutu).
Çalıştırma: python3 docs/app-store/make_screenshots.py
"""
import pathlib

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC = ROOT / "Photos"
OUT = ROOT / "docs/app-store/screenshots"
W, H = 1290, 2796
TOP, BOTTOM = (0x14, 0x26, 0x3F), (0x0B, 0x15, 0x24)
GOLD, IVORY = (0xD4, 0xB0, 0x6A), (0xF5, 0xF1, 0xE6)

# (dosya, başlık, alt başlık)
SLIDES = [
    ("IMG_9156.PNG", "Vakit yaklaşınca\nhaberin olsun", "Diyanet takvimi referanslı vakitler, geri sayım"),
    ("IMG_9158.PNG", "Kur'an'ı Arapça\nve Türkçe oku", "Diyanet'in metni ve meali, 114 sûre"),
    ("IMG_9159.PNG", "Namazı adım adım\nöğren", "Animasyonlu figür, okunuşlar ve anlamları"),
    ("IMG_9160.PNG", "Kaza namazlarını\nkolayca takip et", "Hesapla, kıldıkça düş, bitiş tarihini gör"),
    ("IMG_9157.PNG", "Günün ayeti\nve hadisi", "Her gün yeni bir ayet ve hadis, favorilerin"),
    ("IMG_9161.PNG", "Ana ekranda\nher an yanında", "Vakit, geri sayım ve günün ayeti widget'ları"),
]


def font(size, bold=True):
    # Helvetica Neue: 0 = Regular, 1 = Bold (TTC içindeki sıra).
    try:
        return ImageFont.truetype("/System/Library/Fonts/HelveticaNeue.ttc", size, index=1 if bold else 0)
    except OSError:
        return ImageFont.truetype("/System/Library/Fonts/Supplemental/Arial Unicode.ttf", size)


def fit(draw, text, size, bold, max_width):
    """Satır genişliğe sığana kadar yazı boyutunu küçültür."""
    f = font(size, bold)
    while draw.textlength(text, font=f) > max_width and size > 24:
        size -= 2
        f = font(size, bold)
    return f


def background():
    img = Image.new("RGB", (W, H))
    draw = ImageDraw.Draw(img)
    for y in range(H):
        t = y / H
        draw.line([(0, y), (W, y)], fill=tuple(int(TOP[i] * (1 - t) + BOTTOM[i] * t) for i in range(3)))
    glow = Image.new("L", (W, H), 0)
    ImageDraw.Draw(glow).ellipse([W * 0.35, -H * 0.12, W * 1.35, H * 0.3], fill=60)
    glow = glow.filter(ImageFilter.GaussianBlur(160))
    img.paste(Image.new("RGB", (W, H), GOLD), (0, 0), glow)
    return img


def rounded(im, radius):
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, *im.size], radius=radius, fill=255)
    out = Image.new("RGBA", im.size)
    out.paste(im, (0, 0), mask)
    return out


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for index, (name, title, subtitle) in enumerate(SLIDES, 1):
        img = background()
        draw = ImageDraw.Draw(img)
        y = 190
        for line in title.split("\n"):
            title_font = fit(draw, line, 118, True, W - 140)
            w = draw.textlength(line, font=title_font)
            draw.text(((W - w) / 2, y), line, font=title_font, fill=IVORY)
            y += 138
        sub_font = fit(draw, subtitle, 50, False, W - 160)
        w = draw.textlength(subtitle, font=sub_font)
        draw.text(((W - w) / 2, y + 30), subtitle, font=sub_font, fill=GOLD)

        shot = Image.open(SRC / name).convert("RGB")
        scale = 0.74
        shot = shot.resize((int(shot.width * scale), int(shot.height * scale)), Image.LANCZOS)
        framed = rounded(shot, 90)
        x, top = (W - shot.width) // 2, y + 170
        shadow = Image.new("L", (W, H), 0)
        ImageDraw.Draw(shadow).rounded_rectangle([x, top + 30, x + shot.width, top + shot.height + 30], radius=90, fill=150)
        img.paste(Image.new("RGB", (W, H), (0, 0, 0)), (0, 0), shadow.filter(ImageFilter.GaussianBlur(40)))
        border = Image.new("RGBA", (shot.width + 16, shot.height + 16))
        ImageDraw.Draw(border).rounded_rectangle([0, 0, *border.size], radius=98, fill=(*GOLD, 120))
        img.paste(border, (x - 8, top - 8), border)
        img.paste(framed, (x, top), framed)
        img.save(OUT / f"{index:02d}.png")
    print(f"{len(SLIDES)} görsel -> {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
