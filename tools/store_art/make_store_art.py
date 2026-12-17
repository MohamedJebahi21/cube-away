#!/usr/bin/env python3
"""Rebuild the Play icon, launcher icons, feature graphic and framed screenshots.

    python tools/store_art/make_store_art.py

Needs Pillow and rsvg-convert. Screenshots are framed from the desktop captures
in docs/design/implemented/*-1080x2400.png; swap in phone captures of the
release build when you have them (same file names), then rerun.
"""
import subprocess, tempfile
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import cube

ROOT = Path(__file__).resolve().parents[2]
FONT = ROOT / "assets/fonts/Fredoka-Variable.ttf"
CAPS = ROOT / "docs/design/implemented"
SHOTS = [("game", "Tap an arrow to", "slide it off the cube", "#FF7A6B", "#FFFFFF"),
         ("daily", "A fresh puzzle", "every day", "#86C5F4", "#FFFFFF"),
         ("level-map", "100 levels", "across 5 worlds", "#7FD9B8", "#4A3A33"),
         ("complete", "Fewer blocked taps,", "more stars", "#FFD66B", "#4A3A33"),
         ("skins", "Earn stars to unlock", "new cube skins", "#FF7A6B", "#FFFFFF"),
         ("home", "Calm, offline,", "no ads", "#86C5F4", "#FFFFFF")]


def font(size, weight):
    f = ImageFont.truetype(str(FONT), size)
    f.set_variation_by_axes([weight])
    return f


def svg_png(svg, out):
    with tempfile.NamedTemporaryFile("w", suffix=".svg", delete=False) as t:
        t.write(svg)
    subprocess.run(["rsvg-convert", t.name, "-o", str(out)], check=True)


def icons():
    svg_png(cube.icon_svg(), ROOT / "assets/store/play_icon_512.png")
    rounded = cube.icon_svg(rounded=112)
    (ROOT / "icon.svg").write_text(rounded)
    tmp = Path(tempfile.mkdtemp()) / "r.png"
    svg_png(rounded, tmp)
    Image.open(tmp).resize((192, 192), Image.LANCZOS).save(ROOT / "assets/android/launcher_192.png")
    svg_png(cube.fg_svg(), ROOT / "assets/android/adaptive_foreground_432.png")
    Image.new("RGB", (432, 432), "#FF7A6B").save(ROOT / "assets/android/adaptive_background_432.png")


def feature_graphic():
    svg = ('<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="500"><rect width="1024" height="500" fill="#FBF3E4"/>'
           '<circle cx="250" cy="250" r="205" fill="#FF7A6B"/>' + cube.shadow(250, 235, 128, "#E8655A") + cube.cube(250, 235, 128) + "</svg>")
    out = ROOT / "assets/store/feature_graphic_1024x500.png"
    svg_png(svg, out)
    im = Image.open(out).convert("RGB")
    d = ImageDraw.Draw(im)
    d.text((500, 128), "EXIT VECTOR", font=font(74, 700), fill="#FF7A6B")
    d.rounded_rectangle((504, 232, 600, 244), radius=6, fill="#7FD9B8")
    d.text((502, 270), "Clear the cube,", font=font(40, 500), fill="#4A3A33")
    d.text((502, 318), "one arrow at a time.", font=font(40, 500), fill="#4A3A33")
    d.text((504, 392), "100 LEVELS  ·  DAILY PUZZLES", font=font(24, 600), fill="#9A8A80")
    im.save(out)


def screenshots():
    out_dir = ROOT / "docs/store/screenshots"
    out_dir.mkdir(parents=True, exist_ok=True)
    W, H = 1080, 1920
    for i, (name, l1, l2, bg, ink) in enumerate(SHOTS, 1):
        im = Image.new("RGB", (W, H), bg)
        d = ImageDraw.Draw(im)
        f = font(76, 650)
        for j, line in enumerate((l1, l2)):
            d.text(((W - d.textlength(line, font=f)) / 2, 80 + j * 96), line, font=f, fill=ink)
        shot = Image.open(CAPS / f"{name}-1080x2400.png").convert("RGB")
        h = 1560
        w = round(shot.width * h / shot.height)
        shot = shot.resize((w, h), Image.LANCZOS)
        x, y = (W - w) // 2, 316
        shadow = Image.new("L", (W, H), 0)
        ImageDraw.Draw(shadow).rounded_rectangle((x, y + 16, x + w, y + h + 16), 48, fill=45)
        im.paste(Image.new("RGB", (W, H), "#000000"), (0, 0), shadow.filter(ImageFilter.GaussianBlur(24)))
        mask = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), 48, fill=255)
        im.paste(shot, (x, y), mask)
        im.save(out_dir / f"{i:02d}-{name}-1080x1920.png")


if __name__ == "__main__":
    icons()
    feature_graphic()
    screenshots()
    print("store art rebuilt")
