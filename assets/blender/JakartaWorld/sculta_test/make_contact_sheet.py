"""Compose EEVEE preview renders and baked maps into one review sheet."""

import json
import os

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
RENDERS = os.path.join(HERE, "renders")
VIEWS = ["front", "side", "top", "three_quarter", "scale_r15"]
TILE_W, TILE_H = 800, 450


def font(size):
    for name in ("segoeui.ttf", "arial.ttf", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default()


def main():
    with open(os.path.join(HERE, "metrics.json"), encoding="utf-8") as f:
        metrics = json.load(f)
    sheet = Image.new("RGB", (TILE_W * 3, TILE_H * 2 + 60), (24, 25, 28))
    draw = ImageDraw.Draw(sheet)
    title, label = font(26), font(18)
    size = metrics["sizeStuds"]
    draw.text((16, 14), f"{metrics['asset']}  |  Sculta + Blender 5.2 bake  |  EEVEE  |  "
              f"{size[0]} x {size[1]} x {size[2]} studs  |  {metrics['tris']} tris", font=title, fill=(235, 235, 235))
    for i, view in enumerate(VIEWS):
        img = Image.open(os.path.join(RENDERS, f"view_{view}.png")).convert("RGB").resize((TILE_W, TILE_H), Image.LANCZOS)
        x, y = (i % 3) * TILE_W, 60 + (i // 3) * TILE_H
        sheet.paste(img, (x, y))
        fit = metrics["renders"][view]
        tag = f"{view}  ({fit['projection']}, fully in frame: {'yes' if fit['allInside'] else 'NO'})"
        draw.rectangle((x, y, x + TILE_W, y + 30), fill=(0, 0, 0))
        draw.text((x + 10, y + 5), tag, font=label, fill=(255, 255, 255))

    # Last tile: albedo swatches for each baked part.
    x0, y0 = 2 * TILE_W, 60 + TILE_H
    parts = list(metrics["parts"].items())
    sw = TILE_W // len(parts)
    for j, (part, info) in enumerate(parts):
        alb = Image.open(os.path.join(HERE, info["maps"]["Albedo"])).convert("RGB").resize((sw - 8, sw - 8))
        sheet.paste(alb, (x0 + j * sw + 4, y0 + 40))
        draw.text((x0 + j * sw + 6, y0 + 44 + sw), f"{part} albedo", font=label, fill=(230, 230, 230))
        draw.text((x0 + j * sw + 6, y0 + 68 + sw), f"{info['pxPerStud']} px/stud", font=label, fill=(180, 180, 180))
    draw.text((x0 + 10, y0 + 5), "Baked 1K UV maps", font=label, fill=(255, 255, 255))
    out = os.path.join(HERE, "preview_contact_sheet.png")
    sheet.save(out)
    print(out)


if __name__ == "__main__":
    main()
