"""App Store screenshot composer for Kanverta.

usage: python3 compose.py <raw_dir> <out_dir> <lang> <canvas WxH>
"""
import sys, os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

RAW, OUT, LANG, SIZE = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
W, H = map(int, SIZE.split("x"))
S = W / 1320  # scale relative to the iPhone 6.9" design
os.makedirs(OUT, exist_ok=True)

ORANGE_TOP = (255, 122, 69)
ORANGE_BOTTOM = (240, 84, 45)
F = "/System/Library/Fonts/ヒラギノ角ゴシック W{}.ttc"


def font(weight, size):
    return ImageFont.truetype(F.format(weight), int(size * S))


COPY = {
    "ja": {
        "formula": ("計算して = で換算", "合計してからまとめて換算"),
        "convert": ("開いてすぐ換算", "シンプルな1画面ですぐ打てる"),
        "chart": ("レートの動きも", "160以上の通貨を1週間〜5年のチャートで"),
        "scan": ("かざすだけで換算", "値札にカメラを向けるだけ"),
    },
    "en": {
        "formula": ("Calculate, then =", "Total first, convert in one tap"),
        "convert": ("Open and convert", "One simple screen, ready to type"),
        "chart": ("See the trend", "Charts for 160+ currencies, 1W to 5Y"),
        "scan": ("Point and convert", "Just aim your camera at a price tag"),
    },
}

SLIDES = [  # (key, raw file, callout text or None)
    ("scan", "shot-scan.png", None),
    ("formula", "shot-formula-committed.png", "120 + 35 + 48 ="),
    ("convert", "shot-convert.png", None),
    ("chart", "shot-chart.png", None),
]


def background():
    bg = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(bg)
    for y in range(H):
        t = y / H
        d.line([(0, y), (W, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(ORANGE_TOP, ORANGE_BOTTOM)))
    # soft light blobs for depth
    glow = Image.new("L", (W, H), 0)
    g = ImageDraw.Draw(glow)
    g.ellipse([-W * 0.4, -H * 0.15, W * 0.9, H * 0.35], fill=70)
    g.ellipse([W * 0.45, H * 0.55, W * 1.5, H * 1.2], fill=45)
    glow = glow.filter(ImageFilter.GaussianBlur(160 * S))
    bg = Image.composite(Image.new("RGB", (W, H), (255, 255, 255)), bg, glow.point(lambda v: v * 0.5))
    return bg


def rounded(img, r):
    m = Image.new("L", img.size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, img.size[0] - 1, img.size[1] - 1], r, fill=255)
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.paste(img, (0, 0), m)
    return out


IS_TABLET = W / H > 0.6


def phone(shot, width):
    """Screenshot inside a simple dark bezel (iPhone or iPad proportions)."""
    sw = width
    sh = int(shot.height * sw / shot.width)
    screen = shot.convert("RGB").resize((sw, sh), Image.LANCZOS)
    bez = int(sw * (0.022 if IS_TABLET else 0.035))
    r = int(sw * (0.04 if IS_TABLET else 0.135))
    body = Image.new("RGBA", (sw + 2 * bez, sh + 2 * bez), (0, 0, 0, 0))
    ImageDraw.Draw(body).rounded_rectangle([0, 0, body.width - 1, body.height - 1], r + bez, fill=(22, 22, 24, 255))
    body.alpha_composite(rounded(screen, r), (bez, bez))
    return body


def shadow_of(img, blur, alpha):
    a = img.split()[-1].point(lambda v: alpha if v else 0)
    pad = blur * 3
    sh = Image.new("RGBA", (img.width + 2 * pad, img.height + 2 * pad), (0, 0, 0, 0))
    sh.paste(Image.new("RGBA", img.size, (60, 20, 0, 255)), (pad, pad), a)
    return sh.filter(ImageFilter.GaussianBlur(blur)), pad


def centered_text(d, y, text, f, fill):
    w = d.textlength(text, font=f)
    d.text(((W - w) / 2, y), text, font=f, fill=fill)


def callout(canvas, text, cx, cy):
    f = font(8, 84)
    d = ImageDraw.Draw(canvas)
    tw = d.textlength(text, font=f)
    pw, ph = int(tw + 120 * S), int(170 * S)
    card = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    cd = ImageDraw.Draw(card)
    cd.rounded_rectangle([0, 0, pw - 1, ph - 1], ph // 2, fill=(255, 255, 255, 255))
    x = 60 * S
    head, eq = text[:-1], text[-1]
    cd.text((x, ph / 2), head, font=f, fill=(30, 30, 32), anchor="lm")
    cd.text((x + cd.textlength(head, font=f), ph / 2), eq, font=f, fill=(240, 84, 45), anchor="lm")
    sh, pad = shadow_of(card, int(30 * S), 110)
    x0, y0 = int(cx - pw / 2), int(cy - ph / 2)
    canvas.alpha_composite(sh, (x0 - pad, y0 - pad + int(18 * S)))
    canvas.alpha_composite(card, (x0, y0))


for i, (key, raw, call) in enumerate(SLIDES, 1):
    path = os.path.join(RAW, raw)
    if not os.path.exists(path):
        print("skip (no raw):", key)
        continue
    title, sub = COPY[LANG][key]
    canvas = background().convert("RGBA")
    d = ImageDraw.Draw(canvas)
    centered_text(d, 170 * S, title, font(8, 128 if LANG == "ja" else 118), (255, 255, 255))
    centered_text(d, 350 * S, sub, font(5, 58), (255, 240, 232))

    ph = phone(Image.open(path), int(W * (0.66 if IS_TABLET else 0.74)))
    px = (W - ph.width) // 2
    py = int((500 if IS_TABLET else 560) * S)
    sh, pad = shadow_of(ph, int(50 * S), 120)
    canvas.alpha_composite(sh, (px - pad, py - pad + int(30 * S)))
    canvas.alpha_composite(ph, (px, py))
    if call:
        callout(canvas, call, W / 2 + 40 * S, py + ph.height * (0.035 if IS_TABLET else 0.115))
    out = os.path.join(OUT, f"{i:02d}-{key}.png")
    canvas.convert("RGB").save(out)
    print("wrote", out)
