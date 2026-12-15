"""Bake the manor's small local gravel coverage map from scarlet_site.gd."""
from pathlib import Path
import re

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent
SOURCE = (ROOT / "godot/scripts/env/scarlet_site.gd").read_text()
points = re.search(r"const PATH := \[(.*?)\]", SOURCE, re.S)[1]
point_pair = r"Vector2\((-?[0-9.]+),\s*(-?[0-9.]+)\)"
route = np.asarray(re.findall(point_pair, points), dtype=np.float32)
rect = re.search(r"const TRAIL_RECT := Rect2\(([^)]*)\)", SOURCE)[1]
left, bottom, width, height = map(float, rect.split(","))
size = 512
x, z = np.meshgrid(left + (np.arange(size) + .5) * width / size,
                   bottom + (np.arange(size) + .5) * height / size)
d2 = np.full_like(x, np.inf)
chainage = np.zeros_like(x)
walked = 0.
for a, b in zip(route[:-1], route[1:]):
    direction = b - a
    length = np.linalg.norm(direction)
    dx, dz = x - a[0], z - a[1]
    t = np.clip((dx*direction[0] + dz*direction[1]) / length**2, 0., 1.)
    d = (dx-t*direction[0])**2 + (dz-t*direction[1])**2
    chainage = np.where(d < d2, walked + t*length, chainage)
    d2 = np.minimum(d2, d)
    walked += length

def smooth(low, high, val):
    q = np.clip((val-low)/(high-low), 0., 1.)
    return q*q*(3.-2.*q)

# Near the shore the taper opens to a worn grassy turnout, not a concrete pad.
gate = 1.-smooth(3., 31., chainage)
turnout = smooth(walked-19., walked-3., chainage)
width = 1.55 + gate*.62 + turnout*.60
scallop = .13*np.sin(x*.58+z*.31) + .14*np.sin(x*.83-z*.43) + .10*np.sin(z*1.65+x*.40)
dist = np.sqrt(d2) + scallop*(1.-.75*gate)
trail = 1.-smooth(width-.27, width+.60, dist)
gate_z = route[0, 1]
trail *= smooth(gate_z-.09, gate_z+.40, z)
trail *= (1.-.5*smooth(walked-9., walked, chainage))
image = Image.fromarray(np.uint8(np.round(trail*255)), "L")
target = ROOT / "godot/architecture/scarlet/scarlet_trail_mask.png"
image.save(target, optimize=True)
print(f"{target.name}: {walked:.1f} m walking path, dry-bank taper to front gate")

# A small bitmap sign reuses Noto Serif CJK (SIL OFL, see licenses/). No
# additional runtime font/sprite package is required for the one glyph set.
from PIL import ImageDraw, ImageFont

label = Image.new("RGBA", (384, 100))
draw = ImageDraw.Draw(label)
font = ImageFont.truetype("/usr/share/fonts/opentype/noto/NotoSerifCJK-Regular.ttc", 64, index=2)
draw.text((150, 45), "红魔馆", anchor="mm", font=font, fill="#f1dfb7")
draw.line((270, 46, 337, 46), fill="#f1dfb7", width=7)
draw.polygon(((345,46), (320,29), (320,62)), fill="#f1dfb7")
label.save(target.with_name("scarlet_trailhead.png"), optimize=True)
