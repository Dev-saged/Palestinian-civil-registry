#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""فحص الواجهة: يعدّ ما يمكن عدّه قبل النظر بالعين.

لا يحكم على الجمال — يكشف ما يُنسى عادةً: شاشة بلا أي حركة، لون مكتوب بيده خارج
BrandConfig، دوّار بدل هيكل تحميل، ارتفاع ثابت على حاوية نص (يُقطَع عند خط 200%)،
إيموجي، وحركة لا تحترم إيقاف الحركة، وتطبيق يُرسم تحت شريط الحالة وأزرار التنقل.

    python3 tools/ui_audit.py            # كل الشاشات
    python3 tools/ui_audit.py lib/ui/search
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

MOTION_SIGNALS = ("StaggeredEntrance", "PressScale", "Skeleton", "AnimatedNumber",
                  "AnimatedSwitcher", "Hero(", "AnimatedContainer", "AnimatedOpacity",
                  "TweenAnimationBuilder", "AnimationController", "AnimatedScale",
                  "AnimatedSize", "AnimatedAlign", "AnimatedPadding")
ANIMATION_APIS = ("AnimationController", "AnimatedContainer", "AnimatedOpacity",
                  "TweenAnimationBuilder", "AnimatedSwitcher", "AnimatedScale")
MOTION_GUARDS = ("motionEnabled", "disableAnimations", "MotionSpecs")

HEX = re.compile(r"Color\(0x[0-9a-fA-F]{6,8}\)|#[0-9a-fA-F]{6}\b")
# ارتفاع حاوية حقيقي يبدأ من 8؛ ما دونه ارتفاع سطر داخل TextStyle
FIXED_H = re.compile(r"(?:height|minHeight|maxHeight):\s*(\d+(?:\.\d+)?)")
EMOJI = re.compile("[\U0001F000-\U0001FAFF\u2600-\u27BF\uFE0F]")
WIDGET = re.compile(r"class\s+\w+\s+extends\s+(?:Stateless|Stateful)Widget")
TEXTISH = ("Text(", "RichText(", "TextSpan(", "textTheme")

ALLOW_HEX = {"lib/config/brand_config.dart", "lib/config/oklch.dart", "lib/config/app_theme.dart"}

# الأيقونات رسم متجه لا شاشة؛ والطقم نفسه هو مصدر الحركة
NO_MOTION_NEEDED = ("lib/ui/icons/", "lib/ui/motion/", "lib/ui/engine/", "lib/ui/system_bars.dart")


def dart_files(base):
    for d, _, files in os.walk(base):
        if "/.dart_tool" in d or "/build" in d:
            continue
        for f in files:
            if f.endswith(".dart") and not f.endswith(".g.dart"):
                yield os.path.join(d, f)


def audit(path):
    rel = os.path.relpath(path, ROOT)
    src = open(path, encoding="utf-8").read()
    lines = src.splitlines()
    out = []

    if "/ui/" in rel and WIDGET.search(src) and not rel.startswith(NO_MOTION_NEEDED):
        if not any(s in src for s in MOTION_SIGNALS):
            out.append((rel, 0, "flat", "شاشة أو عنصر واجهة بلا أي إشارة حركة — استعمل طقم lib/ui/motion"))

    if rel not in ALLOW_HEX:
        for i, ln in enumerate(lines, 1):
            if HEX.search(ln) and "//" not in ln.split("Color")[0]:
                out.append((rel, i, "hardcoded-color", "لون مكتوب بيده خارج BrandConfig: " + ln.strip()[:70]))

    for i, ln in enumerate(lines, 1):
        if ("CircularProgressIndicator" in ln or "LinearProgressIndicator" in ln) \
                and "value:" not in ln and "value:" not in "".join(lines[i:i + 3]):
            out.append((rel, i, "spinner", "دوّار غير محدَّد بدل Skeleton — الهيكل يُظهر شكل المحتوى القادم"))
        if EMOJI.search(ln):
            out.append((rel, i, "emoji", "إيموجي في الواجهة: " + ln.strip()[:60]))

    for i, ln in enumerate(lines, 1):
        m = FIXED_H.search(ln)
        if m and float(m.group(1)) >= 8 and any(t in ln for t in TEXTISH):
            out.append((rel, i, "fixed-height-text", "ارتفاع ثابت على حاوية نص — يُقطَع عند خط 200%: " + m.group(0)))

    if any(a in src for a in ANIMATION_APIS) and not any(g in src for g in MOTION_GUARDS):
        out.append((rel, 0, "ignores-reduced-motion", "حركة بلا فحص motionEnabled — لا تحترم «إيقاف الحركة»"))

    return out


def main():
    base = os.path.join(ROOT, sys.argv[1]) if len(sys.argv) > 1 else os.path.join(ROOT, "lib")
    findings = []
    for f in sorted(dart_files(base)):
        findings += audit(f)

    # حدود النظام (sajed-brain/features/system-bars.md): غلاف واحد في MaterialApp.builder.
    srcs = [open(f, encoding="utf-8").read() for f in dart_files(os.path.join(ROOT, "lib"))]
    if not any("SystemBarsFrame" in x for x in srcs):
        findings.append(("lib/app.dart", 0, "system-bars",
                         "لا SystemBarsFrame في MaterialApp.builder — المحتوى يدخل تحت شريط الحالة وأزرار التنقل"))

    if not findings:
        print("لا ملاحظات قابلة للعدّ. انظر إلى اللقطة الآن: فحص التكوين في flutter-ui-motion.")
        return 0

    by_kind = {}
    for rel, line, kind, msg in findings:
        by_kind.setdefault(kind, []).append((rel, line, msg))

    for kind in sorted(by_kind, key=lambda k: -len(by_kind[k])):
        items = by_kind[kind]
        print("\n== {} ({}) ==".format(kind, len(items)))
        for rel, line, msg in items:
            print("  {}{}: {}".format(rel, ":" + str(line) if line else "", msg))

    print("\nالمجموع: {} ملاحظة في {} ملفاً".format(
        len(findings), len({f[0] for f in findings})))
    print("أصلح بحسب الأثر، شاشة واحدة في كل مرة، ثم أعد التشغيل.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
