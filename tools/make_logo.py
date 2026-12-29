"""The PWui Forever logo, in the Forever addons' family style: PWUI above, a glowing blue medallion with an elite's unit
frame as one bold sign (a golden dragon round a portrait with a helmet, a health bar and a mana bar), FOREVER below. Drawn
entirely in code; no other image is used. Method and sizes as in PortalForever/tools/make_logo.py.

    python tools/make_logo.py

Output:
    media/PWuiForever_logo.png       800x800, with the title
    media/PWuiForever_logo-400.png   400x400
    PWuiForever/Media/Logo.tga       128x128 game icon (the emblem only): window, addon list
    media/icon_preview.png           the icon at twice its size
"""
import math
import os

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MEDIA = os.path.join(ROOT, "media")
S = 4                       # the 400 px design is drawn at 1600
W = 400 * S
FONTS = os.path.join(os.environ.get("WINDIR", r"C:\Windows"), "Fonts")
CX, CY, R = 200, 206, 104   # the emblem's middle and radius (at 400)


def P(v):
    return v * S


def font(name, size):
    return ImageFont.truetype(os.path.join(FONTS, name), P(size))


def solid(color):
    return Image.new("RGB", (W, W), color)


def vgrad(stops, top, bottom):
    """A vertical gradient from top to bottom; the end colours outside."""
    img = Image.new("RGB", (1, W))
    for y in range(W):
        t = 0.0 if y <= top else 1.0 if y >= bottom else (y - top) / (bottom - top)
        for i in range(len(stops) - 1):
            p0, c0 = stops[i]
            p1, c1 = stops[i + 1]
            if p0 <= t <= p1:
                k = (t - p0) / (p1 - p0) if p1 > p0 else 0
                img.putpixel((0, y), tuple(round(a + (b - a) * k) for a, b in zip(c0, c1)))
                break
    return img.resize((W, W), Image.NEAREST)


def radial(center, radius, inner, outer, power=1.0):
    small = 256
    img = Image.new("RGB", (small, small))
    px = img.load()
    cx, cy, rr = center[0] / 400 * small, center[1] / 400 * small, radius / 400 * small
    for y in range(small):
        for x in range(small):
            t = min(1.0, math.hypot(x - cx, y - cy) / rr) ** power
            px[x, y] = tuple(round(a + (b - a) * t) for a, b in zip(inner, outer))
    return img.resize((W, W), Image.BICUBIC)


def circle(r, cx=CX, cy=CY):
    m = Image.new("L", (W, W), 0)
    ImageDraw.Draw(m).ellipse((P(cx - r), P(cy - r), P(cx + r), P(cy + r)), fill=255)
    return m


def ring(r_out, r_in, cx=CX, cy=CY):
    return ImageChops.subtract(circle(r_out, cx, cy), circle(r_in, cx, cy))


def grow(mask, px):
    return mask.filter(ImageFilter.GaussianBlur(P(px) / 2)).point(lambda v: 255 if v > 24 else 0) \
        .filter(ImageFilter.GaussianBlur(S / 2))


def blur(mask, px):
    return mask.filter(ImageFilter.GaussianBlur(P(px)))


