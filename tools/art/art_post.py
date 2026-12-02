"""렌더한 장면에 달빛 번짐·가장자리 어둡게·필름 입자·제목을 얹어 아이콘과 썸네일을 만든다."""
import sys, random
from PIL import Image, ImageFilter, ImageDraw, ImageFont, ImageChops, ImageEnhance
src, out = sys.argv[1], sys.argv[2]
SERIF = "/System/Library/Fonts/Supplemental/AppleMyungjo.ttf"

def grade(im, vignette=0.75):
    im = im.convert("RGB")
    # 밝은 곳(달·역광)이 번지는 느낌
    glow = im.point(lambda v: max(0, v - 110) * 2).filter(ImageFilter.GaussianBlur(im.width // 40))
    im = ImageChops.screen(im, glow)
    glow2 = im.point(lambda v: max(0, v - 150) * 2).filter(ImageFilter.GaussianBlur(im.width // 12))
    im = ImageChops.screen(im, ImageEnhance.Brightness(glow2).enhance(0.6))
    im = ImageEnhance.Contrast(im).enhance(1.18)
    im = ImageEnhance.Color(im).enhance(1.1)
    # 가장자리 어둡게
    w, h = im.size
    mask = Image.new("L", (w, h), 0); d = ImageDraw.Draw(mask)
    d.ellipse([-w * 0.15, -h * 0.15, w * 1.15, h * 1.15], fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(w // 6))
    dark = ImageEnhance.Brightness(im).enhance(1 - vignette)
    im = Image.composite(im, dark, mask)
    # 필름 입자
    random.seed(7)
    noise = Image.effect_noise((w, h), 14).convert("RGB")
    im = Image.blend(im, ImageChops.overlay(im, noise), 0.35)
    return im

def spaced(draw, xy, text, font, fill, spacing, anchor_right=False, stroke=0, stroke_fill=None):
    widths = [draw.textlength(c, font=font) for c in text]
    total = sum(widths) + spacing * (len(text) - 1)
    x, y = xy
    if anchor_right: x -= total
    elif anchor_right is None: x -= total / 2
    for c, wd in zip(text, widths):
        draw.text((x, y), c, font=font, fill=fill, stroke_width=stroke, stroke_fill=stroke_fill)
        x += wd + spacing
    return total

def title(im, cx, cy, size, sub=True):
    d = ImageDraw.Draw(im, "RGBA")
    f = ImageFont.truetype(SERIF, size)
    # 그림자
    sh = Image.new("RGBA", im.size, (0, 0, 0, 0)); ds = ImageDraw.Draw(sh)
    spaced(ds, (cx, cy), "살목지", f, (0, 0, 0, 230), size * 0.22, None, stroke=size // 14, stroke_fill=(0, 0, 0, 230))
    sh = sh.filter(ImageFilter.GaussianBlur(size // 9))
    im.paste(sh, (0, 0), sh)
    d = ImageDraw.Draw(im, "RGBA")
    spaced(d, (cx, cy), "살목지", f, (236, 226, 208, 255), size * 0.22, None, stroke=max(1, size // 60), stroke_fill=(90, 8, 8, 255))
    if sub:
        f2 = ImageFont.truetype(SERIF, int(size * 0.26))
        spaced(d, (cx, cy + size * 1.22), "DEAD LAKE", f2, (200, 60, 50, 255), size * 0.2, None, stroke=2, stroke_fill=(0, 0, 0, 255))
        d.line([(cx - size * 1.5, cy + size * 1.12), (cx + size * 1.5, cy + size * 1.12)], fill=(150, 30, 26, 200), width=max(2, size // 70))

# 썸네일 1920x1080
t = grade(Image.open(f"{src}/thumb_raw.png"), 0.7)
title(t, int(t.width * 0.795), int(t.height * 0.40), 180)
t.save(f"{out}/thumbnail_1920x1080.png")
# 아이콘 512x512 (1024 로 만들고 줄임)
i = grade(Image.open(f"{src}/icon_raw.png"), 0.6)
title(i, i.width // 2, int(i.height * 0.80), 150, sub=False)
i.save(f"{out}/icon_1024.png"); i.resize((512, 512), Image.LANCZOS).save(f"{out}/icon_512x512.png")
# 글자 없는 판
grade(Image.open(f"{src}/thumb_raw.png"), 0.7).save(f"{out}/thumbnail_notext_1920x1080.png")
grade(Image.open(f"{src}/icon_raw.png"), 0.6).resize((512, 512), Image.LANCZOS).save(f"{out}/icon_notext_512x512.png")
a = t.resize((960, 540)); b = i.resize((540, 540)); s = Image.new("RGB", (1500, 540)); s.paste(a, (0, 0)); s.paste(b, (960, 0)); s.save(f"{src}/final_sheet.jpg")
