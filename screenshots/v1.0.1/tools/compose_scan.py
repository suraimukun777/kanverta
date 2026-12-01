"""Camera slide: usage compose_scan.py <shot-scan.png> <out_png> <lang> <WxH> <result>"""
import sys, os
from PIL import Image, ImageDraw

SHOT, OUT, LANG, SIZE, RESULT = sys.argv[1:6]
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "compose.py")).read().split("for i, (key, raw, call)")[0]
sys.argv = ["compose.py", os.path.dirname(SHOT), os.path.dirname(OUT) or ".", LANG, SIZE]
ns = {}
exec(src, ns)
W, H, S, font = ns["W"], ns["H"], ns["S"], ns["font"]
title, sub = ns["COPY"][LANG]["scan"]

canvas = ns["background"]().convert("RGBA")
d = ImageDraw.Draw(canvas)
ns["centered_text"](d, 170 * S, title, font(8, 128 if LANG == "ja" else 118), (255, 255, 255))
ns["centered_text"](d, 350 * S, sub, font(5, 58), (255, 240, 232))

shot = Image.open(SHOT)
ph = ns["phone"](shot, int(W * (0.66 if ns["IS_TABLET"] else 0.74)))
px, py = (W - ph.width) // 2, int((500 if ns["IS_TABLET"] else 560) * S)
sh, pad = ns["shadow_of"](ph, int(50 * S), 120)
canvas.alpha_composite(sh, (px - pad, py - pad + int(30 * S)))
canvas.alpha_composite(ph, (px, py))

# result bubble: "€4.80 → ¥834", sitting just under the price card
k = 0.72 if ns["IS_TABLET"] else 1.0
f = font(8, 84 * k)
left, right = "€4.80  →  ", RESULT
tw = d.textlength(left, font=f) + d.textlength(right, font=f)
pw, pH = int(tw + 130 * S * k), int(170 * S * k)
card = Image.new("RGBA", (pw, pH), (0, 0, 0, 0))
cd = ImageDraw.Draw(card)
cd.rounded_rectangle([0, 0, pw - 1, pH - 1], pH // 2, fill=(255, 255, 255, 255))
x = 65 * S * k
cd.text((x, pH / 2), left, font=f, fill=(30, 30, 32), anchor="lm")
cd.text((x + cd.textlength(left, font=f), pH / 2), right, font=f, fill=(240, 84, 45), anchor="lm")
csh, cpad = ns["shadow_of"](card, int(30 * S), 110)
cy = py + ph.height * (0.80 if ns["IS_TABLET"] else 0.735)
cx0, cy0 = int(W / 2 - pw / 2), int(cy - pH / 2)
canvas.alpha_composite(csh, (cx0 - cpad, cy0 - cpad + int(18 * S)))
canvas.alpha_composite(card, (cx0, cy0))
canvas.convert("RGB").save(OUT)
print("wrote", OUT)
