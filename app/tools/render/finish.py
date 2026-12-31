#!/usr/bin/env python3
"""Turns the raw renders into the artwork of the app.

    finish.py <folder with turn/ heads/ final/> <app/assets/art> [cars people places jobs covers guide]

Everything here starts from the models in this folder. No photographs and no
artwork by others are used.
"""
import glob, math, os, sys
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

SRC, OUT = sys.argv[1], sys.argv[2]
WHAT = sys.argv[3:] or ['cars', 'people', 'places', 'jobs', 'covers', 'guide']

CARS = 'gnat courier margin serif bleed ream platen dune kerning'.split()
PEOPLE = ('pica kern moth gutter meridian baytide overcast odile benno suri halvard nettie corvin imke tobiah '
          'pilar jasper wilhelmina ravi you anselm tomas nadia mira').split()
PLACES = ('ferry coit palace dolores cityhall twinpeaks alamo lombard ballpark pagoda deyoung conservatory landsend '
          'oceanbeach fortpoint dragongate grace pyramid mission bernal tiles balmy cablecar explore sim_press '
          'sim_relay sim_garage sim_tower sim_dock').split()


def save(img, folder, name, q=84):
    os.makedirs(f'{OUT}/{folder}', exist_ok=True)
    img.save(f'{OUT}/{folder}/{name}.webp', quality=q, method=4)


def raw(kind, i, yaw=None):
    if kind == 'turn':
        return Image.open(f'{SRC}/turn/{i}_{yaw}.png').convert('RGBA')
    pre = 'w' if kind == 'heads' else 'p'
    return Image.open(glob.glob(f'{SRC}/{kind}/{pre}{i}_*.png')[0]).convert('RGBA')


def grade(im, contrast=1.14, sat=1.22, lift=0.0):
    """More depth and colour than the flat render."""
    a = np.asarray(im.convert('RGB')).astype(np.float32) / 255
    lo, hi = np.percentile(a, .4), np.percentile(a, 99.6)
    a = np.clip((a - lo * .8) / (hi - lo * .8), 0, 1)
    g = a @ np.array([.3, .59, .11], np.float32)
    a = g[..., None] + (a - g[..., None]) * sat
    a = np.clip(a, 0, 1)
    a = np.clip((a - .5) * contrast + .5 + lift, 0, 1)
    return Image.fromarray((a * 255).astype(np.uint8))


def gray(im, blur=0):
    g = im.convert('L')
    return g.filter(ImageFilter.GaussianBlur(blur)) if blur else g


def dots(g, cell=9, angle=24, soft=1.4):
    """A halftone screen of picture [g]. 1 where ink lies."""
    v = np.asarray(g).astype(np.float32) / 255
    h, w = v.shape
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    t = math.radians(angle)
    u, k = (x * math.cos(t) + y * math.sin(t)) / cell, (-x * math.sin(t) + y * math.cos(t)) / cell
    screen = .5 + .25 * (np.cos(2 * np.pi * u) + np.cos(2 * np.pi * k))
    return np.clip((screen - v) * cell / soft + .5, 0, 1)


def hexc(s):
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


def cover(im, w, h, ax=.5, ay=.5, zoom=1.0):
    """Fills w by h, looking at ax, ay."""
    k = max(w / im.width, h / im.height) * zoom
    im = im.resize((math.ceil(im.width * k), math.ceil(im.height * k)), Image.LANCZOS)
    x, y = int((im.width - w) * ax), int((im.height - h) * ay)
    return im.crop((x, y, x + w, y + h))


