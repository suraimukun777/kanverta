"""Widget slide: usage compose_widgets.py <widget_dir> <out_png> <lang> <WxH>"""
import sys, importlib.util, os
from PIL import Image, ImageDraw

WDIR, OUT, LANG, SIZE = sys.argv[1:5]
# reuse helpers from compose.py without running its slide loop
src = open(os.path.join(os.path.dirname(__file__), "compose.py")).read().split("for i, (key, raw, call)")[0]
sys.argv = ["compose.py", WDIR, os.path.dirname(OUT) or ".", LANG, SIZE]
ns = {}
exec(src, ns)
W, H, S = ns["W"], ns["H"], ns["S"]

COPY = {
    "ja": ("ホーム画面でひと目で", "お気に入りのレートをウィジェットで"),
    "en": ("Rates at a glance", "Your favorites right on the Home Screen"),
}
title, sub = COPY[LANG]
canvas = ns["background"]().convert("RGBA")
d = ImageDraw.Draw(canvas)
ns["centered_text"](d, 170 * S, title, ns["font"](8, 128 if LANG == "ja" else 118), (255, 255, 255))
ns["centered_text"](d, 350 * S, sub, ns["font"](5, 58), (255, 240, 232))


def card(img, width):
    h = int(img.height * width / img.width)
    img = img.convert("RGB").resize((width, h), Image.LANCZOS)
    return ns["rounded"](img, int(width * (0.075 if img.width / img.height > 1.5 else 0.15)))


def place(c, x, y):
    sh, pad = ns["shadow_of"](c, int(40 * S), 110)
    canvas.alpha_composite(sh, (x - pad, y - pad + int(24 * S)))
    canvas.alpha_composite(c, (x, y))


tablet = W / H > 0.6
medium = card(Image.open(os.path.join(WDIR, "shot-widget-1.png")), int(W * (0.78 if tablet else 0.92)))
small = card(Image.open(os.path.join(WDIR, "shot-widget-0.png")), int(W * (0.40 if tablet else 0.58)))
gap = int(110 * S)
group = medium.height + gap + small.height
top = int(470 * S)  # below the headline
y = top + (H - top - group) // 2
place(medium, (W - medium.width) // 2, y)
place(small, (W - small.width) // 2, y + medium.height + gap)
canvas.convert("RGB").save(OUT)
print("wrote", OUT)
