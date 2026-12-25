#!/usr/bin/env python3
"""Draws the icons of the apps that came with version 0.3: flat shapes with a
long shadow, to stand next to the supplied ones. Original work, nothing traced.

  python3 tools/make_new_icons.py        writes assets/icons/{film,rivals,tasks,clock,ghosts,dash}.png
"""
import math
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "icons")
K = 4            # drawn four times as large, then made smaller
N = 304 * K      # the size of the other icons
NAVY, WHITE, PAPER = (31, 48, 66), (255, 255, 255), (238, 240, 243)


def pts(ps, k=K):
    return [(x * k, y * k) for x, y in ps]


def mask():
    m = Image.new("L", (N, N), 0)
    return m, ImageDraw.Draw(m)


def rot(ps, deg, c):
    a = math.radians(deg)
    return [(c[0] + (x - c[0]) * math.cos(a) - (y - c[1]) * math.sin(a),
             c[1] + (x - c[0]) * math.sin(a) + (y - c[1]) * math.cos(a)) for x, y in ps]


def line(d, a, b, w, fill=255):
    """A stroke with round ends."""
    a, b, w = (a[0] * K, a[1] * K), (b[0] * K, b[1] * K), w * K
    d.line([a, b], fill=fill, width=int(w))
    for p in (a, b):
        d.ellipse([p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2], fill=fill)


def disc(d, x, y, r, fill=255):
    d.ellipse([(x - r) * K, (y - r) * K, (x + r) * K, (y + r) * K], fill=fill)


def soft(m, r):
    """Rounds the corners of a shape."""
    return m.filter(ImageFilter.GaussianBlur(r * K)).point(lambda v: max(0, min(255, (v - 118) * 12)))


def shadow(m, plate, strength=46):
    """The shape, dragged to the lower right, inside the plate only."""
    s, step = m.copy(), 1
    while step < N:
        moved = Image.new("L", (N, N), 0)
        moved.paste(s, (step, step))
        s, step = ImageChops.lighter(s, moved), step * 2
    fade = Image.linear_gradient("L").resize((N, N)).point(lambda v: int(strength * (1 - v / 255 * .75)))
    return ImageChops.multiply(ImageChops.multiply(s, plate), fade)


def put(im, m, color):
    im.paste(Image.new("RGBA", (N, N), color + (255,)), (0, 0), m)


def shade(im, m, plate, strength=46):
    im.paste(Image.new("RGBA", (N, N), (0, 0, 0, 255)), (0, 0), shadow(m, plate, strength))


def cut(im, plate):
    """Nothing leaves the plate."""
    im.putalpha(ImageChops.multiply(im.getchannel("A"), plate))


def save(im, name):
    im.resize((304, 304), Image.LANCZOS).save(os.path.join(OUT, name + ".png"), optimize=True)


def new():
    return Image.new("RGBA", (N, N), (0, 0, 0, 0))


def film():
    im, (plate, d) = new(), mask()
    d.rounded_rectangle([22 * K, 22 * K, 282 * K, 282 * K], 8 * K, fill=255)
    put(im, plate, (233, 64, 54))
    body, b = mask()
    b.rounded_rectangle([58 * K, 128 * K, 246 * K, 240 * K], 9 * K, fill=255)
    c = (64, 122)
    arm, a = mask()
    a.polygon(pts(rot([(58, 90), (246, 90), (246, 122), (58, 122)], -15, c)), fill=255)
    whole = ImageChops.lighter(body, arm)
    shade(im, whole, plate, 60)
    put(im, body, NAVY)
    put(im, arm, NAVY)
    stripes, s = mask()
    for i in range(-1, 5):
        x = 66 + i * 46
        s.polygon(pts(rot([(x + 14, 90), (x + 37, 90), (x + 23, 122), (x, 122)], -15, c)), fill=255)
    put(im, ImageChops.multiply(stripes, arm), WHITE)
    stripes, s = mask()
    for i in range(-1, 5):
        x = 66 + i * 46
        s.polygon(pts([(x, 128), (x + 23, 128), (x + 37, 152), (x + 14, 152)]), fill=255)
    put(im, ImageChops.multiply(stripes, body), WHITE)
    play, p = mask()
    p.polygon(pts([(133, 170), (133, 224), (180, 197)]), fill=255)
    put(im, soft(play, 2), (32, 200, 220))
    cut(im, plate)
    save(im, "film")


def rivals():
    im, (plate, d) = new(), mask()
    disc(d, 152, 152, 134)
    put(im, plate, (22, 100, 226))
    half, h = mask()
    zig = [(196, 0), (126, 142), (172, 142), (108, 304)]
    h.polygon(pts(zig + [(304, 304), (304, 0)]), fill=255)
    put(im, ImageChops.multiply(half, plate), (240, 54, 74))
    # Two heads that look at each other.
    for x, way in ((84, 1), (222, -1)):
        m, a = mask()
        disc(a, x, 118, 27)
        a.polygon(pts([(x + way * 20, 100), (x + way * 42, 128), (x + way * 18, 136)]), fill=255)
        a.rounded_rectangle([(x - 38) * K, 158 * K, (x + 38) * K, 300 * K], 30 * K, fill=255)
        shade(im, m, plate, 40)
        put(im, m, WHITE)
    bolt, b = mask()
    b.polygon(pts([(203, 0), (140, 134), (188, 134), (112, 304), (100, 304), (156, 150), (112, 150), (186, 0)]), fill=255)
    put(im, bolt, (255, 214, 40))
    cut(im, plate)
    save(im, "rivals")


