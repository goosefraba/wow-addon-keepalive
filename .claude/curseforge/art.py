"""KeepAlive logo, banner and the 'how to read a panel' picture. All shapes are drawn here, no game art."""
import sys, math, pathlib
from PIL import Image, ImageDraw, ImageFont, ImageFilter
out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
B, R = 'C:/Windows/Fonts/segoeuib.ttf', 'C:/Windows/Fonts/segoeui.ttf'
GOLD, DARK, GREEN, LIGHT = (255, 209, 74), (9, 20, 14), (46, 150, 74), (150, 232, 140)

def mix(a, b, t): return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))

def backdrop(w, h, cx, cy, reach):
    small = Image.new('RGB', (w // 8, h // 8)); px = small.load()
    for y in range(small.height):
        for x in range(small.width):
            d = math.hypot(x * 8 - cx, y * 8 - cy) / reach
            px[x, y] = mix((27, 74, 44), DARK, min(1, d) ** .8)
    return small.resize((w, h), Image.BICUBIC)

def leaf(cx, cy, s):
    """Outline of a leaf standing on its stem, tilted to the right. s = half its length."""
    a, b = [], []
    for i in range(101):
        t = i / 100; y = s - 2 * s * t
        w = s * .66 * math.sin(math.pi * t ** .80) ** .85 if 0 < t < 1 else 0
        a.append((-w, y)); b.append((w, y))
    r = math.radians(24)
    return [(cx + x * math.cos(r) - y * math.sin(r), cy + x * math.sin(r) + y * math.cos(r)) for x, y in a + b[::-1]]

def pulse(x0, x1, y, s):
    c = (x0 + x1) / 2
    return [(x0, y), (c - .52 * s, y), (c - .36 * s, y - .17 * s), (c - .22 * s, y), (c - .10 * s, y + .16 * s),
            (c + .07 * s, y - .62 * s), (c + .26 * s, y + .42 * s), (c + .38 * s, y), (x1, y)]

def stroke(d, pts, w, fill):
    d.line(pts, fill=fill, width=round(w), joint='curve')
    for x, y in pts: d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=fill)

def emblem(img, cx, cy, s):
    shape = leaf(cx, cy, s)
    glow = Image.new('L', img.size); ImageDraw.Draw(glow).polygon(shape, fill=170)
    img.paste((90, 220, 110), (0, 0), glow.filter(ImageFilter.GaussianBlur(s * .16)))
    mask = Image.new('L', img.size); ImageDraw.Draw(mask).polygon(shape, fill=255)
    fill = Image.new('RGB', img.size); d = ImageDraw.Draw(fill)
    for y in range(int(cy - s), int(cy + s)):
        d.line((0, y, img.width, y), fill=mix(LIGHT, (24, 104, 52), (y - cy + s) / (2 * s)))
    r = math.radians(24); up = (math.sin(r), -math.cos(r))
    side = (math.cos(r), math.sin(r))
    for k in range(-3, 4):  # side veins
        bx, by = cx + up[0] * k * s * .23, cy + up[1] * k * s * .23
        for sgn in (-1, 1):
            d.line((bx, by, bx + side[0] * sgn * s * .55 + up[0] * s * .28, by + side[1] * sgn * s * .55 + up[1] * s * .28), fill=(30, 118, 58), width=round(s * .022))
    img.paste(fill, (0, 0), mask)
    d = ImageDraw.Draw(img)
    low = (cx - up[0] * s * 1.22, cy - up[1] * s * 1.22); top = (cx + up[0] * s * .86, cy + up[1] * s * .86)
    stroke(d, [low, top], s * .045, (18, 82, 42))
    line = pulse(cx - s * 1.12, cx + s * 1.12, cy + s * .08, s)
    stroke(d, line, s * .23, DARK)
    stroke(d, line, s * .105, (255, 247, 214))

def text(d, xy, s, size, fill, face=R, anchor='la'): d.text(xy, s, font=ImageFont.truetype(face, size), fill=fill, anchor=anchor)

# --- logo, 4x oversampled ---
n = 1600
logo = backdrop(n, n, n / 2, n / 2, n * .72)
ImageDraw.Draw(logo).rectangle((0, 0, n - 1, n - 1), outline=(70, 150, 84), width=28)
emblem(logo, n / 2, n * .485, n * .36)
logo.resize((400, 400), Image.LANCZOS).save(out / 'logo-400.png')

# --- banner ---
w, h = 2400, 800
ban = backdrop(w, h, 420, 400, 1500)
emblem(ban, 420, 385, 265)
d = ImageDraw.Draw(ban)
text(d, (820, 175), 'KeepAlive', 220, (255, 255, 255), B)
text(d, (832, 440), 'Triage and HoT healing for druids', 82, GOLD)
text(d, (832, 552), 'Practice fights with a score. Replay your real ones.', 60, (196, 220, 200))
ban.resize((1200, 400), Image.LANCZOS).save(out / 'banner-1200x400.png')

# --- how to read a panel ---
w, h = 2400, 1240
g = backdrop(w, h, w / 2, 400, 1900); d = ImageDraw.Draw(g)
text(d, (w / 2, 50), 'How to read a player panel', 84, GOLD, B, 'ma')
x0, y0, x1, y1 = 420, 430, 1370, 670
d.rectangle((x0 - 12, y0 - 12, x1 + 12, y1 + 12), fill=(255, 40, 40))
d.rectangle((x0, y0, x1, y1), fill=(16, 18, 17))
span = x1 - x0
a, b, c = x0 + span * .40, x0 + span * .62, x0 + span * .74
d.rectangle((x0, y0, a, y1), fill=(51, 128, 51)); d.rectangle((a, y0, b, y1), fill=(112, 184, 112)); d.rectangle((b, y0, c, y1), fill=(222, 178, 60))
text(d, (x0 + 34, (y0 + y1) / 2 - 24), 'Tank', 88, (255, 255, 255), B, 'lm')
text(d, (x1 - 30, (y0 + y1) / 2 - 24), '40%', 80, (255, 255, 255), R, 'rm')
for i, (col, share) in enumerate((((255, 217, 77), .22), ((89, 230, 89), .0), ((191, 115, 255), .33))):
    if share: d.rectangle((x0, y1 - 60 + i * 20, x0 + span * share, y1 - 46 + i * 20), fill=col)
def icon(i, letter, col, label=None, missing=False, ghost=False):
    X, Y = 1420 + i * 206, 455; s = 190
    d.rectangle((X, Y, X + s, Y + s), fill=(26, 40, 32) if ghost else mix(col, DARK, .45 if not missing else .75))
    if missing: d.rectangle((X, Y, X + s, Y + s), outline=(255, 40, 40), width=16)
    text(d, (X + s / 2, Y + s / 2 - (18 if label else 0)), letter, 100, mix(col, (255, 255, 255), .5) if not ghost else (92, 116, 100), B, 'mm')
    if label: text(d, (X + s / 2, Y + s - 8), label, 52, (255, 255, 255), B, 'mb')
    return X + s / 2, Y, Y + s
rj = icon(0, 'Rj', (191, 115, 255), '850'); rg = icon(1, 'Rg', (89, 200, 89), missing=True)
wg = icon(2, 'Wg', (230, 190, 70), '420'); ht = icon(3, 'Ht', (120, 160, 230), ghost=True)
def note(px, py, tx, ty, head, sub, up):
    d.line((px, py, tx, ty), fill=(230, 235, 230), width=5); d.ellipse((px - 11, py - 11, px + 11, py + 11), fill=(230, 235, 230))
    y = ty - 128 if up else ty + 8
    text(d, (tx, y), head, 54, (255, 255, 255), B, 'ma'); text(d, (tx, y + 64), sub, 42, (186, 208, 190), R, 'ma')
note(x0 - 6, y0 + 60, 330, 330, 'Red border', 'in danger, heal now', True)
note((a + b) / 2, y0 + 50, 1000, 330, 'Lighter stretch', 'healing still to come', True)
note(rj[0], rj[1] + 6, 1600, 330, 'Number', 'healing left in this HoT', True)
note(rg[0], rg[2] - 6, 1700, 960, 'Red icon', 'this HoT is missing, click to cast', False)
note((b + c) / 2, y1 - 40, 1010, 790, 'Gold stretch', 'final heal of Bloom', False)
note(x0 + 150, y1 - 14, 400, 960, 'Thin lines', 'one for each running HoT', False)
text(d, (w / 2, h - 66), 'Illustration. Rj Rejuvenation, Rg Regrowth, Wg Wild Growth, Ht Healing Touch. The addon shows the game\'s own spell icons.', 38, (150, 172, 155), R, 'ma')
g.resize((1200, 620), Image.LANCZOS).save(out / 'how-to-read.png')
