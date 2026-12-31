#!/usr/bin/env python3
"""Draws the app icon and writes every size the platforms ask for.

    python3 tools/make_icon.py [ios] [android] [macos]

Two plates of ink, printed slightly out of register. Needs Pillow.
"""
import json, math, sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw

INK, PAPER, FLARE, TIDE = (12, 13, 16), (241, 239, 232), (255, 106, 61), (63, 217, 196)
N = 2048
root = Path(__file__).resolve().parent.parent


def plate(cx, cy, r, angle, fade):
    """A disc that dissolves into dots towards `fade` (radians)."""
    m = Image.new("L", (N, N))
    d = ImageDraw.Draw(m)
    cell = N / 25
    ca, sa = math.cos(angle), math.sin(angle)
    for j in range(-30, 31):
        for i in range(-30, 31):
            u, v = (i + (j % 2) / 2) * cell, j * cell * .866
            x, y = cx + u * ca - v * sa, cy + u * sa + v * ca
            dx, dy = x - cx, y - cy
            if math.hypot(dx, dy) > r: continue
            t = (dx * math.cos(fade) + dy * math.sin(fade)) / r  # -1 solid, 1 light
            k = cell * (.74 - .5 * max(0, t + .15))
            if k > 2: d.ellipse((x - k, y - k, x + k, y + k), fill=255)
    # Solid ink on the far side of the light, so that edge is a clean curve.
    q, w = fade + math.pi / 2, r * 2
    ox, oy = cx - math.cos(fade) * r * .2, cy - math.sin(fade) * r * .2
    d.polygon([(ox + math.cos(q) * w, oy + math.sin(q) * w), (ox - math.cos(q) * w, oy - math.sin(q) * w),
               (ox - math.cos(q) * w - math.cos(fade) * w, oy - math.sin(q) * w - math.sin(fade) * w),
               (ox + math.cos(q) * w - math.cos(fade) * w, oy + math.sin(q) * w - math.sin(fade) * w)], fill=255)
    disc = Image.new("L", (N, N))
    ImageDraw.Draw(disc).ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    return ImageChops.multiply(m, disc)


def draw(back=INK):
    im = Image.new("RGB", (N, N), back)
    a = plate(N * .41, N * .6, N * .3, math.radians(18), math.radians(132))
    b = plate(N * .59, N * .4, N * .3, math.radians(48), math.radians(-48))
    im.paste(FLARE, mask=a)
    im.paste(TIDE, mask=b)
    im.paste(PAPER, mask=ImageChops.multiply(a, b))
    return im


def save(im, path, size):
    im.resize((size, size), Image.LANCZOS).save(path)


icon = draw()
for what in sys.argv[1:] or ["ios", "android", "macos"]:
    if what in ("ios", "macos"):
        d = root / what / "Runner/Assets.xcassets/AppIcon.appiconset"
        for i in json.loads((d / "Contents.json").read_text())["images"]:
            side = float(i["size"].split("x")[0]) * int(i["scale"][0])
            src = icon
            if what == "macos":
                # Mac icons are rounded tiles with air around them.
                src = Image.new("RGBA", (N, N))
                mask = Image.new("L", (N, N))
                ImageDraw.Draw(mask).rounded_rectangle((N * .1, N * .1, N * .9, N * .9), N * .18, fill=255)
                small = Image.new("RGB", (N, N), INK)
                k = int(N * .8)
                small.paste(icon.resize((k, k), Image.LANCZOS), (int(N * .1), int(N * .1)))
                src.paste(small, mask=mask)
            save(src, d / i["filename"], round(side))
    else:
        for name, size in dict(mdpi=48, hdpi=72, xhdpi=96, xxhdpi=144, xxxhdpi=192).items():
            save(icon, root / f"android/app/src/main/res/mipmap-{name}/ic_launcher.png", size)
icon.resize((512, 512), Image.LANCZOS).save(root / "build/icon.png")
