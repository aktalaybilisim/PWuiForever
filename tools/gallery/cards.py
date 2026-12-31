"""PWui Forever's picture cards (CurseForge page and gallery): 1120x560, four of them moving. See gallery.py.

Everything shown is a real picture of the game with the addon in it (.private/shots, not in the repo: they hold names).
The character's name is taken out of each and "Player" written in its place (named()). src/ keeps the crops.
"""
import os
import sys

sys.dont_write_bytecode = True
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

import game_art

from gallery import NOTE, ROOT, SRC, Film, card, mouse, part, path, red, render

SHOTS = os.path.join(ROOT, ".private", "shots")
os.makedirs(SRC, exist_ok=True)


# ---- crops ---------------------------------------------------------------------------------------------------------
def shot(name):
    p = os.path.join(SHOTS, name + ".png")
    return Image.open(p).convert("RGB") if os.path.exists(p) else None


def trim(im):
    return im.crop((0, 6, im.width, im.height))  # (the strip of sky above the window)


def keep(im, name, sharpen=0):
    if sharpen:
        im = im.resize((round(im.width * sharpen), round(im.height * sharpen)), Image.LANCZOS).filter(ImageFilter.UnsharpMask(2, 70, 2))
    if name.endswith(".jpg"):
        im.convert("RGB").save(os.path.join(SRC, name), quality=92, optimize=True)
    else:
        im.save(os.path.join(SRC, name + ".png"))


