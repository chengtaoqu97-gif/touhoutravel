"""Bake periodic scalar noise for the procedural summer sky. RGB stores
cloud-bank density, rounded cloudlets, and small filaments in a reusable tile.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

SIZE = 384
rng = np.random.default_rng(35081)


def noise(radius):
    values = gaussian_filter(rng.normal(size=(SIZE, SIZE)), radius, mode="wrap")
    return (values - values.mean()) / values.std()


def cloudlets():
    y, x = np.mgrid[:SIZE, :SIZE] / SIZE
    density = np.zeros_like(x)
    for _ in range(113):
        center = rng.uniform(0, 1, 2)
        width = rng.uniform(.028, .078)
        dx = ((x - center[0] + .5) % 1 - .5) / width
        dy = ((y - center[1] + .5) % 1 - .5) / (width * rng.uniform(.72, 1.20))
        mound = np.maximum(0, 1 - dx*dx - dy*dy) ** .71 * rng.uniform(.68, 1.15)
        density += mound**6
    return np.clip(density ** (1/6), 0, 1)


def bake():
    base = .50 + .136*noise(23) + .055*noise(9) + .022*noise(3.3)
    lobes = .14 + .72*cloudlets() + .035*noise(3)
    filaments = .50 + .15*noise((2.2, 8.5)) + .054*noise((.85, 3.4))
    channels = np.clip(np.dstack((base,lobes,filaments)),0,1)
    dest = Path(__file__).resolve().parent / "godot" / "summer_cloud_noise.png"
    Image.fromarray(np.rint(channels * 255).astype(np.uint8)).save(dest, optimize=True)


if __name__ == "__main__":
    bake()
