"""Generates Pak Bambang's cloth textures (Bapak Simulator 1.2 character pass).

    python tools/character_builder/make_father_textures.py

Writes into assets/textures/father/:
  shirt_print.png   "I <heart> Istri" chest print, transparent background (decal)
  sarung_plaid.png  tileable purple/magenta tartan for the sarung (one repeat)
  beard_strands.png short dark strands (the Blender build bakes the beard mask in)

Needs Pillow. Re-run after changing colours, then rebuild the model
(tools/character_builder/blender/build_pak_bambang.py) and let Godot re-import.
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "textures", "father")
FONT_CANDIDATES = [
    "C:/Windows/Fonts/georgiab.ttf",
    "C:/Windows/Fonts/cambriab.ttf",
    "C:/Windows/Fonts/timesbd.ttf",
]

INK = (24, 22, 22, 255)
HEART = (206, 28, 36, 255)


def _font(size):
    for path in FONT_CANDIDATES:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def heart_polygon(cx, cy, size, steps=200):
    """Classic parametric heart, size = full width in px."""
    pts = []
    s = size / 34.0
    for i in range(steps):
        t = i / steps * math.tau
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((cx + x * s, cy - y * s))
    return pts


def shirt_print():
    size = 1024
    scale = 2  # draw big, then downsample for clean edges
    big = Image.new("RGBA", (size * scale, size * scale), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    W = size * scale
    # Line 1: "I" + heart, line 2: "Istri". Layout in 1024 space * scale.
    f1 = _font(330 * scale)
    f2 = _font(300 * scale)
    i_box = d.textbbox((0, 0), "I", font=f1)
    i_w = i_box[2] - i_box[0]
    heart_w = 300 * scale
    gap = 40 * scale
    line1_w = i_w + gap + heart_w
    x0 = (W - line1_w) / 2
    top1 = 250 * scale
    d.text((x0 - i_box[0], top1 - i_box[1]), "I", font=f1, fill=INK)
    i_h = i_box[3] - i_box[1]
    hx = x0 + i_w + gap + heart_w / 2
    hy = top1 + i_h * 0.5
    d.polygon(heart_polygon(hx, hy, heart_w), fill=HEART)
    s_box = d.textbbox((0, 0), "Istri", font=f2)
    s_w = s_box[2] - s_box[0]
    top2 = top1 + i_h + 70 * scale
    d.text(((W - s_w) / 2 - s_box[0], top2 - s_box[1]), "Istri", font=f2, fill=INK)
    img = big.resize((size, size), Image.LANCZOS)
    # Screen-print feel: a faint speckle where the ink is a little worn.
    rnd = random.Random(11)
    px = img.load()
    for _ in range(9000):
        x = rnd.randrange(size)
        y = rnd.randrange(size)
        r, g, b, a = px[x, y]
        if a > 200:
            k = rnd.uniform(0.55, 0.85)
            px[x, y] = (r, g, b, int(a * k))
    img.save(os.path.join(OUT, "shirt_print.png"))


# Tartan sett: (colour, threads). Mirrored, so the repeat tiles seamlessly.
PLUM = (62, 18, 50)
DEEP = (34, 10, 34)
WINE = (112, 22, 52)
MAGENTA = (148, 32, 78)
PINK = (190, 96, 132)
NAVY = (26, 20, 52)
SETT = [
    (DEEP, 10), (PLUM, 36), (WINE, 6), (PLUM, 8), (MAGENTA, 14), (PINK, 2),
    (MAGENTA, 14), (PLUM, 8), (WINE, 6), (PLUM, 30), (NAVY, 12), (PINK, 2), (NAVY, 12),
]


def _sett_stripes():
    half = []
    for color, n in SETT:
        half += [color] * n
    full = half + list(reversed(half))
    return full


def sarung_plaid():
    stripes = _sett_stripes()
    threads = len(stripes)
    size = 1024
    img = Image.new("RGB", (size, size))
    px = img.load()
    rnd = random.Random(5)
    noise = [[rnd.uniform(-1, 1) for _ in range(size)] for _ in range(4)]
    for y in range(size):
        ty = int(y * threads / size)
        weft = stripes[ty]
        for x in range(size):
            tx = int(x * threads / size)
            warp = stripes[tx]
            # 2/2 twill: diagonal alternation of warp and weft threads.
            px_thread_x = x * threads * 2 // size
            px_thread_y = y * threads * 2 // size
            c = warp if ((px_thread_x + px_thread_y) // 2) % 2 == 0 else weft
            n = noise[(x + y) % 4][x] * 6
            px[x, y] = tuple(max(0, min(255, int(v + n))) for v in c)
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    img.save(os.path.join(OUT, "sarung_plaid.png"))


def beard_strands():
    """Mustache / goatee: short dark strands on transparent (alpha = coverage)."""
    size = 256
    rnd = random.Random(21)
    img = Image.new("RGBA", (size, size), (20, 17, 15, 0))
    d = ImageDraw.Draw(img)
    for _ in range(4200):
        x = rnd.uniform(0, size)
        y = rnd.uniform(0, size)
        ang = rnd.gauss(-1.5708, 0.35)
        ln = rnd.uniform(5, 11)
        x2 = x + math.cos(ang) * ln
        y2 = y - math.sin(ang) * ln
        a = rnd.randint(200, 255)
        c = rnd.randint(12, 34)
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                d.line((x + ox, y + oy, x2 + ox, y2 + oy), fill=(c, c - 3, c - 5, a), width=2)
    img = img.filter(ImageFilter.GaussianBlur(0.4))
    img.save(os.path.join(OUT, "beard_strands.png"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    shirt_print()
    sarung_plaid()
    beard_strands()
    print("wrote", OUT)