def text_on(im, box, colour, words, size, ground=None, calm=False):
    """The words of a box taken out, `words` written there in the game's font. The ground is what stands left and right of
    the words (a bar's own gradient), or the column `ground`. calm: a few pixels together, where one of them is grainy."""
    x0, y0, x1, y1 = box
    px, old = im.load(), im.copy().load()
    mean = lambda xs, y: tuple(sum(old[x, y + d][i] for x in xs for d in (-1, 0, 1)) / (3.0 * len(xs)) for i in range(3))
    for y in range(y0, y1):
        a, b = px[x0 - 1, y], px[x1, y]
        if ground is not None:
            a = b = px[ground, y]
        if calm:
            a, b = mean(range(x0 - 4, x0), y), mean(range(x1, x1 + 4), y)
        for x in range(x0, x1):
            u = (x - x0) / float(x1 - x0)
            px[x, y] = tuple(round(p + (q - p) * u) for p, q in zip(a, b))
    if not words:
        return
    k, font = 6, ImageFont.truetype(os.path.join(SRC, "_name.ttf"), size * 6)
    layer = Image.new("L", ((x1 - x0) * k, (y1 - y0) * k))
    d = ImageDraw.Draw(layer)
    d.text((layer.width // 2, layer.height // 2), words, 255, font, "mm")
    glyphs = layer.resize((x1 - x0, y1 - y0), Image.LANCZOS)
    shade = layer.filter(ImageFilter.MaxFilter(11)).resize((x1 - x0, y1 - y0), Image.LANCZOS)
    im.paste((0, 0, 0), (x0 + 1, y0 + 1), glyphs)
    im.paste((0, 0, 0), (x0, y0), shade.point(lambda v: int(v * .75)))
    im.paste(colour, (x0, y0), glyphs)


def named(im):
    """A picture whose upper left corner is at (390, 535) of the screen: the player's frame stands at the same place in all"""
    text_on(im, (146, 41, 284, 60), (255, 255, 255), "Player", 14)
    return im


LOOKS = [("dark", "Forever dark"), ("bronze", "Forever bronze"), ("night", "Night blue"), ("blood", "Blood red"), ("fel", "Fel green"),
         ("own", "The game's own")]
FACES = [("joined", "Joined"), ("square", "Square"), ("medal", "Medallion"), ("jewel", "Jewel"), ("vine", "Vine"), ("big", "Square, at 150%")]
ELITE = [("none", "None"), ("gold", "Gold"), ("wgold", "Winged gold"), ("silver", "Silver"), ("wsilver", "Winged silver")]
HUD = (0, 0, 884, 375)

if shot("h_dark"):
    # the screen: the world from one picture, the frames and bars from another of the same place
    world, hud = shot("scene"), named(shot("h_dark"))
    hud.paste(shot("b_pirate").crop((0, 90, 738, 249)), (145, 215))  # (the bars while the target was in range)
    top = round((535 - 330) * 1.31868)
    out = Image.new("RGB", (884, top + 375))
    out.paste(world.crop((66, round((330 - 60) * 1.31868), 950, round((600 - 60) * 1.31868))), (0, 0))
    soft = Image.new("L", hud.size, 255)
    for y in range(24):
        ImageDraw.Draw(soft).line([(0, y), (884, y)], fill=round(255 * y / 24))
    ImageDraw.Draw(soft).rectangle([0, 0, 320, 24], fill=255)
    out.paste(hud, (0, top), soft)
    keep(out, "screen.jpg")
    for n, _ in LOOKS:
        keep(named(shot("h_" + n)).crop((0, 0, 560, 375)), "hud_%s.jpg" % n)
    for n, _ in ELITE:
        keep(named(shot("e_" + n)), "elite_%s" % n, 2)
    keep(named(shot("p_none")).crop((0, 0, 330, 138)), "elite_dark", 2)
    for n in ("p_none", "p_line", "p_border", "p_150", "p_200"):
        im = named(shot(n))
        keep(im.crop((0, 0, 316, 132)), n, 2)
        keep(im.crop((134, 34, 300, 100)), n + "_near", 3)
    keep(named(shot("p_none")).crop((585, 0, 871, 138)), "target", 2)
    keep(shot("e_class").crop((0, 0, 126, 138)), "classicon", 2)
    keep(world.crop((100, 60, 992, 700)), "bg_bluff.jpg")
    # windows: the game's own on the left, dark on the right
    keep(trim(shot("t_own")), "talents_own.jpg")
    keep(trim(shot("t_dark")), "talents_dark.jpg")
    keep(shot("s_dark").crop((0, 0, 655, 822)), "spellbook.jpg")
    im = shot("char").crop((0, 0, 730, 570))
    text_on(im, (300, 22, 460, 42), (255, 209, 0), "Player", 14, 292)
    keep(im, "character.jpg")
    # the minimap, without the coordinates under it
    for n in ("round", "pirate", "ring", "stud", "classic"):
        keep(shot("m_" + n).crop((229, 46, 430, 246) if n == "round" else (210, 50, 430, 242)), "map_" + n, 2)
    im = shot("m_pirate").crop((0, 0, 430, 246))
    keep(im, "box_open", 2)
    keep_right = im.crop((208, 0, 430, 246))
    x0, y0, x1, y1 = 48, 49, 209, 174  # the sky where the box was: from what is round it, softly
    px = im.load()
    far = [px[208, y] if y < 53 or y > 84 else None for y in range(im.height)]
    for y in range(53, 85):
        far[y] = tuple(round(p + (q - p) * (y - 52) / 33.0) for p, q in zip(far[52], far[85]))
    mean = lambda c: tuple(sum(v[i] for v in c) / len(c) for i in range(3))
    left = [mean([px[x, min(245, max(0, y + d))] for x in range(38, 46) for d in range(-4, 5)]) for y in range(im.height)]
    right = [mean([far[min(200, max(48, y + d))] for d in range(-6, 7)]) for y in range(im.height)]
    low = [mean([px[min(208, max(0, x + d)), 178] for d in range(-6, 7)]) for x in range(im.width)]
    for y in range(y0, y1):
        v = max(0, (y - 110) / float(y1 - 110))
        for x in range(x0, x1):
            u = (x - x0) / float(x1 - x0)
            c = [p + (q - p) * u for p, q in zip(left[y], right[y])]
            px[x, y] = tuple(round(p + (q - p) * v * v) for p, q in zip(c, low[x]))
    im.paste(keep_right, (208, 0))
    keep(im, "box_shut", 2)
    # bars: the numbers on the experience bar
    keep(shot("xp").crop((250, 0, 700, 29)), "xp", 3)
    # buttons: the same row in each frame, and the same row out of range
    for n, src, dx, dy in (("forever", "h_dark", 0, 0), ("classic", "b_classic", 145, 125), ("pirate", "b_pirate", 145, 125), ("bare", "h_nobtn", 0, 0)):
        keep(shot(src).crop((158 - dx, 324 - dy, 446 - dx, 375 - dy)), "row_" + n, 2)
    keep(shot("b_pirate").crop((205, 150, 495, 248)), "near", 2)
    keep(shot("h_pirate").crop((350, 275, 640, 373)), "far", 2)
    for i in range(12):
        x = 162 + round(47.72 * i)
        keep(shot("b_pirate").crop((x - 145, 154, x - 102, 197)), "key%d" % i, 2)
    # settings
    im, part_of = shot("f_look"), shot("f_portrait")  # (the tabs; the page itself; its lower half with a theme picked, below the tooltip)
    part_of.paste(shot("f_portrait_jewel").crop((0, 20, 646, 284)), (18, 136))
    im.paste(part_of.crop((0, 8, 676, 400)), (12, 114))
    keep(im.crop((10, 74, 688, 504)), "set_look", 1.5)
    keep(shot("skins").crop((26, 112, 686, 292)), "set_looks", 1.5)

# The portrait themes: where the name stands in each (it is in the middle of what the portrait leaves of the bar)
if shot("s_joined"):
    for n, box in (("joined", (119, 34, 246, 52)), ("square", (111, 34, 240, 52)), ("medal", (119, 34, 246, 52)), ("jewel", (119, 34, 246, 52)),
                   ("vine", (113, 34, 242, 52)), ("big", (126, 42, 254, 60))):
        im = shot("s_" + n)
        text_on(im, box, (255, 255, 255), "Player", 14, calm=True)
        keep(im, "face_" + n, 2)

# The party: two members, both out of range, so faded over the background behind them. The first is shown as it is in range.
# What lies outside the background's round corners is cut away, and what shone through it left of the portraits.
if shot("g_two"):
    im, seen, under = shot("g_two"), .45, (63, 45, 34)
    px = im.load()
    for y in range(6, 156):
        for x in range(3):
            px[x, y] = px[x, 88 + y % 8]  # (the line at the left, from between the two)
        for x in range(3, 36):
            u = max(0.0, min(1.0, (((x - 36) ** 2 + (y - (46 if y < 84 else 123)) ** 2) ** .5 - 32.5) / 3.0))
            px[x, y] = tuple(round(a + (b - a) * u) for a, b in zip(px[x, y], under))
    for y in range(8, 80):
        for x in range(3, 192):
            p = px[x, y]
            off = max(abs(a - b) for a, b in zip(p, under))
            if off > 5:  # (the background itself is not faded, only grainy)
                u = min(1.0, (off - 5) / 8.0)
                px[x, y] = tuple(max(0, min(255, round(a + ((a - (1 - seen) * b) / seen - a) * u))) for a, b in zip(p, under))
    for y, words, colour in ((26, "Priest", 255), (103, "Druid", 165)):
        text_on(im, (84, y, 160, y + 17), (colour,) * 3, words, 14, calm=True)
    big = im.resize((im.width * 3, im.height * 3), Image.LANCZOS).filter(ImageFilter.UnsharpMask(2, 60, 3))
    k = 4
    hole = Image.new("L", (big.width * k, big.height * k))
    ImageDraw.Draw(hole).rounded_rectangle((0, 0, hole.width - 1, hole.height - 1), 30 * 3 * k, 255, corners=(False, True, True, False))
    big.putalpha(hole.resize(big.size, Image.LANCZOS))
    keep(big, "party")

# The settings in Edit Mode: the window is half see-through, with chat behind it. Only the lines of the window stay.
if shot("ed_player"):
    im = shot("ed_player")
    LINES = [(155, 20, 285, 46), (22, 58, 235, 86), (22, 98, 418, 124), (26, 142, 230, 174), (26, 196, 400, 230), (185, 285, 250, 306), (22, 314, 420, 346),
             (22, 354, 305, 384), (22, 392, 210, 422), (22, 430, 142, 465), (146, 432, 420, 460), (22, 468, 142, 504), (146, 470, 420, 498), (22, 508, 98, 536),
             (146, 510, 420, 536), (22, 546, 265, 576), (22, 584, 268, 614), (22, 624, 145, 652), (146, 620, 372, 654), (22, 660, 196, 690), (152, 706, 284, 732),
             (148, 746, 290, 772), (28, 778, 230, 808), (34, 832, 405, 862)]
    TICKS = [354, 392, 546, 584, 660]
    out, solid = Image.new("RGB", im.size, (9, 11, 14)), Image.new("L", im.size)
    d = ImageDraw.Draw(solid)
    for b in LINES:
        d.rectangle(b, fill=1)
    sp, ip, op = solid.load(), im.load(), out.load()
    for y in range(im.height):
        for x in range(im.width):
            if sp[x, y]:
                r, g, b = ip[x, y]
                # a line keeps what is bright or warm (letters, gold, bronze, red); the blue and green behind it go
                a = max(0, min(1, (max(r, g, b) - 88) / 50.0)) if b >= r - 6 else max(0, min(1, (max(r, g, b) - 26) / 24.0))
                if 26 <= x <= 50 and any(0 <= y - t < 30 for t in TICKS):
                    a = 1
                op[x, y] = tuple(round(q + (p - q) * a) for p, q in zip((r, g, b), (9, 11, 14)))
    keep(out.crop((14, 276, 426, 700)), "edit_pwui", 1.5)

# The cast bars, out of the game's own pieces, laid as CastBar.lua lays them: its look "box" in the dark theme.
# (src/cast_holy.png is a real one, out of the game.)
CASTS = {  # file: (words, icon, spell or its icon's, colour, picture of the school and the strip of it, how full, seconds, width, height, shield)
    "cast_fire": ("Fireball", 133, (0.92, 0.36, 0.08), "talents-background-warlock-destruction", (0.42, 0.97, 0.02, 0.14), 0.68, "1.1", 208, 23, False),
    "cast_frost": ("Frostbolt", 116, (0.22, 0.55, 0.92), None, None, 0.45, "1.6", 208, 23, False),
    "cast_shadow": ("Shadow Bolt", 686, (0.50, 0.25, 0.76), None, None, 0.74, "0.7", 208, 23, False),
    "cast_stop": ("Healing Wave", 331, (0.98, 0.64, 0.10), None, None, 0.60, "0.8", 126, 17, False),
    "cast_steady": ("Hearthstone", 8690, (0.62, 0.62, 0.66), None, None, 0.60, "4.0", 126, 17, True),
}


def cast(words, icon, colour, scene, strip, full, left, wide, high, shield):
    k, edge, gap, inner = 8, 2, 2, high - 4
    cell = inner + gap
    out = Image.new("RGBA", (wide * k, high * k))
    src = lambda n: Image.open(os.path.join(SRC, n + ".png")).convert("RGBA")

    def tint(im, c, alpha=1.0, grey=False):
        a = np.asarray(im).astype(float)
        if grey:
            a[..., :3] = a[..., :3].dot([0.3, 0.59, 0.11])[..., None]
        a[..., :3] *= c
        a[..., 3] *= alpha
        return Image.fromarray(a.clip(0, 255).astype("uint8"), "RGBA")

    def at(im, x, y, w, h, add=False):
        size, to = (max(1, round(w * k)), max(1, round(h * k))), (round(x * k), round(y * k))
        im = im.resize(size, Image.LANCZOS)
        if not add:
            return out.alpha_composite(im, to)
        base = np.asarray(out.crop((to[0], to[1], to[0] + size[0], to[1] + size[1]))).astype(float)
        a = np.asarray(im).astype(float)
        base[..., :3] += a[..., :3] * a[..., 3:] / 255
        out.paste(Image.fromarray(base.clip(0, 255).astype("uint8"), "RGBA"), to)

    x, w = edge + cell, wide - 2 * edge - cell
    on = w * full
    at(tint(src("cast_ground"), 0.24, grey=True), x, edge, w, inner)
    if scene:
        im = src(scene)
        im = im.crop((round(strip[0] * im.width), round(strip[2] * im.height), round(strip[1] * im.width), round(strip[3] * im.height)))
        at(tint(im, 1, 0.8), x, edge, w, inner)
    elif not shield:
        at(tint(src("cast_fill"), colour, 0.34), x, edge, w, inner)
    at(tint(src("cast_fill"), colour), x, edge, on, inner)
    if scene:
        at(tint(im.crop((0, 0, round(im.width * full), im.height)), 1, 0.7), x, edge, on, inner, True)
    dark = np.zeros((4, 256, 4))
    dark[..., 3] = 255 * 0.42 * (1 - np.arange(256) / 255.0)
    at(Image.fromarray(dark.astype("uint8"), "RGBA"), x, edge, on, inner)
    at(src("cast_over"), x, edge, w, inner * 0.22)
    at(src("cast_under"), x, edge + inner * 0.78, w, inner * 0.22)
    at(tint(src("cast_light"), [0.45 + c * 0.55 for c in colour], grey=True), x + on - inner * 0.2, edge, inner * 0.4, inner, True)
    at(src(icon), edge, edge, inner, inner)
    metal = tint(src("cast_metal"), 0.3, grey=True)
    cut, aw, ah = 5, metal.width, metal.height
    for x0, x1, px, pw in ((0, cut, 0, cut), (cut, aw - cut, cut, wide - 2 * cut), (aw - cut, aw, wide - cut, cut)):
        for y0, y1, py, ph in ((0, cut, 0, cut), (cut, ah - cut, cut, high - 2 * cut), (ah - cut, ah, high - cut, cut)):
            if px != cut or py != cut:
                at(metal.crop((x0, y0, x1, y1)), px, py, pw, ph)
    at(metal.crop((0, 6, 3, 10)), edge + inner - 0.25, edge, 2.5, inner)
    if shield:
        sw, sh = inner * 0.62, inner * 0.74
        at(src("cast_shield"), x - gap - inner * 0.12 - sw / 2, edge + inner * 0.78 - sh / 2, sw, sh)
    size = 12 if inner > 16 else 8.5
    for text, side, tx in ((words, "lm", x + 5), (left, "rm", x + w - 5)):
        font = ImageFont.truetype(os.path.join(SRC, "_name.ttf"), size * k)
        for d, c in ((k * size / 14, (0, 0, 0, 255)), (0, (255, 255, 255, 255))):
            ImageDraw.Draw(out).text((tx * k + d, high * k / 2 + d), text, c, font, side)
    return out


game_art.save({n + "_icon": v[1] for n, v in CASTS.items()}, {}, dict(cast_ground="ui-castingbar-background", cast_fill="widgetstatusbar-fill-white",
    cast_metal="ui-castingbar-frame", cast_shield="ui-castingbar-shield", cast_light="ui-castingbar-pip", cast_over="_gm_behaviormessage_top_innershadow",
    cast_under="_gm_behaviormessage_bottom_innershadow", **{v[3]: v[3] for v in CASTS.values() if v[3]}))
xp = Image.open(os.path.join(SRC, "xp.png"))
keep(xp.crop((0, 12, xp.width - 36, xp.height - 16)), "xp_bar")  # (without the sky round it)
for n, v in CASTS.items():
    keep(cast(v[0], n + "_icon", *v[2:]), n)

# ---- cards ---------------------------------------------------------------------------------------------------------
CSS = """<style>
.soft{mask-image:linear-gradient(90deg,#0000,#000 9%,#000 91%,#0000),linear-gradient(#0000,#000 9%,#000 91%,#0000);mask-composite:intersect}
.cap{position:absolute;text-align:center;font-size:23px;line-height:1.1;text-shadow:0 2px 4px #000,0 0 8px #000;color:#f3e9d6}
.pic{position:absolute;filter:drop-shadow(0 6px 10px #000b)}
.fr{position:absolute;border:12px solid #0000;border-image:url(ui_frame.png) 40 stretch;filter:drop-shadow(0 6px 10px #000b)}
</style>"""
C = {}


def page(title, line, small="", art="", **more):
    return CSS + card(title, line, small, art, **more)


def img(name, x, y, w, h, cls="pic", more=""):
    return '<img class="abs %s" src=%s style="left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx;%s">' % (cls, name if "." in name else name + ".png", x, y, w, h, more)


def cap(text, x, y, w, color="#f3e9d6", size=23):
    return '<div class=cap style="left:%dpx;top:%dpx;width:%dpx;color:%s;font-size:%dpx">%s</div>' % (x, y, w, color, size, text)


LOGO = ('<img src=../../../media/PWuiForever_logo.png style="display:block;width:250px;height:250px;margin:-30px 0 -4px 44px;mix-blend-mode:screen;'
        'mask-image:linear-gradient(90deg,#0000,#000 9%,#000 91%,#0000),linear-gradient(#0000,#000 5%,#000 95%,#0000);mask-composite:intersect">')
C["01_hero"] = page("Your interface,<br>calm and dark", "The game's own frames, bars and windows, all in one look.",
    art='<div class=abs style="right:9px;bottom:30px;width:688px;height:521px;background:url(screen.jpg) right bottom/688px auto no-repeat;'
        'mask-image:linear-gradient(90deg,#0000,#000 6%),linear-gradient(#0000 3%,#000 28%,#000 97%,#0000);mask-composite:intersect"></div>').replace("<h1>", LOGO + '<h1 style="font-size:46px">')


def looks(t):
    each = 1.4
    i = int(t / each) % len(LOOKS)
    u = part(t - i * each, each - .25, each)
    n, m = LOOKS[i], LOOKS[(i + 1) % len(LOOKS)]
    x = img("hud_%s.jpg" % n[0], 440, 78, 640, 429, "soft")
    if u:
        x += img("hud_%s.jpg" % m[0], 440, 78, 640, 429, "soft", "opacity:%.2f" % u)
    dots = "".join('<span style="display:inline-block;width:12px;height:12px;margin:0 7px;border-radius:6px;background:%s"></span>'
                   % ("#f0c479" if k == (i if u < .5 else (i + 1) % len(LOOKS)) else "#6b5231") for k in range(len(LOOKS)))
    return page("One click,<br>a new look", "Frames, bars and windows change together.", "Nine ready looks, or your own colour and brightness.",
                art=x + cap((n if u < .5 else m)[1], 440, 38, 640, "#f0c479", 34) + cap(dots, 440, 506, 640))


C["02_looks"] = Film(looks, 1.4 * len(LOOKS), poster=2.0, fps=8, colours=200)

W0, H0 = 640, 640 * 762 / 1292
C["03_windows"] = page("Windows too", "Every window of the game takes the theme.", "Nothing is redrawn: icons, text and pages stay as you know them.",
    art='<div class=pic style="left:440px;top:92px;width:%dpx;height:%dpx"><img class=abs src=talents_own.jpg style="left:0;top:0;width:100%%;height:100%%">'
        '<img class=abs src=talents_dark.jpg style="left:0;top:0;width:100%%;height:100%%;clip-path:polygon(56%% 0,100%% 0,100%% 100%%,44%% 100%%)">'
        '<svg class=abs style="left:0;top:0" width=%d height=%d><line x1="%.1f" y1="0" x2="%.1f" y2="%.1f" stroke="#ffe9b0" stroke-width="3"/></svg></div>'
        % (W0, H0, W0, H0, W0 * .56, W0 * .44, H0) + cap("The game's own", 440, 484, 280) + cap("Dark", 800, 484, 280, "#f0c479"))

C["04_frames"] = page("You and<br>your target", "Class colours, the name inside the bar, and the health left at a glance.",
    "The two grow together. Each frame has its own settings.", art=
    img("p_none", 442, 52, 500, 209, "soft") + img("target", 612, 272, 452, 218, "soft") + cap("You", 930, 140, 120, "#f58cba", 28) + cap("A friend", 470, 366, 140, "#57d957", 28))

x = ""
for i, (n, label) in enumerate(ELITE + [("dark", "Dark elite frame")]):
    a, b = 440 + 322 * (i % 2), 36 + 164 * (i // 2)
    x += img("elite_" + n, a, b, 316, 132, "soft") + cap(label, a, b + 132, 316)
C["05_elite"] = page("Your own<br>dragon", "The elite frame, round your own portrait.", "Gold or silver, with or without wings, in its own metal or in your theme.", art=x)


x = ""
for i, (n, label) in enumerate(FACES):
    a, b = 440 + 322 * (i % 2), 36 + 164 * (i // 2)
    x += img("face_" + n, a, b - 6, 316, 144, "soft") + cap(label, a, b + 134, 316)
C["16_portrait"] = page("Your portrait,<br>your shape", "Five themes that join the portrait and the bars.", "Its size and height are its own: the bars stay as they are.", art=x)


# Four themes, drawn from the regions the addon's own code makes in the test game (src/theme_*.png).
C["17_themes"] = page("A frame in<br>a new shape", "Four more themes, soft and plain.", "For you, your target, your focus and your party.", note=NOTE, art="".join(
    img("theme_" + n, 424 + 330 * (i % 2), 92 + 196 * (i // 2), 340, 135.4) + cap(label, 424 + 330 * (i % 2), 226 + 196 * (i // 2), 340)
    for i, (n, label) in enumerate((("shadow", "Shadow"), ("cut", "Cut corners"), ("step", "Step"), ("blade", "Blade")))))

C["18_quest"] = page("Part of<br>a quest?", "A small badge on your target says what it is for.", "With the addon Questie. The dragon still marks an elite.", art=
    img("quest_loot", 470, 26, 560, 239, "soft") + cap("It drops something for your quest", 470, 254, 560, "#ffd27a", 25)
    + img("quest_kill", 482, 292, 531, 218, "soft") + cap("Your quest wants it slain", 470, 500, 560, "#ffd27a", 25))


def mana(t):
    steps = [("p_none", "100%"), ("p_150", "150%"), ("p_200", "200%")]
    i = 0 if t < 1.5 or t >= 5.4 else 1 if t < 2.7 else 2
    x = img(steps[i][0], 440, 50, 640, 267, "soft")
    down = 1.38 < t < 1.6 or 2.58 < t < 2.8
    x += cap("Height of the mana bar", 440, 334, 330, size=26)
    x += '<div class=abs style="left:790px;top:326px">%s</div>' % red("-", 40, False, "width:46px;padding:0;font-size:26px")
    x += cap(steps[i][1], 842, 334, 90, "#fff", 26)
    x += '<div class=abs style="left:938px;top:326px">%s</div>' % red("+", 40, down, "width:46px;padding:0;font-size:26px")
    for k, (n, label) in enumerate((("p_none", "Nothing between"), ("p_line", "A thin line"), ("p_border", "A border"))):
        x += img(n + "_near", 446 + 212 * k, 396, 196, 78) + cap(label, 446 + 212 * k, 482, 196, size=21)
    mx, my = path(t, [(0, 1040, 420), (.4, 1040, 420), (1.2, 960, 346), (4.0, 960, 346), (4.8, 1040, 420), (6, 1040, 420)])
    return page("A mana bar<br>you can see", "Up to twice as tall. The health bar stays where it is.", "Rage and energy too.", art=x + mouse(mx, my, 50), note=NOTE)


C["06_mana"] = Film(mana, 6, poster=3.4, fps=10, colours=160)

C["07_bars"] = page("Bars that<br>say more", "The icon, the name and the seconds left, in one box.", "Experience without the ticks, its numbers always shown.",
    art="".join(img("cast_" + n, 440 + 328 * (i % 2), 84 + 48 * (i // 2), 312, 34.5) for i, n in enumerate(("fire", "frost", "holy", "shadow")))
    + cap("Yours, in the colour of the spell's school, with or without a picture", 440, 184, 640)
    + img("cast_stop", 440, 262, 312, 42.1) + img("cast_steady", 768, 262, 312, 42.1)
    + cap("Your target's: you can stop it", 440, 316, 312) + cap("You cannot", 768, 316, 312)
    + img("xp_bar", 440, 404, 640, 28) + cap("Experience and reputation", 440, 446, 640), note=NOTE)

MAPS = [("ring", "Metal ring"), ("stud", "Studded"), ("classic", "Classic"), ("pirate", "Pirate")]
x = img("map_round", 440, 130, 284, 283, "soft") + cap("Round", 440, 424, 284, "#f0c479", 28)
for i, (n, label) in enumerate(MAPS):
    a, b = 744 + 172 * (i % 2), 62 + 220 * (i // 2)
    x += img("map_" + n, a, b, 168, 147, "soft") + cap(label, a, b + 158, 166, size=21)
C["08_minimap"] = page("Round<br>or square", "The minimap in the shape and the frame you like.", "The square one shows its corners too.", art=x)


def box(t):
    shut = part(t, 1.6, 1.8) * (1 - part(t, 4.3, 4.5))
    x = img("box_shut", 440, 82, 640, 366, "soft") + (img("box_open", 440, 82, 640, 366, "soft", "opacity:%.2f" % shut) if shut else "")
    k = 640 / 430.0
    bx, by = 440 + 222 * k, 82 + 66 * k
    mx, my = path(t, [(0, 560, 330), (.5, 560, 330), (1.4, bx, by), (4.4, bx, by), (5.3, 560, 330), (5.6, 560, 330)])
    words = "Click the bag: your addons' buttons" if shut > .5 else "Nothing round the map"
    return page("No more<br>icon clutter", "The minimap buttons of your addons wait in one small box.", "Size, gap and icons in a row are yours to set.",
                art=x + cap(words, 440, 458, 640, "#f0c479", 27) + mouse(mx, my, 50), note=NOTE)


C["09_box"] = Film(box, 5.6, poster=3, fps=10, colours=200)


def drag(t):
    u = part(t, 1.2, 2.8) * (1 - part(t, 4.6, 6.0))
    x, y = 446 + 250 * u, 36 + 34 * u
    if t < 1.2:
        mx, my = path(t, [(0, 1050, 420), (.3, 1050, 420), (1.0, 446 + 190, 48)])
    elif t < 2.9:
        mx, my = x + 190, y + 12
    elif t < 4.6:
        mx, my = path(t, [(2.9, 446 + 440, 82), (3.2, 446 + 440, 82), (3.7, 1050, 420), (4.0, 1050, 420), (4.5, 446 + 440, 82)])
    elif t < 6.1:
        mx, my = x + 190, y + 12
    else:
        mx, my = path(t, [(6.1, 446 + 190, 48), (6.8, 1050, 420)])
    words = "Drag it by its title" if t < 2.9 or t > 4.6 else "It stays where you leave it"
    return page("Move any<br>window", "Drag it by its title. It opens there the next time too.", "One button puts them all back.", scene="bg_bluff.jpg", light=1.1,
                art=img("spellbook.jpg", x, y, 319, 400) + cap(words, 440, 484, 640, "#f0c479", 27) + mouse(mx, my, 50), note=NOTE)


C["10_drag"] = Film(drag, 7, poster=2.0, fps=8, colours=128)


def keys(x, y, z, gap, count=12):
    return "".join(img("key%d" % i, x + (z + gap) * i, y, z, z) for i in range(count))


C["11_spacing"] = page("Every bar<br>on its own", "Set the gap and the background of each bar, or of all at once.", "In every colour, in the settings or in Edit Mode.",
    art=cap("No gap", 440, 78, 640, "#f0c479") + keys(490, 112, 45, 0) + cap("A gap of 8", 440, 216, 640, "#f0c479") + keys(446, 250, 45, 8)
    + cap("A background behind the bar", 440, 354, 640, "#f0c479")
    + '<div class=plate style="position:absolute;left:463px;top:388px;width:594px;height:62px"></div>' + keys(474, 396, 45, 3), note=NOTE)

ROWS = [("forever", "Forever"), ("classic", "Classic square"), ("pirate", "Pirate"), ("bare", "No frame")]
x = ""
for i, (n, label) in enumerate(ROWS):
    a, b = 440 + 326 * (i % 2), 58 + 98 * (i // 2)
    x += img("row_" + n, a, b, 314, 56) + cap(label, a, b + 62, 314, size=21)
x += img("near", 440, 280, 314, 106) + img("far", 766, 280, 314, 106)
C["12_buttons"] = page("Buttons<br>that tell you", "Out of range, the whole button turns red.", "Four button frames, all of them the game's own.",
    art=x + cap("In range", 440, 398, 314, "#57d957", 26) + cap("Too far", 766, 398, 314, "#ff6a5a", 26))

C["13_editmode"] = page("Set it where<br>you move it", "Click a frame in Edit Mode: its settings are right there.", "The bars, the cast bar and the minimap box too.",
    art='<img class="shot abs" src=edit_pwui.png style="left:590px;top:40px;width:462px;height:474px">' + mouse(1016, 116, 54), scene="bg_bluff.jpg", light=.9, note=NOTE)

C["14_settings"] = page("Make it yours", "Every part can be set, or turned off.", "Type <b>/pwui</b> or click the button at the minimap.",
    art='<img class="shot abs" src=set_look.png style="left:448px;top:74px;width:630px;height:411px">')

K = 2.02
x = '<img class=abs src=party.png style="left:458px;top:%dpx;width:%dpx;height:%dpx;filter:drop-shadow(0 6px 14px rgba(0,0,0,.6))">' % (117, 195 * K, 161 * K)
for y, words, colour in ((39, "The name in a tall bar,<br>in the class colour", "#f3e9d6"), (116, "Out of range:<br>it fades", "#f0c479")):
    x += '<div class=cap style="left:872px;top:%dpx;width:225px;text-align:left;font-size:23px;line-height:1.2;color:%s">%s</div>' % (117 + y * K - 28, colour, words)
C["15_party"] = page("Your party,<br>same shape", "Big frames, like your own, in the same themes.",
    "Leader, role, raid mark and up to four debuffs of each. Behind them a background in four looks, if you like.", art=x, note=NOTE)

if __name__ == "__main__":
    render(C)
