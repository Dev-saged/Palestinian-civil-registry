#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""يطوّر أيقونة ساجد الأصلية (assets/icon/source.png) إلى أيقونة تطبيق كاملة.

التصميم نفسه لا يتغيّر: الخاتم الذهبي، اسم «السجل المدني الفلسطيني» على محيطه،
النجمة، الشخص، والهلال الحاضن. ما يُضاف هو ما تحتاجه أيقونة تطبيق ولا تحتاجه صورة:

1. قصّ نظيف للختم بلا الهالة المتسرّبة والأرضية المقطوعة أسفل الصورة الأصلية.
2. منطقة أمان أندرويد (66 من 108): الأيقونة الأصلية كانت تُقصّ حوافها الذهبية في
   المشغّلات الدائرية والمستديرة.
3. بروز: ظل ساقط تحت الختم، وحافة ضوء على قوسه العلوي، وتباين أوضح للذهب.
4. نسخة أحادية اللون لثيمات أندرويد 13+ (أيقونات «Themed»).

    python3 tools/make_icon.py                  # يكتب في assets/icon/ و android-res/
"""
import math
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ICON = os.path.join(ROOT, "assets", "icon")
RES = os.path.join(ROOT, "android-res")
SRC = os.path.join(ICON, "source.png")

# قياسات الختم في الصورة الأصلية (826×758): مركز الحلقة الذهبية الخارجية ونصف قطرها.
CX, CY, R = 418, 413, 335
R_OUT = R + 6

S = 1024
SAFE = 0.611  # 66dp من 108dp

BG_IN = (34, 92, 87)
BG_OUT = (11, 38, 37)


def crop_disc():
    """الختم وحده، دائرة شفافة الخارج."""
    src = Image.open(SRC).convert("RGBA")
    box = (CX - R_OUT, CY - R_OUT, CX + R_OUT, CY + R_OUT)
    canvas = Image.new("RGBA", (2 * R_OUT, 2 * R_OUT), (0, 0, 0, 0))
    canvas.paste(src.crop((max(0, box[0]), max(0, box[1]),
                           min(src.width, box[2]), min(src.height, box[3]))),
                 (max(0, -box[0]), max(0, -box[1])))
    big = 4
    mask = Image.new("L", (2 * R_OUT * big, 2 * R_OUT * big), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, 2 * R_OUT * big - 1, 2 * R_OUT * big - 1), fill=255)
    mask = mask.resize(canvas.size, Image.LANCZOS)
    canvas.putalpha(ImageChops.multiply(canvas.getchannel("A"), mask))
    return canvas


def enhance(disc):
    """ذهب أوضح وحواف أنظف، بلا تغيير الألوان."""
    rgb = disc.convert("RGB")
    rgb = ImageEnhance.Contrast(rgb).enhance(1.08)
    rgb = ImageEnhance.Color(rgb).enhance(1.10)
    rgb = rgb.filter(ImageFilter.UnsharpMask(radius=1.6, percent=70, threshold=2))
    out = rgb.convert("RGBA")
    out.putalpha(disc.getchannel("A"))
    return out


def rim_light(disc):
    """حافة ضوء على القوس العلوي للحلقة الخارجية — مصدر الضوء أعلى اليسار."""
    w = disc.width
    layer = Image.new("RGBA", (w * 2, w * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    pad = int(w * 2 * 0.012)
    d.arc((pad, pad, w * 2 - pad, w * 2 - pad), start=200, end=320,
          fill=(255, 236, 190, 150), width=max(2, int(w * 2 * 0.010)))
    layer = layer.filter(ImageFilter.GaussianBlur(w * 2 * 0.004)).resize((w, w), Image.LANCZOS)
    return Image.alpha_composite(disc, layer)


def with_shadow(disc, size):
    """الختم مع ظل ساقط، على لوحة شفافة بحجم size."""
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = int(size * SAFE)
    disc_s = disc.resize((d, d), Image.LANCZOS)
    off = (size - d) // 2
    shadow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    a = disc_s.getchannel("A").point(lambda v: int(v * 0.55))
    sh = Image.new("RGBA", (d, d), (0, 0, 0, 255))
    sh.putalpha(a)
    shadow.paste(sh, (off, off + int(size * 0.018)), sh)
    shadow = shadow.filter(ImageFilter.GaussianBlur(size * 0.016))
    canvas = Image.alpha_composite(canvas, shadow)
    canvas.paste(disc_s, (off, off), disc_s)
    return canvas


def background(size):
    bg = Image.new("RGB", (size, size), BG_OUT)
    px = bg.load()
    cx, cy = size * 0.42, size * 0.36
    maxd = math.hypot(size, size) * 0.72
    for y in range(size):
        for x in range(size):
            t = min(1.0, math.hypot(x - cx, y - cy) / maxd)
            t = t * t * (3 - 2 * t)
            px[x, y] = tuple(int(BG_IN[i] + (BG_OUT[i] - BG_IN[i]) * t) for i in range(3))
    return bg.convert("RGBA")


def monochrome(disc, size):
    """خطوط الختم الفاتحة (الذهب والكريمي) بيضاء على شفاف."""
    d = int(size * SAFE)
    disc_s = disc.resize((d, d), Image.LANCZOS)
    rgb = disc_s.convert("RGB")
    lum = rgb.convert("L")
    r, g, b = rgb.split()
    warm = ImageChops.subtract(r, b)
    bright = lum.point(lambda v: 255 if v > 150 else 0)
    gold = warm.point(lambda v: 255 if v > 70 else 0)
    mask = ImageChops.lighter(bright, gold)
    mask = ImageChops.multiply(mask, disc_s.getchannel("A")).filter(ImageFilter.GaussianBlur(0.6))
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    white = Image.new("RGBA", (d, d), (255, 255, 255, 255))
    white.putalpha(mask)
    off = (size - d) // 2
    out.paste(white, (off, off), white)
    return out


def legacy(fg, bg, size):
    """الأيقونة القديمة (قبل أندرويد 8): مربع بزوايا مستديرة."""
    full = Image.alpha_composite(bg.resize((S, S)), fg.resize((S, S), Image.LANCZOS))
    big = 4
    m = Image.new("L", (S * big, S * big), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, S * big - 1, S * big - 1), radius=int(S * big * 0.22), fill=255)
    m = m.resize((S, S), Image.LANCZOS)
    full.putalpha(m)
    return full.resize((size, size), Image.LANCZOS)


ADAPTIVE_XML = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
"""
DENSITIES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
ADAPTIVE = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}


