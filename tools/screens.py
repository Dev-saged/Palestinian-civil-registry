#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""ينشر صور الشاشات المولَّدة من test/screens_test.dart إلى فرع `screens`.

    python3 tools/screens.py publish build/screens

ينتج لوحة واحدة تجمع كل الشاشات (sheet.png) ليمكن الحكم على التناسق بنظرة واحدة —
وهذا ما يطلبه فحص التكوين: «ضع كل الشاشات في ورقة واحدة» — ثم يدفع كل الصور إلى فرع
يتيم `screens` يُفتح من الموبايل.

يعمل فقط حين يكون في البيئة GITHUB_TOKEN وGITHUB_REPOSITORY (أي داخل Actions).
بلا شبكة أو بلا صلاحية: يبني اللوحة ويخرج بلا خطأ — الخطوة في CI مُعلَّمة
continue-on-error أصلاً، فلا يسقط البناء بسبب معرض صور.
"""
import os
import subprocess
import sys
import tempfile

COLS = 3
PAD = 24
LABEL_H = 34


def sh(*args, **kw):
    return subprocess.run(args, check=kw.pop("check", True), capture_output=True, text=True, **kw)


def build_sheet(src_dir, out_path):
    try:
        from PIL import Image, ImageDraw
    except ImportError:
        print("pillow غير مثبَّتة — تخطّي اللوحة المجمَّعة", file=sys.stderr)
        return None

    names = sorted(f for f in os.listdir(src_dir) if f.endswith(".png") and f != "sheet.png")
    if not names:
        return None

    shots = [(n, Image.open(os.path.join(src_dir, n)).convert("RGB")) for n in names]
    w = max(im.width for _, im in shots)
    h = max(im.height for _, im in shots)
    rows = (len(shots) + COLS - 1) // COLS
    sheet = Image.new(
        "RGB",
        (COLS * w + (COLS + 1) * PAD, rows * (h + LABEL_H) + (rows + 1) * PAD),
        (24, 33, 30),
    )
    draw = ImageDraw.Draw(sheet)
    for i, (name, im) in enumerate(shots):
        r, c = divmod(i, COLS)
        x = PAD + c * (w + PAD)
        y = PAD + r * (h + LABEL_H + PAD)
        sheet.paste(im, (x, y))
        draw.text((x + 2, y + h + 9), os.path.splitext(name)[0], fill=(214, 206, 190))
    sheet.save(out_path)
    print("اللوحة المجمَّعة: {} ({} شاشة)".format(out_path, len(shots)))
    return out_path


def publish(src_dir):
    if not os.path.isdir(src_dir):
        print("لا مجلد صور: " + src_dir, file=sys.stderr)
        return 0

    build_sheet(src_dir, os.path.join(src_dir, "sheet.png"))

    token = os.environ.get("GITHUB_TOKEN")
    repo = os.environ.get("GITHUB_REPOSITORY")
    if not (token and repo):
        print("خارج Actions — اللوحة بُنيت ولم تُدفَع", file=sys.stderr)
        return 0

    sha = os.environ.get("GITHUB_SHA", "")[:7]
    names = sorted(f for f in os.listdir(src_dir) if f.endswith(".png"))
    lines = ["# صور الشاشات", "", "آخر بناء: `{}`".format(sha or "—"), ""]
    if "sheet.png" in names:
        lines += ["## كل الشاشات في لوحة واحدة", "", "![sheet](sheet.png)", ""]
    lines.append("## كل شاشة على حدة")
    lines.append("")
    for n in names:
        if n == "sheet.png":
            continue
        lines += ["### " + os.path.splitext(n)[0], "", "![{0}]({0})".format(n), ""]

    with tempfile.TemporaryDirectory() as tmp:
        sh("git", "init", "-q", "-b", "screens", tmp)
        for n in names:
            with open(os.path.join(src_dir, n), "rb") as fh:
                data = fh.read()
            with open(os.path.join(tmp, n), "wb") as fh:
                fh.write(data)
        with open(os.path.join(tmp, "README.md"), "w", encoding="utf-8") as fh:
            fh.write("\n".join(lines))
        sh("git", "-C", tmp, "add", "-A")
        sh("git", "-C", tmp, "-c", "user.name=github-actions",
           "-c", "user.email=github-actions@github.com",
           "commit", "-q", "-m", "screens: " + (sha or "build"))
        url = "https://x-access-token:{}@github.com/{}.git".format(token, repo)
        r = sh("git", "-C", tmp, "push", "-q", "--force", url, "screens:screens", check=False)
        if r.returncode != 0:
            print("تعذّر الدفع إلى فرع screens: " + (r.stderr or "")[-300:], file=sys.stderr)
            return 0
    print("نُشرت {} صورة إلى فرع screens".format(len(names)))
    return 0


def main():
    if len(sys.argv) >= 3 and sys.argv[1] == "publish":
        return publish(sys.argv[2])
    print(__doc__)
    return 1


if __name__ == "__main__":
    sys.exit(main())
