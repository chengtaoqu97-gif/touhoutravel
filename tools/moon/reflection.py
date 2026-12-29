"""Project baked courtyard façades onto the four pond banks. Alpha tags lit windows and sky."""

import numpy as np
from PIL import Image
from pathlib import Path
import glob

images = []
meshes = []
for name in sorted(glob.glob("06/*.bin")):
    if "distant" in name or "bank" in name:
        continue
    with open(name, "rb") as f:
        n = int(np.fromfile(f, "i", 1)[0])
        v = np.fromfile(f, "f", 3 * n).reshape(n, 3)
        f.seek(12 * n, 1)
        c = np.fromfile(f, "f", 4 * n).reshape(n, 4)
        t = np.fromfile(f, "i").reshape(-1, 3)
        meshes.append((v, c, t))
# Flat-lit albedo, rasterised at two samples per output texel.
from PIL import ImageDraw

for axis, sign in [(2, -1), (2, 1), (0, 1), (0, -1)]:
    img = Image.new("RGBA", (1536, 624), (140, 188, 215, 255))
    draw = ImageDraw.Draw(img)
    faces = []
    for v, c, t in meshes:
        screen = np.stack(
            [(v[:, 2 if axis == 0 else 0] + (-11 if axis == 0 else 1.5) + 16) * 48, 624 - v[:, 1] * 48], 1
        )
        depth = (v[:, axis] + (1.5 if axis == 0 else -11)) * sign
        sel = (depth[t].mean(1) > 6.8) & (v[t, 1].max(1) > 0.0)
        q = t[sel]
        uv = screen[q]
        colors = np.round(255 * c[q[:, 0], :3]).clip(0, 255).astype(int)
        alpha = np.where(np.isin(c[q[:, 0], 3], (6, 7)), 215, 26)
        faces.extend(
            zip(depth[q].mean(1), uv.reshape(-1, 6).tolist(), np.column_stack([colors, alpha]).tolist())
        )
    for _, poly, col in sorted(faces, key=lambda a: -a[0]):
        draw.polygon(poly, tuple(col))
    images.append(np.asarray(img))
Image.fromarray(np.vstack(images)).resize((768, 1248), Image.Resampling.LANCZOS).save(
    Path(__file__).resolve().parents[2] / "godot/architecture/moon/mirror.png"
)