def put(base, mask, fill, opacity=255):
    if opacity < 255:
        mask = mask.point(lambda v: v * opacity // 255)
    base.paste(fill if isinstance(fill, Image.Image) else solid(fill), (0, 0), mask)


def glow(base, mask, color, strength=1.0):
    """Adds light (screen blending)."""
    layer = Image.new("RGB", (W, W), (0, 0, 0))
    layer.paste(solid(color), (0, 0), mask.point(lambda v: min(255, int(v * strength))))
    return ImageChops.screen(base, layer)


def drop_shadow(base, mask, dy=4, size=5, opacity=190):
    sh = ImageChops.offset(blur(mask, size), 0, round(P(dy)))
    put(base, sh, (0, 0, 0), opacity)


def polygon(points):
    m = Image.new("L", (W, W), 0)
    ImageDraw.Draw(m).polygon([(P(x), P(y)) for x, y in points], fill=255)
    return m


# ---------------- the background ----------------
img = radial((200, 190), 300, (40, 36, 48), (6, 6, 9), power=1.2)
img = glow(img, blur(circle(R + 30), 26), (20, 70, 150), 0.55)

# ---------------- the medallion (as the other Forever addons') ----------------
drop_shadow(img, circle(R + 2), dy=6, size=8, opacity=200)
img = glow(img, blur(ring(R + 6, R - 8), 7), (80, 180, 255), 1.0)
put(img, circle(R + 1), (10, 18, 34))
put(img, ring(R + 1, R - 2), vgrad([(0, (255, 238, 176)), (1, (140, 92, 26))], P(CY - R), P(CY + R)))
put(img, ring(R - 2, R - 15), vgrad([(0, (200, 236, 255)), (0.4, (92, 160, 236)), (1, (22, 52, 118))],
                                    P(CY - R), P(CY + R)))
img = glow(img, blur(ring(R - 4, R - 13), 2), (90, 190, 255), 0.6)
dots = Image.new("L", (W, W), 0)
dd = ImageDraw.Draw(dots)
for i in range(16):
    a = math.radians(i * 22.5)
    x, y = CX + (R - 8.5) * math.cos(a), CY + (R - 8.5) * math.sin(a)
    big = 3.4 if i % 4 == 0 else 2.2
    dd.polygon([(P(x + big * math.cos(a)), P(y + big * math.sin(a))),
                (P(x - big * 0.6 * math.sin(a)), P(y + big * 0.6 * math.cos(a))),
                (P(x - big * math.cos(a)), P(y - big * math.sin(a))),
                (P(x + big * 0.6 * math.sin(a)), P(y - big * 0.6 * math.cos(a)))], fill=255)
put(img, grow(dots, 1), (40, 24, 6))
put(img, dots, vgrad([(0, (255, 240, 180)), (1, (196, 140, 50))], P(CY - R), P(CY + R)))
put(img, ring(R - 15, R - 19), vgrad([(0, (255, 236, 170)), (1, (150, 100, 30))], P(CY - R), P(CY + R)))
put(img, circle(R - 19), radial((CX, CY - 18), R - 10, (70, 160, 255), (8, 28, 84), power=0.9))
img = glow(img, blur(ring(R - 19, R - 27), 3), (110, 200, 255), 0.75)


# ---------------- shapes and metal ----------------
def rrect(x0, y0, x1, y1, r):
    m = Image.new("L", (W, W), 0)
    ImageDraw.Draw(m).rounded_rectangle((P(x0), P(y0), P(x1), P(y1)), radius=P(r), fill=255)
    return m


def curve(a, b, c, n=16):
    """From a to c, bent towards b."""
    return [tuple((1 - t) ** 2 * p + 2 * (1 - t) * t * q + t * t * r for p, q, r in zip(a, b, c))
            for t in (i / n for i in range(n + 1))]


def soften(z, s):
    r = max(1, int(s * 2.5))
    k = np.exp(-(np.arange(-r, r + 1) / s) ** 2 / 2)
    k /= k.sum()
    for axis in (0, 1):
        z = sum(w * np.roll(z, i, axis) for w, i in zip(k, range(-r, r + 1)))
    return z


def depth(shape, n):
    """How deep in the shape every pixel is, up to n: worn off a pixel at a time, as a cross and as a square by turns."""
    d, m = np.zeros(shape.shape, np.float32), shape.copy()
    for i in range(n):
        d += m
        q = m & np.roll(m, 1, 0) & np.roll(m, -1, 0) & np.roll(m, 1, 1) & np.roll(m, -1, 1)
        if i % 5 in (1, 3):
            for a in (1, -1):
                for b in (1, -1):
                    q = q & np.roll(np.roll(m, a, 0), b, 1)
        m = q
    return d


def metal(mask, stops, bevel=5.0, base=0.5):
    """The colours of a bevelled piece: round over `bevel` units from its edge, lit from the top left."""
    h = W // 2
    u = h / 400
    shape = np.asarray(mask.resize((h, h), Image.BOX), float) / 255 > 0.5
    t = np.clip(depth(shape, int(bevel * u) + 2) / u / bevel, 0, 1)
    z = soften(np.sqrt(1 - (1 - t) ** 2) * bevel, u)
    gy, gx = np.gradient(z, 1 / u)
    lx, ly, lz = -0.5, -0.75, 0.62
    length = math.sqrt(lx * lx + ly * ly + lz * lz)
    light = (lz - gx * lx - gy * ly) / np.sqrt(gx ** 2 + gy ** 2 + 1) / length
    v = np.clip(base + (light - lz / length) * 0.95, 0, 1)
    at_, colors = np.array([p for p, _ in stops]), np.array([c for _, c in stops], float)
    ramp = np.stack([np.interp(np.linspace(0, 1, 256), at_, colors[:, i]) for i in range(3)], 1)
    return Image.fromarray(ramp[(v * 255).astype(int)].astype("uint8"), "RGB").resize((W, W), Image.BICUBIC)


EDGE = (26, 14, 4)
GOLD = [(0, (74, 40, 8)), (0.25, (150, 90, 22)), (0.5, (226, 164, 56)), (0.72, (252, 214, 110)), (0.9, (255, 244, 196)), (1, (255, 255, 240))]
STEEL = [(0, (20, 24, 40)), (0.4, (96, 108, 134)), (0.65, (176, 190, 214)), (1, (255, 255, 255))]
HORN = [(0, (60, 40, 20)), (0.5, (212, 186, 136)), (1, (255, 252, 236))]
SKIN = [(0, (40, 14, 8)), (0.4, (120, 48, 18)), (0.65, (186, 92, 34)), (1, (250, 190, 110))]
GREEN = [(0, (8, 74, 16)), (0.45, (44, 190, 50)), (0.75, (120, 240, 96)), (1, (240, 255, 210))]
BLUE = [(0, (8, 22, 104)), (0.45, (36, 98, 244)), (0.75, (110, 170, 255)), (1, (230, 242, 255))]


def piece(mask, stops, bevel=5.0, edge=2.4, shadow=True, base=0.5):
    if shadow:
        drop_shadow(img, grow(mask, edge), dy=3.5, size=4, opacity=200)
    put(img, grow(mask, edge), EDGE)
    put(img, mask, metal(mask, stops, bevel, base))


# ---------------- the emblem: the unit frame of an elite, a golden dragon round the portrait ----------------
OX, OY, OR = 166, 213, 46    # the portrait: middle and outer radius; all of the emblem is measured from its middle


def at(points):
    return [(OX + x, OY + y) for x, y in points]


def pol(r, a):
    return r * math.cos(math.radians(a)), r * math.sin(math.radians(a))


# the two bars in their plate, with cut corners at the far end
img = glow(img, blur(ImageChops.lighter(circle(62, OX, OY), rrect(OX + 26, OY - 28, OX + 130, OY + 32, 10)), 12), (120, 200, 255), 0.55)
piece(polygon(at([(16, -28), (112, -28), (126, -14), (126, 18), (112, 32), (16, 32)])), GOLD, 5, 2.8)
room = polygon(at([(16, -22), (109.5, -22), (120, -11.5), (120, 15.5), (109.5, 26), (16, 26)]))
put(img, grow(room, 1), EDGE)
put(img, room, (12, 11, 16))


def bar(y, high, full, stops):
    seat = ImageChops.multiply(room, rrect(OX + 16, OY + y, OX + 140, OY + y + high, 0))
    fill = ImageChops.multiply(seat, rrect(0, 0, OX + full, 400, 0))
    put(img, seat, (22, 20, 26))
    put(img, fill, metal(fill, stops, 7))
    put(img, ImageChops.multiply(fill, rrect(0, OY + y + 1.5, 400, OY + y + high * 0.36, 0)), (255, 255, 255), 70)


bar(-22, 27, 97, GREEN)
bar(10, 16, 140, BLUE)
put(img, ImageChops.multiply(room, rrect(OX + 16, OY + 5, OX + 140, OY + 10, 0)), EDGE)
put(img, ImageChops.multiply(room, rrect(OX + 16, OY + 6, OX + 140, OY + 9, 0)), (214, 154, 54))

# the wing: skin between four bones, its edge in arches
TIPS = [(-16, -104), (-54, -96), (-78, -66), (-74, -28)]
skin = curve((-8, -36), (-8, -74), TIPS[0])
for a, b in zip(TIPS, TIPS[1:]):
    skin += curve(a, ((a[0] + b[0]) * 0.31 - 16 * 0.38, (a[1] + b[1]) * 0.31 - 36 * 0.38), b)
skin += curve(TIPS[3], (-48, -34), (-38, -8))
piece(polygon(at(skin)), SKIN, 10, 2.8, base=0.42)
for tip, bend in zip(TIPS, ((-10, -76), (-32, -72), (-50, -54), (-50, -32))):
    line = curve((-14, -32), bend, tip, 24)
    up, down = [], []
    for i, (x, y) in enumerate(line):
        x0, y0 = line[max(0, i - 1)]
        x1, y1 = line[min(24, i + 1)]
        n = math.hypot(x1 - x0, y1 - y0) or 1
        w = 4.25 * (1 - (i / 24) ** 1.6 * 0.85)
        up.append((x + (y1 - y0) / n * w, y - (x1 - x0) / n * w))
        down.append((x - (y1 - y0) / n * w, y + (x1 - x0) / n * w))
    piece(polygon(at(up + down[::-1])), GOLD, 3.5, 1.6, shadow=False)

# the body round the left of the portrait, thin towards the tail, with spikes and scales
TAIL, NECK = 58, 272         # degrees, clockwise from the right


def thick(a):
    return 3 + 13 * math.sin(math.pi * (a - TAIL) / (NECK - TAIL) * 0.62) ** 1.1


spikes = Image.new("L", (W, W), 0)
for a, high in ((92, 8), (112, 10), (132, 12), (152, 13)):
    r = OR + thick(a)
    spikes = ImageChops.lighter(spikes, polygon(at([pol(r - 3, a - 9), pol(r + high, a + 9), pol(r - 3, a + 8)])))
piece(spikes, GOLD, 4, 2.2)
body = polygon(at([pol(OR + thick(a), a) for a in range(TAIL, NECK + 1, 3)] + [pol(OR - 7, a) for a in range(NECK, TAIL - 1, -3)]))
tail = polygon(at(curve(pol(OR + 2, 60), (42, 44), (58, 38)) + [(68, 32), (64, 44)] + curve((60, 46), (36, 56), pol(OR + 7, 76))))
piece(ImageChops.lighter(body, tail), GOLD, 8)
for a in range(96, 262, 11):
    x, y = at([pol(OR + thick(a) * 0.5 + 1, a)])[0]
    s = thick(a) * 0.34
    put(img, ImageChops.subtract(circle(s, x, y), circle(s * 1.02, x + 1.5, y + 1.7)), (96, 54, 10), 190)

# the ring, and a helmet with light in its slit
piece(circle(OR, OX, OY), GOLD, 6, 2.6)
put(img, circle(OR - 7.4, OX, OY), EDGE)
put(img, circle(OR - 9, OX, OY), radial((OX, OY - 8), 36, (70, 140, 235), (6, 14, 44)))


def both(points):
    """A shape and its mirror image on the other side of the portrait's middle."""
    return ImageChops.lighter(polygon(at(points)), polygon(at([(-x, y) for x, y in points])))


piece(both(curve((0, -20), (20.2, -20), (21.8, 3.5)) + curve((21.8, 3.5), (21.8, 19.4), (13.4, 27.8))
           + [(4.2, 33.7), (2.5, 25.3), (0, 23.6)]), STEEL, 9, 2, shadow=False)
slit = both([(0, 4.3), (16, 1.8), (15.1, 10.2), (4.2, 12.7), (3.4, 25.3), (0, 26.2)])
put(img, grow(slit, 1.4), (6, 8, 16))
put(img, slit, (150, 236, 255))
img = glow(img, blur(slit, 2.6), (70, 200, 255), 1.0)

# the head over the top of the ring, looking along the bars
piece(polygon(at(curve((-2, -56), (-20, -57), (-42, -77)) + curve((-42, -77), (-16, -73), (6, -65)))), HORN, 4, 2)
piece(polygon(at(curve((8, -64), (-10, -69), (-30, -95)) + curve((-30, -95), (0, -85), (16, -71)))), HORN, 4, 2)
piece(polygon(at([(0, -51), (16, -47), (38, -41), (44, -44), (41, -36), (26, -31), (6, -33), (-10, -41)])), GOLD, 5, 2.2)
piece(polygon(at(curve((-28, -35), (-22, -59), (2, -67)) + [(14, -72)] + curve((22, -67), (38, -65), (50, -57))
                 + [(54, -51), (49, -47), (44, -49), (41, -43), (36, -49), (30, -44), (25, -50), (16, -48), (8, -39), (-2, -35), (-12, -29)])),
      GOLD, 7)
put(img, polygon(at([(4, -61), (20, -64), (27, -59), (16, -58)])), (92, 50, 10), 220)
eye = polygon(at([(10, -57.5), (22, -59.5), (18.5, -53), (12.5, -52.5)]))
put(img, grow(eye, 1.2), EDGE)
put(img, eye, (255, 90, 40))
img = glow(img, blur(eye, 2), (255, 90, 30), 1.0)
put(img, circle(1.5, *at([(46, -54.5)])[0]), EDGE)

emblem = img.copy()          # without the titles, for the game icon

# ---------------- the titles (as the other Forever addons') ----------------
TITLE_FONT = "FELIXTI.TTF"  # Felix Titling
WEIGHT = 1.2
SPACING = 3


def title(base, word, baseline, big, small, max_width=372):
    """Capitals, the first of each word a bit larger; gold with a dark edge and a shadow."""
    stroke = round(P(WEIGHT))
    first = [i == 0 or word[i - 1] == " " for i in range(len(word))]
    while True:
        fb, fs = font(TITLE_FONT, big), font(TITLE_FONT, small)
        width = sum((fb if first[i] else fs).getlength(ch) for i, ch in enumerate(word)) + P(SPACING) * (len(word) - 1) + 2 * stroke
        if width <= P(max_width):
            break
        big, small = big * 0.97, small * 0.97
    m = Image.new("L", (W, W), 0)
    d = ImageDraw.Draw(m)
    x = (W - width) / 2 + stroke
    for i, ch in enumerate(word):
        f = fb if first[i] else fs
        d.text((x, P(baseline)), ch, font=f, fill=255, anchor="ls", stroke_width=stroke, stroke_fill=255)
        x += f.getlength(ch) + P(SPACING)
    cap_top = P(baseline) + fb.getbbox(word[0], anchor="ls")[1]
    outer = grow(m, 5)
    drop_shadow(base, outer, dy=4, size=4, opacity=230)
    put(base, outer, (26, 14, 4))
    put(base, grow(m, 2.2), vgrad([(0, (255, 226, 140)), (1, (120, 74, 18))], cap_top, P(baseline)))
    fill = vgrad([(0, (255, 252, 226)), (0.42, (250, 214, 110)), (0.55, (214, 156, 52)), (1, (150, 90, 22))],
                 cap_top, P(baseline))
    put(base, m, fill)
    top_light = ImageChops.subtract(m, ImageChops.offset(m, 0, round(P(1.6))))
    put(base, top_light, (255, 255, 240), 150)


title(img, "PWUI", 92, 62, 54)
title(img, "FOREVER", 362, 62, 54)

os.makedirs(MEDIA, exist_ok=True)
img.resize((800, 800), Image.LANCZOS).save(os.path.join(MEDIA, "PWuiForever_logo.png"), optimize=True)
img.resize((400, 400), Image.LANCZOS).save(os.path.join(MEDIA, "PWuiForever_logo-400.png"), optimize=True)


# ---------------- the game icon ----------------
def write_tga(path, image):
    """32 bit, uncompressed, top left first (0x28), BGRA: what the game reads."""
    rgba = image.convert("RGBA")
    w, h = rgba.size
    header = bytearray(18)
    header[2] = 2
    header[12:14] = w.to_bytes(2, "little")
    header[14:16] = h.to_bytes(2, "little")
    header[16] = 32
    header[17] = 0x28
    r, g, b, a = rgba.split()
    with open(path, "wb") as f:
        f.write(bytes(header) + Image.merge("RGBA", (b, g, r, a)).tobytes())


half = R + 16                # the emblem and its light fill the square
box = tuple(round(P(v)) for v in (CX - half, CY - half - 4, CX + half, CY + half - 4))
icon = emblem.crop(box).resize((128, 128), Image.LANCZOS)
os.makedirs(os.path.join(ROOT, "PWuiForever", "Media"), exist_ok=True)
write_tga(os.path.join(ROOT, "PWuiForever", "Media", "Logo.tga"), icon)
icon.resize((256, 256), Image.NEAREST).save(os.path.join(MEDIA, "icon_preview.png"))
print("ok")
