"""Render launcher and Play graphics. Requires Pillow and two font file paths."""

import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
TEAL = "#076d65"
CREAM = "#e0fff5"


def clock(draw, center, radius, color):
    x, y = center
    width = max(1, round(radius * 0.20))
    draw.ellipse((x - radius, y - radius, x + radius, y + radius), outline=color, width=width)
    draw.line([(x, y - radius * 0.57), (x, y), (x + radius * 0.43, y + radius * 0.25)],
              fill=color, width=width, joint="curve")
    for a, b in ((x, y - radius * 0.57), (x + radius * 0.43, y + radius * 0.25)):
        dot = width / 2
        draw.ellipse((a - dot, b - dot, a + dot, b + dot), fill=color)
    draw.rounded_rectangle((x - radius * 0.37, y - radius * 1.39,
                            x + radius * 0.37, y - radius * 1.19),
                           radius=width / 2, fill=color)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bold-font", required=True)
    parser.add_argument("--regular-font", required=True)
    args = parser.parse_args()
    assets = ROOT / "store-assets"
    assets.mkdir(exist_ok=True)
    icon = Image.new("RGB", (512, 512), TEAL)
    clock(ImageDraw.Draw(icon), (256, 280), 120, "white")
    icon.convert("RGBA").save(assets / "play-icon.png", optimize=True)
    resource = ROOT / "android/app/src/main/res"
    for qualifier, size in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)):
        icon.resize((size, size), Image.Resampling.LANCZOS).save(resource / f"mipmap-{qualifier}/ic_launcher.png")
    feature = Image.new("RGB", (1024, 500), "#092b29")
    draw = ImageDraw.Draw(feature)
    draw.ellipse((660, 60, 1000, 400), fill=TEAL)
    clock(draw, (830, 251), 83, CREAM)
    heading = ImageFont.truetype(args.bold_font, 63)
    body = ImageFont.truetype(args.regular_font, 26)
    draw.multiline_text((74, 124), "Work Hours\nTracker", font=heading, fill="white", spacing=1)
    draw.text((76, 323), "Track shifts, breaks and overtime", font=body, fill=CREAM)
    feature.save(assets / "feature-graphic.png", optimize=True)


if __name__ == "__main__":
    main()
