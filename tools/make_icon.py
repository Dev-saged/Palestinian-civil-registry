#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""يولّد أيقونة التطبيق: خاتم ختم نحاسي بداخله عقدة نسب، على أخضر بترولي.

الشكل من عالم المنتج نفسه — ختم السجل، وثلاث عقد نازلة تمثّل النسب — لا من موضة
تصميم. البروز من الإضاءة لا من تدرّج مسطّح: ضوء من أعلى اليمين، حافة فاتحة فوق،
ظل داخلي تحت، وظل ساقط خفيف.

    python3 tools/make_icon.py            # يكتب في assets/icon/
    python3 tools/make_icon.py --install  # ويضعها أيضاً في android/.../res

المخرجات: foreground وbackground وmonochrome بصيغة 1024، ثم mipmaps لخمس كثافات.
"""
import math
import os
import sys

import cairocffi as cairo

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "icon")
S = 1024

# نفس قيم BrandConfig: teal-900 الأرضية، النحاس اللكنة.
TEAL_DEEP = (0x08 / 255, 0x28 / 255, 0x25 / 255)
TEAL = (0x0B / 255, 0x36 / 255, 0x34 / 255)
TEAL_LIFT = (0x14 / 255, 0x51 / 255, 0x4C / 255)
BRASS_HI = (0xF0 / 255, 0xD4 / 255, 0x95 / 255)
BRASS = (0xC8 / 255, 0x97 / 255, 0x45 / 255)
BRASS_LO = (0x7A / 255, 0x55 / 255, 0x18 / 255)

# منطقة الأمان في أيقونة أندرويد المتكيّفة: 66 من 108 — المحتوى داخل 0.61 من الضلع.
SAFE = 0.61


def brass_gradient(cx, cy, r):
    """تدرّج معدني: ضوء من أعلى اليمين، ومعدن داكن أسفل اليسار."""
    g = cairo.LinearGradient(cx + r * 0.6, cy - r, cx - r * 0.6, cy + r)
    g.add_color_stop_rgb(0.00, *BRASS_HI)
    g.add_color_stop_rgb(0.42, *BRASS)
    g.add_color_stop_rgb(1.00, *BRASS_LO)
    return g


def node(ctx, cx, cy, r):
    """عقدة نسب مصمتة ببروز: جسم معدني، حافة فاتحة فوق، ظل تحت."""
    ctx.save()
    ctx.arc(cx, cy + r * 0.10, r, 0, 2 * math.pi)
    ctx.set_source_rgba(0, 0, 0, 0.32)
    ctx.fill()
    ctx.arc(cx, cy, r, 0, 2 * math.pi)
    ctx.set_source(brass_gradient(cx, cy, r))
    ctx.fill_preserve()
    ctx.set_line_width(r * 0.14)
    ctx.set_source_rgba(*BRASS_HI, 0.55)
    ctx.new_sub_path()
    ctx.arc(cx, cy, r * 0.93, math.pi * 1.15, math.pi * 1.95)
    ctx.stroke()
    ctx.restore()


def draw_background(path):
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, S, S)
    ctx = cairo.Context(surf)
    ctx.rectangle(0, 0, S, S)
    ctx.set_source_rgb(*TEAL)
    ctx.fill()
    # ضوء ناعم من أعلى اليمين يعطي الأرضية عمقاً بدل لون مسطّح
    g = cairo.RadialGradient(S * 0.72, S * 0.24, S * 0.04, S * 0.72, S * 0.24, S * 0.95)
    g.add_color_stop_rgba(0, *TEAL_LIFT, 1)
    g.add_color_stop_rgba(1, *TEAL_DEEP, 1)
    ctx.rectangle(0, 0, S, S)
    ctx.set_source(g)
    ctx.fill()
    surf.write_to_png(path)


def draw_glyph(ctx, mono=False):
    """خاتم الختم + ثلاث عقد نسب. mono: مسطّح أبيض لأيقونة أندرويد أحادية اللون."""
    cx = cy = S / 2
    ring_r = S * SAFE * 0.47
    ring_w = S * 0.052

    def paint(cx_, cy_, r_):
        if mono:
            ctx.set_source_rgb(1, 1, 1)
        else:
            ctx.set_source(brass_gradient(cx_, cy_, r_))

    if not mono:
        ctx.save()
        ctx.arc(cx, cy + S * 0.012, ring_r, 0, 2 * math.pi)
        ctx.set_line_width(ring_w)
        ctx.set_source_rgba(0, 0, 0, 0.30)
        ctx.stroke()
        ctx.restore()

    ctx.save()
    ctx.arc(cx, cy, ring_r, 0, 2 * math.pi)
    ctx.set_line_width(ring_w)
    paint(cx, cy, ring_r)
    ctx.stroke()
    ctx.restore()

    if not mono:
        ctx.save()
        ctx.new_sub_path()
        ctx.arc(cx, cy, ring_r + ring_w * 0.30, math.pi * 1.10, math.pi * 1.90)
        ctx.set_line_width(ring_w * 0.26)
        ctx.set_source_rgba(*BRASS_HI, 0.75)
        ctx.stroke()
        ctx.restore()

    nr = S * 0.062
    top = (cx, cy - ring_r * 0.46)
    left = (cx - ring_r * 0.42, cy + ring_r * 0.44)
    right = (cx + ring_r * 0.42, cy + ring_r * 0.44)

    ctx.save()
    ctx.set_line_width(S * 0.030)
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    if mono:
        ctx.set_source_rgb(1, 1, 1)
    else:
        ctx.set_source_rgb(*BRASS)
    ctx.move_to(*top)
    ctx.line_to(cx, cy + ring_r * 0.02)
    ctx.move_to(left[0], cy + ring_r * 0.02)
    ctx.line_to(right[0], cy + ring_r * 0.02)
    ctx.move_to(left[0], cy + ring_r * 0.02)
    ctx.line_to(*left)
    ctx.move_to(right[0], cy + ring_r * 0.02)
    ctx.line_to(*right)
    ctx.stroke()
    ctx.restore()

    for p, r in ((top, nr * 1.18), (left, nr), (right, nr)):
        if mono:
            ctx.save()
            ctx.arc(p[0], p[1], r, 0, 2 * math.pi)
            ctx.set_source_rgb(1, 1, 1)
            ctx.fill()
            ctx.restore()
        else:
            node(ctx, p[0], p[1], r)


def draw_foreground(path, mono=False):
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, S, S)
    ctx = cairo.Context(surf)
    draw_glyph(ctx, mono=mono)
    surf.write_to_png(path)


def draw_legacy(path, size):
    """أيقونة قديمة كاملة: الأرضية + الشكل، بزوايا دائرية."""
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, S, S)
    ctx = cairo.Context(surf)
    r = S * 0.22
    ctx.new_path()
    ctx.arc(r, r, r, math.pi, 1.5 * math.pi)
    ctx.arc(S - r, r, r, 1.5 * math.pi, 2 * math.pi)
    ctx.arc(S - r, S - r, r, 0, 0.5 * math.pi)
    ctx.arc(r, S - r, r, 0.5 * math.pi, math.pi)
    ctx.close_path()
    ctx.clip()
    g = cairo.RadialGradient(S * 0.72, S * 0.24, S * 0.04, S * 0.72, S * 0.24, S * 0.95)
    g.add_color_stop_rgba(0, *TEAL_LIFT, 1)
    g.add_color_stop_rgba(1, *TEAL_DEEP, 1)
    ctx.rectangle(0, 0, S, S)
    ctx.set_source(g)
    ctx.fill()
    draw_glyph(ctx)

    if size == S:
        surf.write_to_png(path)
        return
    small = cairo.ImageSurface(cairo.FORMAT_ARGB32, size, size)
    sc = cairo.Context(small)
    sc.scale(size / S, size / S)
    sc.set_source_surface(surf, 0, 0)
    sc.get_source().set_filter(cairo.FILTER_BEST)
    sc.paint()
    small.write_to_png(path)


ADAPTIVE_XML = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
"""

