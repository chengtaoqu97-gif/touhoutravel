"""Refresh the 480 canopy height, material, sky and distance channels around the village only."""

import ast
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt

root = Path(__file__).resolve().parents[1] / "godot"
source = root / "canopy_probes.png"
lots = ast.literal_eval((root / "architecture/village/blocks.gd").read_text().split(":=")[1].strip())
data = np.array(Image.open(source))
dx, dz = 7200 / 2048, 5000 / 2048
# Centre at (-2520, -900), in the same projection as canopy_raytrace.
window = data[700:940, 508:676]
z, x = np.mgrid[700:940, 508:676]
x, z = (x + 0.5) * dx - 2080, (z + 0.5) * dz - 2000
height = window[:, :, 0] * (32.0 / 255)
tag = window[:, :, 2]
inner = (abs(x) < 84) & (abs(z) < 98)
height[inner] = 0
tag[inner] = 0
for cx, cz, w, d, eave, ridge in lots + [
    [19.9, 34.2, 3.6, 3.6, 12, 15],
    [-58, -74, 14, 12, 5, 8.6],
    [58, -74, 14, 12, 5, 8.6],
    [-36, 72, 21, 14, 6, 10.2],
    [36, 72, 22, 14.5, 6.6, 11],
    [-60, 72, 14.5, 12.5, 5.2, 8.8],
    [60, 72, 14.5, 12.5, 5.4, 8.8],
    [0, 98, 23, 8, 6, 13],
    [-24.7, -23.0, 5.6, 13.0, 3.8, 5.5],
    [81.5, 20.8, 3.0, 3.0, 2.2, 3.3],
    [-114.5, 31.0, 14.5, 13.5, 3.8, 7.6],
]:
    q = np.maximum(abs(x - cx) / (w * 0.5 + 0.35), abs(z - cz) / (d * 0.5 + 0.35))
    mask = q < 1
    height[mask] = ridge - (ridge - eave) * q[mask]
    tag[mask] = 64
for cz, trees in [(7.6, [-40, -20, -6, 11, 25, 52]), (20.5, [-49, -34, -15, 12, 34, 55])]:
    for cx in trees:
        mask = np.hypot(x - cx, z - cz) < 3.4
        height[mask] = 7.0
        tag[mask] = 217
sky = np.zeros_like(height)
for angle in np.arange(24) * np.pi / 12:
    horizon = np.zeros_like(height)
    for r in np.arange(3, 93, 3):
        offset = round(np.sin(angle) * r / dz), round(np.cos(angle) * r / dx)
        horizon = np.maximum(horizon, (np.roll(height, offset, axis=(0, 1)) - 1.0) / r)
    sky += 1 / (1 + horizon**2) / 24
local = (abs(x) < 136) & (abs(z) < 126)
window[:, :, 0] = np.rint(height * 255 / 32)
window[:, :, 1][local] = np.rint(255 * (0.18 + 0.82 * sky[local]))
sdf = distance_transform_edt(height < 1.1, sampling=(dz, dx))
window[:, :, 3][local] = np.rint(np.minimum(sdf[local] / 96, 1) * 255)
Image.fromarray(data).save(source)
