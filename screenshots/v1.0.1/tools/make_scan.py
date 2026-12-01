"""Draws the camera-scan screen (price card photo + Kanverta's camera UI).

usage: make_scan.py <out_png> <lang> <WxH> <scale>
The simulator has no camera, so the scene is drawn; the overlay copies
CameraFullScreenView (close button, pair pill, hint capsule, sizes in pt).
"""
import sys, random, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter

OUT, LANG, SIZE, SCALE = sys.argv[1], sys.argv[2], sys.argv[3], float(sys.argv[4])
W, H = map(int, SIZE.split("x"))
pt = lambda v: int(v * SCALE)
U = min(W, H) / 1320  # scene scale, iPhone width = 1
random.seed(7)

HN = "/System/Library/Fonts/HelveticaNeue.ttc"
HIRA = "/System/Library/Fonts/ヒラギノ角ゴシック W{}.ttc"
def hn(size, idx=0): return ImageFont.truetype(HN, int(size), index=idx)
def hira(w, size): return ImageFont.truetype(HIRA.format(w), int(size))

# ---- scene: warm bakery, blurred ----
img = Image.new("RGB", (W, H))
d = ImageDraw.Draw(img)
for y in range(H):
    t = y / H
    top, bot = (78, 52, 34), (36, 24, 17)
    d.line([(0, y), (W, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(top, bot)))
bokeh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
b = ImageDraw.Draw(bokeh)
for _ in range(34):
    r = random.uniform(28, 75) * U
    x, y = random.uniform(-0.05, 1.05) * W, random.uniform(0.02, 0.5) * H
    c = random.choice([(255, 196, 120), (255, 170, 90), (255, 224, 170), (240, 150, 80)])
    b.ellipse([x - r, y - r, x + r, y + r], fill=c + (int(random.uniform(50, 120)),))
bokeh = bokeh.filter(ImageFilter.GaussianBlur(10 * U))
img.paste(bokeh, (0, 0), bokeh)

# shelf of pastries (blurred golden mounds) behind the counter
pastry = Image.new("RGBA", (W, H), (0, 0, 0, 0))
p = ImageDraw.Draw(pastry)
shelf_y = H * 0.57
for i in range(6):
    cx = (i + 0.5) / 6 * W + random.uniform(-40, 40) * U
    rw, rh = random.uniform(150, 200) * U, random.uniform(90, 120) * U
    p.ellipse([cx - rw, shelf_y - rh, cx + rw, shelf_y + rh * 0.6], fill=(214, 140, 58, 255))
    p.ellipse([cx - rw * 0.7, shelf_y - rh * 0.9, cx + rw * 0.5, shelf_y - rh * 0.1], fill=(240, 182, 96, 200))
pastry = pastry.filter(ImageFilter.GaussianBlur(26 * U))
img.paste(pastry, (0, 0), pastry)

# wooden counter
counter_top = int(H * 0.64)
wood = Image.new("RGB", (W, H - counter_top))
wd = ImageDraw.Draw(wood)
for y in range(wood.height):
    t = y / wood.height
    base = (int(150 - 50 * t), int(98 - 35 * t), int(58 - 22 * t))
    wd.line([(0, y), (W, y)], fill=base)
for _ in range(60):
    y = random.uniform(0, wood.height)
    wd.line([(0, y), (W, y + random.uniform(-20, 20))], fill=(110, 70, 40), width=max(1, int(random.uniform(1, 4) * U)))
wood = wood.filter(ImageFilter.GaussianBlur(5 * U))
img.paste(wood, (0, counter_top))
ImageDraw.Draw(img).line([(0, counter_top), (W, counter_top)], fill=(190, 130, 80), width=int(6 * U))
img = img.convert("RGBA")

# ---- price card ----
cw, ch = int(860 * U), int(560 * U)
card = Image.new("RGBA", (cw, ch + int(70 * U)), (0, 0, 0, 0))
c = ImageDraw.Draw(card)
c.rounded_rectangle([0, 0, cw - 1, ch - 1], int(18 * U), fill=(251, 249, 243, 255))
c.rounded_rectangle([int(16 * U), int(16 * U), cw - int(16 * U), ch - int(16 * U)], int(10 * U), outline=(200, 160, 110, 255), width=int(4 * U))
c.text((cw / 2, ch * 0.27), "Croissant au beurre", font=hn(66 * U, 0), fill=(110, 84, 60), anchor="mm")
c.text((cw / 2, ch * 0.62), "€4.80", font=hn(250 * U, 1), fill=(28, 24, 22), anchor="mm")
# stand
c.rectangle([cw * 0.42, ch - 2, cw * 0.58, ch + 40 * U], fill=(30, 30, 30, 255))
c.rounded_rectangle([cw * 0.30, ch + 34 * U, cw * 0.70, ch + 62 * U], int(8 * U), fill=(24, 24, 24, 255))
card = card.rotate(-3, resample=Image.BICUBIC, expand=True)
cx, cy = (W - card.width) // 2, int(counter_top - ch * 1.05)
shadow = Image.new("RGBA", card.size, (0, 0, 0, 0))
shadow.paste((0, 0, 0, 140), (0, 0), card.split()[-1])
shadow = shadow.filter(ImageFilter.GaussianBlur(24 * U))
img.alpha_composite(shadow, (cx + int(14 * U), cy + int(26 * U)))
img.alpha_composite(card, (cx, cy))

# VisionKit-style highlight on the recognised price + a tap ring
price_cx, price_cy = W / 2 - 6 * U, cy + card.height * 0.53
hw, hh = 405 * U, 130 * U
hl = Image.new("RGBA", (W, H), (0, 0, 0, 0))
h = ImageDraw.Draw(hl)
h.rounded_rectangle([price_cx - hw, price_cy - hh, price_cx + hw, price_cy + hh], int(22 * U), fill=(255, 214, 10, 34), outline=(255, 214, 10, 255), width=int(7 * U))
img.alpha_composite(hl)

# ---- Kanverta camera overlay (CameraFullScreenView) ----
overlay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
ui = ImageDraw.Draw(overlay)
top = pt(16 + 50)  # .padding() + topBar .padding(.top, 50)
# close button: 40pt circle, black 0.5
x0 = pt(16)
ui.ellipse([x0, top, x0 + pt(40), top + pt(40)], fill=(0, 0, 0, 128))
m, cxm, cym = pt(7), x0 + pt(20), top + pt(20)
for s in (1, -1):
    ui.line([cxm - m, cym - s * m, cxm + m, cym + s * m], fill=(255, 255, 255), width=pt(2.6))

def emoji(ch, size):
    f = ImageFont.truetype("/System/Library/Fonts/Apple Color Emoji.ttc", 160)
    e = Image.new("RGBA", (180, 180), (0, 0, 0, 0))
    ImageDraw.Draw(e).text((90, 90), ch, font=f, embedded_color=True, anchor="mm")
    return e.crop(e.getbbox()).resize((size, int(size * 0.75)), Image.LANCZOS)

pair = [("🇪🇺", "EUR"), ("🇯🇵", "JPY")] if LANG == "ja" else [("🇪🇺", "EUR"), ("🇺🇸", "USD")]
code_f = ImageFont.truetype("/System/Library/Fonts/SFNS.ttf", pt(12))
try:
    code_f.set_variation_by_name("Bold")
except Exception:
    pass
parts = []
for flag, code in pair:
    parts.append(("flag", flag)); parts.append(("gap", 3)); parts.append(("code", code)); parts.append(("gap", 3)); parts.append(("chev", None))
    parts.append(("gap", 6)); parts.append(("arrow", None)); parts.append(("gap", 6))
parts = parts[:-3]
def width(kind, v):
    if kind == "code": return ui.textlength(v, font=code_f)
    if kind == "gap": return pt(v)
    return {"flag": pt(14), "chev": pt(7), "arrow": pt(11)}[kind]
inner = sum(width(k, v) for k, v in parts)
pw, ph_ = inner + pt(20), pt(12) + pt(18)
px1 = W - pt(16)
px0 = px1 - pw
py0 = top + (pt(40) - ph_) / 2
ui.rounded_rectangle([px0, py0, px1, py0 + ph_], ph_ / 2, fill=(0, 0, 0, 153))
x, mid = px0 + pt(10), py0 + ph_ / 2
for k, v in parts:
    if k == "flag":
        e = emoji(v, pt(14)); overlay.alpha_composite(e, (int(x), int(mid - e.height / 2)))
    elif k == "code":
        ui.text((x, mid), v, font=code_f, fill=(255, 255, 255), anchor="lm")
    elif k == "chev":
        s = pt(3)
        ui.line([x, mid - s / 2, x + pt(3.5), mid + s / 2, x + pt(7), mid - s / 2], fill=(255, 255, 255, 128), width=pt(1.5))
    elif k == "arrow":
        ui.line([x, mid, x + pt(10), mid], fill=(255, 255, 255, 153), width=pt(1.8))
        ui.line([x + pt(6), mid - pt(4), x + pt(10.5), mid, x + pt(6), mid + pt(4)], fill=(255, 255, 255, 153), width=pt(1.8))
    x += width(k, v)

# hint capsule: subheadline medium, padding 16/10, bottom padding 16 + 16
hint = "数字をタップして選択" if LANG == "ja" else "Tap a number to select it"
hf = hira(5, pt(15)) if LANG == "ja" else ImageFont.truetype("/System/Library/Fonts/SFNS.ttf", pt(15))
tw = ui.textlength(hint, font=hf)
hw2, hh2 = tw + pt(32), pt(15) * 1.35 + pt(20)
hy1 = H - pt(16 + 16 + 34)  # above the home indicator area
ui.rounded_rectangle([(W - hw2) / 2, hy1 - hh2, (W + hw2) / 2, hy1], hh2 / 2, fill=(0, 0, 0, 153))
ui.text((W / 2, hy1 - hh2 / 2), hint, font=hf, fill=(255, 255, 255), anchor="mm")

img.alpha_composite(overlay)
img.convert("RGB").save(OUT)
print("wrote", OUT)
