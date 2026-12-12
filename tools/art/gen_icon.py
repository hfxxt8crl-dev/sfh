#!/usr/bin/env python3
"""App icon (1024x1024, opaque as the App Store requires) + asset catalog metadata."""
import json, math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
root = sys.argv[1] if len(sys.argv) > 1 else "."
S = 2; N = 1024 * S
im = Image.new("RGB", (N, N)); px = np.zeros((N, N, 3), dtype=np.float32)
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32) / N
px[..., 0] = 26 + 150 * np.exp(-((xx - .5) ** 2 + (yy - .86) ** 2) * 5)          # ember glow rising from the bottom
px[..., 1] = 18 + 52 * np.exp(-((xx - .5) ** 2 + (yy - .9) ** 2) * 7)
px[..., 2] = 24 + 10 * np.exp(-((xx - .5) ** 2 + (yy - .9) ** 2) * 7)
im = Image.fromarray(np.clip(px, 0, 255).astype(np.uint8)); d = ImageDraw.Draw(im, "RGBA")
rng = np.random.default_rng(5)
for _ in range(220):                                                                 # drifting ash and sparks
    x, y = rng.random() * N, rng.random() ** 0.7 * N; r = rng.uniform(1.5, 6) * S; hot = rng.random() < 0.3
    d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 170, 70, 210) if hot else (200, 195, 190, 120))
def P(x, y): return (x * N, y * N)
d.rectangle([P(.485, .2), P(.515, .9)], fill=(70, 46, 30, 255))                      # pole
d.ellipse([P(.48, .17), P(.52, .22)], fill=(232, 200, 80, 255))
flag = [P(.515, .24), P(.80, .30), P(.72, .38), P(.80, .47), P(.72, .55), P(.515, .52)]    # the banner
d.polygon(flag, fill=(201, 64, 47, 255)); d.line(flag + [flag[0]], fill=(132, 38, 28, 255), width=int(0.008 * N))
d.line([P(.55, .38), P(.74, .38)], fill=(232, 200, 80, 255), width=int(0.012 * N))
d.polygon([P(.3, .98), P(.7, .98), P(.62, .88), P(.38, .88)], fill=(14, 10, 10, 255))        # silhouette of the bearer's ridge
im = im.resize((1024, 1024), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.4))
d2 = f"{root}/ios/Assets.xcassets"; os.makedirs(f"{d2}/AppIcon.appiconset", exist_ok=True); os.makedirs(f"{d2}/LaunchBG.colorset", exist_ok=True)
im.save(f"{d2}/AppIcon.appiconset/icon-1024.png")
json.dump({"images": [{"filename": "icon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}], "info": {"author": "xcode", "version": 1}}, open(f"{d2}/AppIcon.appiconset/Contents.json", "w"), indent=2)
json.dump({"colors": [{"idiom": "universal", "color": {"color-space": "srgb", "components": {"red": "0.102", "green": "0.071", "blue": "0.094", "alpha": "1.000"}}}], "info": {"author": "xcode", "version": 1}}, open(f"{d2}/LaunchBG.colorset/Contents.json", "w"), indent=2)
json.dump({"info": {"author": "xcode", "version": 1}}, open(f"{d2}/Contents.json", "w"), indent=2)
print("icon written")