DENSITIES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
ADAPTIVE_DENSITIES = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}


def scaled(src_png, dst_png, size):
    src = cairo.ImageSurface.create_from_png(src_png)
    out = cairo.ImageSurface(cairo.FORMAT_ARGB32, size, size)
    ctx = cairo.Context(out)
    ctx.scale(size / src.get_width(), size / src.get_height())
    ctx.set_source_surface(src, 0, 0)
    ctx.get_source().set_filter(cairo.FILTER_BEST)
    ctx.paint()
    out.write_to_png(dst_png)


def install(res_dir):
    os.makedirs(os.path.join(res_dir, "mipmap-anydpi-v26"), exist_ok=True)
    with open(os.path.join(res_dir, "mipmap-anydpi-v26", "ic_launcher.xml"), "w") as f:
        f.write(ADAPTIVE_XML)
    for name, px in DENSITIES.items():
        d = os.path.join(res_dir, "mipmap-" + name)
        os.makedirs(d, exist_ok=True)
        draw_legacy(os.path.join(d, "ic_launcher.png"), px)
        a = ADAPTIVE_DENSITIES[name]
        scaled(os.path.join(OUT, "foreground.png"), os.path.join(d, "ic_launcher_foreground.png"), a)
        scaled(os.path.join(OUT, "background.png"), os.path.join(d, "ic_launcher_background.png"), a)
        scaled(os.path.join(OUT, "monochrome.png"), os.path.join(d, "ic_launcher_monochrome.png"), a)
    print("رُكِّبت الأيقونة في " + res_dir)


def main():
    os.makedirs(OUT, exist_ok=True)
    draw_background(os.path.join(OUT, "background.png"))
    draw_foreground(os.path.join(OUT, "foreground.png"))
    draw_foreground(os.path.join(OUT, "monochrome.png"), mono=True)
    draw_legacy(os.path.join(OUT, "preview.png"), S)
    print("الأيقونة في " + OUT)

    if "--install" in sys.argv:
        res = os.path.join(ROOT, "android", "app", "src", "main", "res")
        if not os.path.isdir(os.path.dirname(res)):
            print("لا مجلد android بعد — يُولَّد في CI، والتركيب يجري هناك", file=sys.stderr)
            return 0
        install(res)
    return 0


if __name__ == "__main__":
    sys.exit(main())