def spray(w, h, cx, cy, r, seed, soft=.16):
    """A blob of spray paint with overspray and drips. 0 to 1."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.hypot(x - cx, y - cy)
    a = np.arctan2(y - cy, x - cx)
    edge = r * (1 + .07 * np.sin(a * 3 + seed) + .05 * np.sin(a * 7 + seed * 2))
    m = np.clip((edge - d) / (r * soft) + .5, 0, 1)
    grain = rng.random((h, w), np.float32)
    m = np.where(grain < m ** .8, np.maximum(m, .9), m * .25)
    img = Image.fromarray((m * 255).astype(np.uint8))
    dr = ImageDraw.Draw(img)
    for _ in range(6):
        px = cx + rng.uniform(-.75, .75) * r
        top = cy + math.sqrt(max(0, r * r - (px - cx) ** 2)) * .82
        ln, wd = rng.uniform(.12, .5) * r, rng.uniform(2, 5)
        dr.line([(px, top), (px, top + ln)], fill=235, width=int(wd))
        dr.ellipse([px - wd * .8, top + ln - wd, px + wd * .8, top + ln + wd], fill=235)
    for _ in range(420):
        q, t = r * rng.uniform(.95, 1.5), rng.uniform(0, 6.283)
        s = rng.uniform(.6, 2.6)
        px, py = cx + q * math.cos(t), cy + q * math.sin(t)
        dr.ellipse([px - s, py - s, px + s, py + s], fill=int(rng.uniform(90, 230)))
    return np.asarray(img.filter(ImageFilter.GaussianBlur(.7))).astype(np.float32) / 255


def lay(base, mask, color):
    return base * (1 - mask[..., None]) + hexc(color) * mask[..., None]


def sticker(base, cut, x, y, border=7, color=(250, 248, 240)):
    """Pastes a cut-out with a paper edge."""
    im = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8)).convert('RGBA')
    a = Image.new('L', im.size, 0)
    a.paste(cut.getchannel('A').point(lambda v: 255 if v > 110 else 0), (x, y))
    fat = a.filter(ImageFilter.GaussianBlur(border)).point(lambda v: 255 if v > 26 else 0).filter(ImageFilter.GaussianBlur(1))
    im.paste(Image.new('RGBA', im.size, color + (255,)), (0, 0), fat)
    top = Image.new('RGBA', im.size, (0, 0, 0, 0))
    top.paste(cut, (x, y))
    im.alpha_composite(top)
    return np.asarray(im.convert('RGB')).astype(np.float32)


def grain(a, amount=5, seed=1):
    return a + np.random.default_rng(seed).normal(0, amount, a.shape[:2])[..., None].astype(np.float32)


def shot(a):
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


# --- the parts ---------------------------------------------------------------

def cars():
    for i, name in enumerate(CARS):
        boxes = None
        for f in glob.glob(f'{SRC}/turn/{i}_*.png'):
            b = Image.open(f).convert('RGBA').getchannel('A').point(lambda v: 255 if v > 14 else 0).getbbox()
            boxes = b if boxes is None else (min(boxes[0], b[0]), min(boxes[1], b[1]), max(boxes[2], b[2]), max(boxes[3], b[3]))
        # Same crop for every angle, centred, so the vehicle turns in place.
        w = 900
        half = max(w / 2 - boxes[0], boxes[2] - w / 2) + 4
        top, bottom = max(0, boxes[1] - 6), min(522, boxes[3] + 4)
        for yaw in range(-90, 91, 10):
            im = raw('turn', i, yaw).crop((int(w / 2 - half), top, int(w / 2 + half), bottom))
            k = 720 / im.width
            im = im.resize((720, round(im.height * k)), Image.LANCZOS)
            rgb, a = im.convert('RGB'), im.getchannel('A')
            px = np.asarray(rgb).astype(np.float32) / 255
            g = px @ np.array([.3, .59, .11], np.float32)
            px = np.clip(g[..., None] + (px - g[..., None]) * 1.08, 0, 1)
            px = np.clip((px - .45) * 1.08 + .45, 0, 1)
            out = Image.fromarray((px * 255).astype(np.uint8)).convert('RGBA')
            out.putalpha(a)
            save(out, 'cars', f'{name}_{yaw + 90:03d}', 80)


def people():
    for i, name in enumerate(PEOPLE):
        im = raw('heads', i)
        px = np.asarray(im.convert('RGB')).astype(np.float32) / 255
        px = np.clip((px - .46) * 1.10 + .46, 0, 1)
        out = Image.fromarray((px * 255).astype(np.uint8)).convert('RGBA')
        out.putalpha(im.getchannel('A'))
        save(out.resize((400, 400), Image.LANCZOS), 'people', name, 84)


def places():
    for i, name in enumerate(PLACES):
        save(grade(raw('final', i)), 'places', name, 80)


# id: place, look at x, y, zoom, spray colour, figure, seed
JOBS = {
    'op_wake': ('dolores', .55, .3, 1.0, 'FFD21F', 'pica', 3),
    'op_change': ('pyramid', .5, .5, 1.0, '3EE07A', 'nadia', 5),
    'op_flicker': ('cityhall', .5, .5, 1.0, 'FF3D7F', 'moth', 8),
    'op_wave': ('ferry', .42, .5, 1.0, '2BE39A', ('bleed', 130), 13),
    'op_relay': ('sim_relay', .6, .5, 1.0, '2FC6F5', 'tomas', 21),
    'op_anselm': ('sim_tower', .5, .4, 1.0, 'A66BFF', 'anselm', 34),
    'op_halo': ('sim_tower', .45, .2, 1.35, 'F4F1E6', 'you', 55),
    'op_wheels': ('sim_garage', .45, .5, 1.0, 'FF8A1F', ('ream', 130), 11),
    'op_driver': ('alamo', .4, .5, 1.0, 'FFB31A', ('serif', 50), 17),
    'op_bench': ('sim_press', .5, .5, 1.0, '5B8CFF', 'kern', 23),
    'op_swarm': ('twinpeaks', .5, .4, 1.0, '35D6CC', None, 29),
    'op_overcast': ('fortpoint', .7, .4, 1.0, 'FF6B4A', 'overcast', 31),
    'op_proof': ('mission', .6, .5, 1.0, 'F2F0E8', 'gutter', 37),
    'op_high': ('coit', .55, .3, 1.0, 'C9F23A', None, 41),
    'op_walls': ('balmy', .5, .5, 1.0, 'FF4FB0', None, 43),
}


def job(name, w=720, h=900):
    place, ax, ay, zoom, color, who, seed = JOBS[name]
    pic = cover(grade(raw('final', PLACES.index(place)), 1.3, 1), w, h, ax, ay, zoom)
    g = gray(pic, 1.2)
    base = np.zeros((h, w, 3), np.float32) + hexc('101012')
    # The place, printed in paper white on black.
    ink = 1 - dots(g, 8, 24)
    base = lay(base, ink * .52, 'E9E6DC')
    # The colour, sprayed through the same picture.
    blob = spray(w, h, w * .52, h * .44, w * .47, seed)
    inside = lay(np.zeros_like(base) + hexc(color), dots(g, 8, 24), '101012')
    base = base * (1 - blob[..., None]) + inside * blob[..., None]
    if isinstance(who, tuple):
        car = raw('turn', CARS.index(who[0]), who[1] - 90)
        car = car.crop(car.getchannel('A').point(lambda v: 255 if v > 200 else 0).getbbox())
        px = car.getchannel('A').point(lambda v: v if v > 200 else 0)
        car.putalpha(px)
        k = w * .92 / car.width
        car = car.resize((int(car.width * k), int(car.height * k)), Image.LANCZOS)
        base = sticker(base, car, int(w * .04), int(h * .60 - car.height * .5))
    elif who:
        head = raw('heads', PEOPLE.index(who)).resize((660, 660), Image.LANCZOS)
        base = sticker(base, head, 30, 190 if who != 'you' else 200)
    if name == 'op_swarm':
        im = shot(base)
        d = ImageDraw.Draw(im)
        pts = [(360, 330), (170, 210), (560, 180), (600, 480), (150, 500)]
        for p in pts[1:]:
            d.line([pts[0], p], fill=(16, 16, 18), width=16)
            d.line([pts[0], p], fill=(250, 248, 240), width=7)
        for j, (x, y) in enumerate(pts):
            r = 74 if j == 0 else 46
            d.ellipse([x - r - 8, y - r - 8, x + r + 8, y + r + 8], fill=(250, 248, 240))
            d.ellipse([x - r, y - r, x + r, y + r], fill=(16, 16, 18))
            d.ellipse([x - r * .42, y - r * .42, x + r * .42, y + r * .42], fill=tuple(int(v) for v in hexc(color)))
        base = np.asarray(im).astype(np.float32)
    # Darker foot, where the title stands.
    y = np.linspace(0, 1, h, dtype=np.float32)[:, None, None]
    base = base * (1 - .88 * np.clip((y - .56) / .36, 0, 1) ** 1.2)
    return shot(grain(base, 5, seed))


def jobs():
    for name in JOBS:
        save(job(name), 'jobs', name, 78)


def covers():
    s = 640
    # Marine Layer: the bridge in fog, two inks, one of them slightly off.
    g = gray(cover(raw('final', PLACES.index('fortpoint')), s, s, .78, .2, 1.25), 1)
    g = gray(grade(g.convert('RGB'), 1.5, 0))
    a = np.zeros((s, s, 3), np.float32) + hexc('F1E7D3')
    y, x = np.mgrid[0:s, 0:s].astype(np.float32)
    sun = np.clip((150 - np.hypot(x - 420, y - 210)) / 2, 0, 1)
    a = lay(a, sun * (.35 + .65 * dots(Image.fromarray((np.clip(y / s, 0, 1) * 255).astype(np.uint8)), 9, 0)), 'FF7A4D')
    a = lay(a, dots(g, 7, 15) * .95, '1D3F73')
    for i in range(5):
        band = np.clip(1 - np.abs(y - 430 - i * 46 - 12 * np.sin(x / 90 + i)) / (6 + i * 3), 0, 1)
        a = lay(a, band * .8, 'F1E7D3')
    save(shot(grain(a, 6)), 'covers', 'marine_layer', 86)

    # Wet Ink: the press, red over black, ink running down from the top.
    g = gray(grade(cover(raw('final', PLACES.index('sim_press')), s, s, .45, .6, 1.12), 1.5, 0), 1)
    a = np.zeros((s, s, 3), np.float32) + hexc('F5F0E4')
    a = lay(a, dots(ImageChops.offset(g, 5, 3), 9, 45) * .95, 'E4213D')
    a = lay(a, dots(g.point(lambda v: min(255, int(v * 1.7))), 7, 15), '141114')
    drip = Image.new('L', (s, s), 0)
    d = ImageDraw.Draw(drip)
    rng = np.random.default_rng(12)
    d.rectangle([0, 0, s, 46], fill=255)
    px = -10.0
    while px < s:
        wd = rng.uniform(16, 44)
        ln = 46 + rng.uniform(1, 10) * rng.uniform(4, 26)
        d.rounded_rectangle([px, 0, px + wd, ln], wd / 2, fill=255)
        px += wd * rng.uniform(.9, 1.5)
    a = lay(a, np.asarray(drip.filter(ImageFilter.GaussianBlur(5)).point(lambda v: 255 if v > 128 else 0).filter(ImageFilter.GaussianBlur(1))).astype(np.float32) / 255, '141114')
    save(shot(grain(a, 6)), 'covers', 'wet_ink', 86)

    # Screenburn: the street at night on a dying screen.
    im = grade(cover(raw('final', PLACES.index('dragongate')), s, s, .5, .5, 1.1), 1.25, 1.5)
    a = np.asarray(im).astype(np.float32)
    rng = np.random.default_rng(62)
    out = a.copy()
    row = 0
    while row < s:
        k = int(rng.uniform(5, 60))
        off = int(rng.normal(0, 26)) if rng.random() < .42 else 0
        for c, extra in ((0, 9), (1, 0), (2, -9)):
            out[row:row + k, :, c] = np.roll(a[row:row + k, :, c], off + extra, axis=1)
        row += k
    y = np.arange(s)[:, None, None]
    out *= np.where(y % 4 < 2, 1.12, .70)
    ghost = np.clip((np.abs(np.hypot(*(np.mgrid[0:s, 0:s] - np.array([300, 320])[:, None, None])) - 190) < 13), 0, 1).astype(np.float32)
    out = out * (1 - ghost[..., None] * .8) + (255 - out) * ghost[..., None] * .8
    save(shot(grain(out, 7)), 'covers', 'screenburn', 86)

    # The three artists, for their pages.
    for who, color, name in (('overcast', 'FF7A4D', 'overcast_radio'), ('gutter', 'E4213D', 'the_gutters'), ('moth', '5C4BFF', 'm0th')):
        a = np.zeros((s, s, 3), np.float32) + hexc(color)
        yy = np.linspace(255, 90, s, dtype=np.float32)
        a = lay(a, dots(Image.fromarray(np.repeat(yy[:, None], s, 1).astype(np.uint8)), 14, 30) * .5, '17060F')
        a = sticker(a, raw('heads', PEOPLE.index(who)).resize((620, 620), Image.LANCZOS), 10, 30, 6)
        save(shot(grain(a, 5)), 'covers', name, 86)


def guide():
    """Covers of the handbook: black print on yellow, with one figure in colour."""
    for name, place, ax, ay, zoom, who in (
        ('heat', 'sim_relay', .6, .5, 1.0, None),
        ('identity', 'sim_garage', .5, .5, 1.0, 'you'),
        ('framing', 'fortpoint', .8, .3, 1.0, None),
        ('circuits', 'sim_press', .5, .5, 1.0, 'kern'),
        ('start', 'twinpeaks', .5, .3, 1.0, 'pica'),
    ):
        w, h = 800, 600
        g = gray(grade(cover(raw('final', PLACES.index(place)), w, h, ax, ay, zoom), 1.45, 0), 1)
        if place in ('sim_relay', 'sim_garage', 'twinpeaks'):
            g = g.point(lambda v: min(255, int(v * 1.5 + 20)))
        a = np.zeros((h, w, 3), np.float32) + hexc('FFD92E')
        a = lay(a, dots(g, 8, 22), '17150B')
        if who:
            a = sticker(a, raw('heads', PEOPLE.index(who)).resize((560, 560), Image.LANCZOS), 200, 44)
        if name == 'framing':
            im = shot(a)
            d = ImageDraw.Draw(im)
            for i in (1, 2):
                d.line([(w * i / 3, 0), (w * i / 3, h)], fill=(255, 255, 255), width=5)
                d.line([(0, h * i / 3), (w, h * i / 3)], fill=(255, 255, 255), width=5)
            a = np.asarray(im).astype(np.float32)
        save(shot(grain(a, 4)), 'guide', name, 80)


for part in WHAT:
    globals()[part]()