def tasks():
    im, (plate, d) = new(), mask()
    ring = []
    for i in range(32):
        r = 140 if i % 2 == 0 else 119
        a = math.pi * 2 * i / 32
        ring.append((152 + r * math.sin(a), 152 - r * math.cos(a)))
    d.polygon(pts(ring), fill=255)
    plate = soft(plate, 3)
    put(im, plate, (18, 158, 92))
    inner, i_ = mask()
    disc(i_, 152, 152, 98)
    put(im, inner, NAVY)
    check, c = mask()
    line(c, (104, 156), (138, 190), 27)
    line(c, (138, 190), (204, 116), 27)
    shade(im, check, inner, 70)
    put(im, check, WHITE)
    cut(im, plate)
    save(im, "tasks")


def clock():
    im, (plate, d) = new(), mask()
    d.rounded_rectangle([22 * K, 22 * K, 282 * K, 282 * K], 8 * K, fill=255)
    put(im, plate, PAPER)
    parts, p = mask()
    disc(p, 152, 164, 84)
    for s in (-1, 1):
        # A bell is half a disc, leaning outwards.
        bell, b = mask()
        disc(b, 152 + s * 62, 84, 34)
        off, o = mask()
        o.polygon(pts([(152 + s * 14, 90), (152 + s * 114, 128), (152 + s * 90, 200), (152 - s * 30, 170)]), fill=255)
        p.bitmap((0, 0), ImageChops.subtract(bell, off), fill=255)
        line(p, (152 + s * 58, 224), (152 + s * 74, 248), 15)
    line(p, (152, 84), (152, 64), 11)
    shade(im, parts, plate)
    put(im, parts, (235, 60, 60))
    face, f = mask()
    disc(f, 152, 164, 64)
    put(im, face, WHITE)
    marks, m = mask()
    for i in range(12):
        a = math.pi * 2 * i / 12
        disc(m, 152 + 52 * math.sin(a), 164 - 52 * math.cos(a), 4.2 if i % 3 == 0 else 2.4)
    line(m, (152, 164), (152, 126), 10)
    line(m, (152, 164), (178, 180), 10)
    disc(m, 152, 164, 8)
    put(im, marks, NAVY)
    cut(im, plate)
    save(im, "clock")


def ghosts():
    im, (body, d) = new(), mask()
    disc(d, 152, 128, 94)
    d.rectangle([58 * K, 128 * K, 246 * K, 236 * K], fill=255)
    for i, x in enumerate(range(58, 246, 47)):
        d.polygon(pts([(x, 234), (x + 47, 234), (x + 47 - 9 * (i % 2), 262), (x + 23.5, 284), (x + 9 * (i % 2), 262)]), fill=255)
    body = soft(body, 4)
    put(im, body, (30, 214, 196))
    # Falls apart into squares on one side, like a bad picture.
    for x, y, s in ((236, 92, 16), (252, 112, 11), (240, 132, 22), (258, 156, 14), (238, 178, 18), (264, 134, 8), (256, 198, 9)):
        ImageDraw.Draw(im).rectangle([x * K, y * K, (x + s) * K, (y + s) * K], fill=(30, 214, 196, 255))
    eye, e = mask()
    disc(e, 140, 134, 46)
    shade(im, eye, body, 70)
    put(im, eye, NAVY)
    ring, r = mask()
    disc(r, 140, 134, 34)
    put(im, ring, WHITE)
    lens, l = mask()
    disc(l, 140, 134, 24)
    put(im, lens, (240, 54, 110))
    glint, g = mask()
    disc(g, 131, 125, 7)
    put(im, glint, WHITE)
    save(im, "ghosts")


def dash():
    im, (plate, d) = new(), mask()
    tri = [(152, 28), (290, 268), (14, 268)]
    d.polygon(pts(tri), fill=255)
    plate = plate.filter(ImageFilter.GaussianBlur(13 * K)).point(lambda v: max(0, min(255, (v - 84) * 12)))
    put(im, plate, (232, 52, 46))
    inner, i_ = mask()
    c = (152, 188)
    i_.polygon(pts([(c[0] + (x - c[0]) * .73, c[1] + (y - c[1]) * .73) for x, y in tri]), fill=255)
    inner = inner.filter(ImageFilter.GaussianBlur(8 * K)).point(lambda v: max(0, min(255, (v - 100) * 12)))
    put(im, inner, WHITE)
    man, m = mask()
    disc(m, 171, 112, 14)
    line(m, (160, 138), (142, 184), 23)                                  # back
    line(m, (160, 140), (186, 158), 11), line(m, (186, 158), (203, 146), 11)
    line(m, (156, 140), (126, 146), 11), line(m, (126, 146), (116, 168), 11)
    line(m, (144, 186), (172, 202), 15), line(m, (172, 202), (164, 236), 14), line(m, (164, 236), (178, 238), 11)
    line(m, (140, 186), (124, 216), 15), line(m, (124, 216), (94, 220), 14), line(m, (94, 220), (90, 208), 11)
    shade(im, man, inner, 60)
    put(im, man, NAVY)
    cut(im, plate)
    save(im, "dash")


for f in (film, rivals, tasks, clock, ghosts, dash):
    f()