def main():
    disc = rim_light(enhance(crop_disc()))
    fg = with_shadow(disc, S)
    bg = background(S)
    mono = monochrome(disc, S)

    fg.save(os.path.join(ICON, "foreground.png"))
    bg.save(os.path.join(ICON, "background.png"))
    mono.save(os.path.join(ICON, "monochrome.png"))
    disc.resize((S, S), Image.LANCZOS).save(os.path.join(ICON, "emblem.png"))

    # معاينة بحجم المشغّل الحقيقي: الدائرة المرئية 72dp من 108، على شاشة xxhdpi
    circle = Image.alpha_composite(bg, fg)
    big = 4
    m = Image.new("L", (S * big, S * big), 0)
    vis = int(S * big * (72 / 108))
    o = (S * big - vis) // 2
    ImageDraw.Draw(m).ellipse((o, o, o + vis, o + vis), fill=255)
    circle.putalpha(m.resize((S, S), Image.LANCZOS))
    crop = int(S * (72 / 108))
    c0 = (S - crop) // 2
    view = circle.crop((c0, c0, c0 + crop, c0 + crop))
    view.resize((144, 144), Image.LANCZOS).save(os.path.join(ICON, "launcher-144.png"))
    # المعاينة = ما يظهر في المشغّل فعلاً (minSdk 26: الأيقونة المتكيّفة دائماً)
    view.resize((512, 512), Image.LANCZOS).save(os.path.join(ICON, "preview.png"))

    os.makedirs(os.path.join(RES, "mipmap-anydpi-v26"), exist_ok=True)
    with open(os.path.join(RES, "mipmap-anydpi-v26", "ic_launcher.xml"), "w") as f:
        f.write(ADAPTIVE_XML)
    for name, px in DENSITIES.items():
        d = os.path.join(RES, "mipmap-" + name)
        os.makedirs(d, exist_ok=True)
        legacy(fg, bg, px).save(os.path.join(d, "ic_launcher.png"))
        a = ADAPTIVE[name]
        fg.resize((a, a), Image.LANCZOS).save(os.path.join(d, "ic_launcher_foreground.png"))
        bg.resize((a, a), Image.LANCZOS).save(os.path.join(d, "ic_launcher_background.png"))
        mono.resize((a, a), Image.LANCZOS).save(os.path.join(d, "ic_launcher_monochrome.png"))
    print("الأيقونة: " + ICON + " و " + RES)
    return 0


if __name__ == "__main__":
    sys.exit(main())
