"""Cuts the supplied icon sheets into single transparent PNGs.

The sheets in references/ stay untouched. Nothing is scaled or recoloured:
each icon keeps its pixels and sits in the middle of a square canvas.

    python3 tools/cut_icons.py        from app/
"""
import shutil
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parents[2]
SHEET = ROOT / 'references/main-assets/wd2_icons_ph.png'
GALLERY = ROOT / 'references/in-game-references/wd2_icons.png'
OUT = ROOT / 'app/assets/icons'

# Name, then left, top, right, bottom on the sheet.
MAIN = {
    'eye': (70, 50, 370, 350),
    'pin': (430, 70, 665, 350),
    'bulb': (745, 65, 1015, 355),
    'map': (1094, 72, 1382, 356),
    'key': (56, 384, 360, 690),
    'ring': (398, 384, 700, 685),
    'phone': (748, 388, 1036, 676),
    'notes': (1080, 378, 1396, 690),
    'arrow': (46, 702, 368, 1014),
    'camera': (396, 706, 698, 1000),
    'cards': (740, 706, 1040, 1000),
    'gears': (1086, 706, 1386, 1000),
}
CANVAS = 304


def cut(a, bg, threshold, soft=False):
    """Alpha from the difference to the sheet, colour with the sheet taken out."""
    smooth = np.stack([nd.gaussian_filter(a[..., i], .8) for i in range(3)], -1)
    solid = np.abs(smooth - bg).max(-1) > threshold
    solid = nd.binary_fill_holes(nd.binary_closing(solid, iterations=2))
    parts, n = nd.label(solid)
    size = nd.sum(solid, parts, range(1, n + 1))
    solid = np.isin(parts, [i + 1 for i, s in enumerate(size) if s > 300])
    if soft:
        # Rough on the sheet: grain runs over the outline. Smooth the outline only.
        solid = nd.gaussian_filter(solid.astype(float), 2.5) > .5
    core = nd.binary_erosion(solid, iterations=3)
    # Small parts can vanish when eroded. Keep their middle.
    thin = nd.label(solid)
    for i in range(1, thin[1] + 1):
        part = thin[0] == i
        if not (core & part).any():
            core |= nd.binary_erosion(part, iterations=1)
    idx = nd.distance_transform_edt(~core, return_distances=False, return_indices=True)
    f = a[idx[0], idx[1]]
    span = f - bg
    mix = ((a - bg) * span).sum(-1) / np.maximum((span ** 2).sum(-1), 1)
    shape = np.clip(nd.gaussian_filter(nd.binary_erosion(solid).astype(float), .9), 0, 1)
    strong = (np.sqrt((span ** 2).sum(-1)) > 70) & (not soft)
    near = nd.binary_dilation(solid, iterations=2)
    alpha = np.where(core, 1, np.where(near, np.where(strong, np.clip(mix, 0, 1), shape), 0))
    alpha[alpha < .04] = 0
    rgb = np.where(core[..., None], a, f)
    return np.dstack([rgb, alpha * 255]).round().clip(0, 255).astype(np.uint8)


def centred(rgba, side):
    ys, xs = np.nonzero(rgba[..., 3])
    rgba = rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    h, w = rgba.shape[:2]
    assert max(h, w) <= side, (h, w)
    out = np.zeros((side, side, 4), np.uint8)
    y, x = (side - h) // 2, (side - w) // 2
    out[y:y + h, x:x + w] = rgba
    return Image.fromarray(out)


def without_badge(a):
    """The eye icon has a red "5" painted on it. The app shows a live count, so
    the corner under it is rebuilt from the mirrored left corner of the tile."""
    left, right = 86, 330  # edges of the tile on the sheet
    yy, xx = np.mgrid[:a.shape[0], :a.shape[1]]
    far = np.sqrt((xx - 311) ** 2 + (yy - 107) ** 2)
    keep = np.clip((far - 46) / 6, 0, 1)[..., None]
    mirrored = a[yy, np.clip(left + right - xx, 0, a.shape[1] - 1)]
    return a * keep + mirrored * (1 - keep)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    sheet = np.asarray(Image.open(SHEET).convert('RGB')).astype(float)
    bg = np.median(sheet[:40].reshape(-1, 3), 0)
    sheet = without_badge(sheet)
    for name, (l, t, r, b) in MAIN.items():
        centred(cut(sheet[t:b, l:r], bg, 7, soft=name == 'key'), CANVAS).save(OUT / f'{name}.png', optimize=True)
    # The gallery icon is only on the second sheet.
    other = np.asarray(Image.open(GALLERY).convert('RGB')).astype(float)
    white = np.median(other[:30].reshape(-1, 3), 0)
    centred(cut(other[715:1042, 740:1070], white, 7), 348).save(OUT / 'gallery.png', optimize=True)
    # The background is used exactly as supplied.
    to = ROOT / 'app/assets/backgrounds'
    to.mkdir(exist_ok=True)
    shutil.copyfile(ROOT / 'references/main-assets/wd2_phone_back.png', to / 'home.png')


main()
