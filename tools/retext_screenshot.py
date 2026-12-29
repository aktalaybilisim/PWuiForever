"""Replace a line of in-game text in a screenshot (an addon rename, a new version number) without retaking it.

Fits Friz Quadrata to the old text (x, y, colour, stroke, shadow by least squares), erases the old text by blending
the background rows above and below it, and draws the new text 4x larger then scales it down (plain small rendering
merges an 'i' dot into an 'l'). Used on Navigator Forever's Settings shots: GameFontNormal there is Friz 13 px.

    python retext_screenshot.py in.png out.png "Old text|New text|x0,y0,x1,y1" ["Old|New|box" ...]

box = the old text's tight pixel box (threshold the bright pixels of a crop to find it). Check SIZE first: the old
text's width must equal ImageFont.truetype(FONT, SIZE).getlength(old). Read the result enlarged before using it.
FONT is a local copy of Friz Quadrata (the WoWTR addon ships one); it is only used to render, never shipped."""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

FONT = "D:/World of Warcraft/_classic_/Interface/AddOns/WoWTR/Fonts/frizquadrata_tr.ttf"
SS = 4
SIZE = 13


def clean(arr, box):
    """Erase text in box by blending, per column, the background rows just above and below it."""
    x0, y0, x1, y1 = box
    arr = arr.copy()
    top = arr[y0 - 1, x0:x1].copy()
    bot = arr[y1, x0:x1].copy()
    for y in range(y0, y1):
        t = (y - y0 + 1) / (y1 - y0 + 1)
        arr[y, x0:x1] = top * (1 - t) + bot * t
    return arr


def mask(text, x, y, region, stroke, size=SIZE):
    rx0, ry0, rx1, ry1 = region
    m = Image.new("L", ((rx1 - rx0) * SS, (ry1 - ry0) * SS), 0)
    f = ImageFont.truetype(FONT, size * SS)
    ImageDraw.Draw(m).text(((x - rx0) * SS, (y - ry0) * SS), text, font=f, fill=255, stroke_width=stroke, stroke_fill=255)
    return np.asarray(m.resize((rx1 - rx0, ry1 - ry0), Image.BOX)).astype(float)[..., None] / 255.0


def draw(bgarr, text, x, y, region, color, stroke, shadow):
    rx0, ry0, rx1, ry1 = region
    out = bgarr[ry0:ry1, rx0:rx1].copy()
    if shadow:
        sm = mask(text, x + shadow[0], y + shadow[1], region, stroke)
        out = out * (1 - sm * shadow[2])
    m = mask(text, x, y, region, stroke)
    return out * (1 - m) + np.array(color, float) * m


def fit(arr, old, box):
    x0, y0, x1, y1 = box
    region = (x0 - 4, y0 - 4, x1 + 6, y1 + 4)
    orig = arr[region[1]:region[3], region[0]:region[2]]
    bg = clean(arr, (x0 - 2, y0 - 1, x1 + 2, y1 + 1))
    sub = arr[y0:y1, x0:x1].reshape(-1, 3)
    color = sub[np.argsort(sub.sum(1))[-15:]].mean(0)
    best = None

    def err(dx, dy, stroke, shadow):
        r = draw(bg, old, x0 + dx, y0 + dy, region, color, stroke, shadow)
        return ((r - orig) ** 2).mean()

    for shadow in (None, (1, 1, 0.8), (1, -1, 0.8), (1, 1, 0.4)):
        for stroke in (0, 1, 2, 3):
            for dx in np.arange(-2, 2.01, 0.5):
                for dy in np.arange(-6, 2.01, 0.5):
                    e = err(dx, dy, stroke, shadow)
                    if best is None or e < best[0]:
                        best = (e, dx, dy, stroke, shadow)
    e, dx, dy, stroke, shadow = best
    for ddx in np.arange(-0.5, 0.51, 0.25):
        for ddy in np.arange(-0.5, 0.51, 0.25):
            e2 = err(dx + ddx, dy + ddy, stroke, shadow)
            if e2 < best[0]:
                best = (e2, dx + ddx, dy + ddy, stroke, shadow)
    return best, color


def replace(path, out, items):
    arr = np.asarray(Image.open(path).convert("RGB")).astype(float)
    for old, new, box in items:
        (e, dx, dy, stroke, shadow), color = fit(arr, old, box)
        x0, y0, x1, y1 = box
        new_w = ImageFont.truetype(FONT, SIZE * SS).getlength(new) / SS
        right = max(x1, int(x0 + dx + new_w) + 2)
        bg = clean(arr, (x0 - 2, y0 - 1, right + 2, y1 + 1))
        region = (x0 - 4, y0 - 4, right + 6, y1 + 4)
        bg[region[1]:region[3], region[0]:region[2]] = draw(bg, new, x0 + dx, y0 + dy, region, color, stroke, shadow)
        arr = bg
        print(f"{old!r} -> {new!r}: err={e:.1f} dx={dx} dy={dy} stroke={stroke} shadow={shadow} "
              f"color={tuple(int(c) for c in color)} width {x1 - x0}->{new_w:.0f}")
    Image.fromarray(arr.clip(0, 255).astype(np.uint8)).save(out, optimize=True)


if __name__ == "__main__":
    items = []
    for spec in sys.argv[3:]:
        old, new, box = spec.split("|")
        items.append((old, new, tuple(int(v) for v in box.split(","))))
    replace(sys.argv[1], sys.argv[2], items)
