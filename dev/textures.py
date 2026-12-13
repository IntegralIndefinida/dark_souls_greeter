"""Generates img/: logo wear, menu glow, scroll chevron. Run from the repo root: python dev/textures.py"""
import numpy as np
from PIL import Image, ImageDraw

rng = np.random.default_rng(3)

# Logo wear: black specks and short scratches on transparent, laid over the white logo on a black screen.
w, h, n = 2400, 400, 1300
wear = Image.new("RGBA", (w, h))
d = ImageDraw.Draw(wear)
for x, y, r in zip(rng.uniform(0, w, n), rng.uniform(0, h, n), rng.exponential(2.0, n) + 0.6):
    k = int(rng.integers(4, 8))  # irregular chips, not round dots
    a = np.sort(rng.uniform(0, 2 * np.pi, k))
    rr = r * rng.uniform(0.4, 1.3, k)
    d.polygon(list(zip(x + rr * np.cos(a), y + rr * np.sin(a))), fill="black")
for x, y, length in zip(rng.uniform(0, w, 90), rng.uniform(0, h, 90), rng.uniform(8, 45, 90)):
    d.line([x, y, x + length, y + rng.uniform(-3, 3)], fill="black", width=int(rng.integers(1, 3)))
wear.save("img/wear.png")

# Gold elliptical glow behind the selected menu item.
yy, xx = np.mgrid[-1:1:64j, -1:1:512j]
glow = np.zeros((64, 512, 4), np.uint8)
glow[..., :3] = (176, 128, 32)
glow[..., 3] = (np.clip(1 - np.hypot(xx, yy), 0, 1) ** 1.5 * 255).astype(np.uint8)
Image.fromarray(glow).save("img/glow.png")

# Scroll chevron, pointing up; the QML mirrors it for the bottom one.
chevron = Image.new("RGBA", (64, 32))
ImageDraw.Draw(chevron).line([(4, 28), (32, 4), (60, 28)], fill=(160, 160, 160, 255), width=4, joint="curve")
chevron.save("img/chevron.png")
