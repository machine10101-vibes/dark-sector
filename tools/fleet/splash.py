"""Build the startup screen from the same art as the in-engine menu."""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[2]
ui = ROOT / "ui"
sky = Image.open(ROOT / "world/renders/reach.webp").convert("RGB")
size = (960, 540)
mask = ImageOps.invert(Image.radial_gradient("L")).resize(size)
frame = Image.composite(ImageOps.fit(sky, size), Image.new("RGB", size, "#030a14"), mask)
hull = Image.open(ROOT / "ships/renders/kestrel_portrait.webp").convert("RGBA")
hull.thumbnail((476, 210), Image.Resampling.LANCZOS)
frame.paste(hull, ((size[0] - hull.width) // 2, 210 - hull.height // 2), hull)
draw = ImageDraw.Draw(frame)
title = ImageFont.truetype(ui / "fonts/orbitron.ttf", 56)
region = ImageFont.truetype(ui / "fonts/rajdhani.ttf", 20)
draw.text((480, 361), "DARK SECTOR", "#effaff", font=title, anchor="mm")
draw.text((480, 419), "A S H E N    R E A C H", "#9fe6fa", font=region, anchor="mm")
for x in [310, 588]:
    draw.line((x, 418, x + 62, 418), fill="#ce965e", width=2)
frame.save(ui / "splash.png", optimize=True)
