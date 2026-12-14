"""Simulator captures side by side, each cropped, scaled to one height (aspect kept), label underneath.
usage: compose_fit.py <out> <img> <x0,y0,x1,y1|full> <label> [<img> <box> <label> ...]"""
import sys
from PIL import Image, ImageDraw, ImageFont

out_path = sys.argv[1]
items = list(zip(sys.argv[2::3], sys.argv[3::3], sys.argv[4::3]))
PANEL_H, GAP, LABEL_H, PAD = 737, 28, 60, 28
font = ImageFont.truetype("/System/Library/Fonts/STHeiti Medium.ttc", 26)

panels = []
for path, box, label in items:
    img = Image.open(path).convert("RGB")
    if box != "full":
        img = img.crop(tuple(int(v) for v in box.split(",")))
    w = round(img.width * PANEL_H / img.height)
    panels.append((img.resize((w, PANEL_H), Image.LANCZOS), label))

width = PAD * 2 + sum(p.width for p, _ in panels) + GAP * (len(panels) - 1)
sheet = Image.new("RGB", (width, PAD + PANEL_H + LABEL_H + PAD), (245, 245, 245))
draw = ImageDraw.Draw(sheet)
x = PAD
for img, label in panels:
    sheet.paste(img, (x, PAD))
    tw = draw.textlength(label, font=font)
    draw.text((x + (img.width - tw) / 2, PAD + PANEL_H + 16), label, fill=(40, 40, 40), font=font)
    x += img.width + GAP
sheet.save(out_path)
print(out_path, sheet.size)
