"""Bake the world-space normals and the signed trail offset used by the regional terrain."""
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parent / "godot"


def normal_field():
    pixels = np.asarray(Image.open(ROOT / "atlas_height.png").convert("RGB"), dtype=np.float32)
    height = -64 + (pixels[:, :, 0] * 256 + pixels[:, :, 1]) * (2048 / 65535)
    dz, dx = np.gradient(height, 10000 / 2048, 12000 / 2048)
    normalization = 1 / np.sqrt(1 + dx * dx + dz * dz)
    data = np.zeros((1025, 1025, 3), dtype=np.float32)
    data[:, :, 0] = (-dx * normalization)[::2, ::2] * 0.5 + 0.5
    data[:, :, 1] = (-dz * normalization)[::2, ::2] * 0.5 + 0.5
    # At the atlas sample spacing an unsigned offset would lose narrow paths
    # between texels. Interpolate a signed line distance inside the road band.
    route = np.asarray(json.loads((ROOT / "geography-v3.json").read_text())["line"])
    tangents = np.gradient(route, axis=0)
    tangents /= np.maximum(0.01, np.linalg.norm(tangents, axis=1, keepdims=True))
    route_index = cKDTree(route)
    xs = np.linspace(-8500, 3500, 1025)
    for index, z in enumerate(np.linspace(-5700, 4300, 1025)):
        points = np.column_stack((xs, np.full_like(xs, z)))
        _, near = route_index.query(points)
        offset = points - route[near]
        side = tangents[near, 0] * offset[:, 1] - tangents[near, 1] * offset[:, 0]
        data[index, :, 2] = np.clip(side / 80 + 0.5, 0, 1)
    Image.fromarray(np.rint(data * 255).astype('uint8')).save(ROOT / 'atlas_slopes.png', optimize=True)


def brush_noise():
    rng = np.random.default_rng(50673)
    yy, xx = np.indices((256, 256), dtype=float)

    def noise(w, h):
        grid = rng.uniform(0, 1, (h, w))
        return map_coordinates(grid, [yy / 256 * h, xx / 256 * w], order=3, mode='grid-wrap')

    broad = noise(5, 5) * .53 + noise(13, 14) * .30 + noise(38, 31) * .17
    crowns = noise(17, 20) * .43 + noise(32, 35) * .37 + noise(65, 66) * .20
    brush = noise(5, 23) * .48 + noise(13, 39) * .33 + noise(22, 68) * .19
    data = np.stack([broad, crowns, brush], axis=-1)
    Image.fromarray(np.rint(np.clip(data, 0, 1) * 255).astype('uint8')).save(ROOT / "atlas_brush.png", optimize=True)


def surface_relief():
    """Bake fine height gradients and contact darkness from the four painted tiles.

    The 64 px of wrapped border around every cell keep bilinear/mipmap
    filtering inside the selected material.
    """
    size = 384
    border = 64
    cell = size + 2 * border
    atlas = np.zeros((cell * 2, cell * 2, 3), dtype=np.uint8)
    for i, material in enumerate(("grass", "trail", "sand", "gravel")):
        source = Image.open(ROOT / f"terrain_{material}.webp").convert("RGB")
        color = np.asarray(source.resize((size, size), Image.Resampling.LANCZOS), dtype=np.float32) / 255
        luma = color @ np.array([.268, .658, .074], dtype=np.float32)
        # Keep a stable paper-like sublayer, soft mounds, and fine tips.
        # Sand has gentler wavelets; trail and gravel retain larger pits.
        grain = gaussian_filter(luma, .70, mode="wrap")
        shape = gaussian_filter(luma, (2.2, 2.9, 1.7, 2.6)[i], mode="wrap")
        broad = gaussian_filter(luma, (6.0, 7.0, 4.2, 8.3)[i], mode="wrap")
        cavity = shape - broad
        relief = (.61 * (grain - shape) + .50 * cavity + .16 * (luma - grain))
        gain = (1.68, 2.14, 1.52, 2.02)[i]
        gradient_x = (np.roll(relief, 1, axis=1) - np.roll(relief, -1, axis=1)) * gain
        gradient_z = (np.roll(relief, 1, axis=0) - np.roll(relief, -1, axis=0)) * gain
        # Concavities sit cooler beneath the mounds; crests are less sharp.
        contact = np.clip(.50 + relief * 3.0 + cavity * 2.6, .12, .88)
        field = np.stack((gradient_x + .5, gradient_z + .5, contact), axis=-1)
        data = np.rint(np.clip(field, 0, 1) * 255).astype(np.uint8)
        y, x = (i // 2) * cell, (i % 2) * cell
        atlas[y:y+cell, x:x+cell] = np.pad(data, ((border, border), (border, border), (0, 0)), mode="wrap")
    Image.fromarray(atlas).save(ROOT / "atlas_surface_relief.png", optimize=True)


def geology():
    """Paint strata rhythm, broken seams and granular scree in a periodic field."""
    rng = np.random.default_rng(412045)
    size = 512
    y, x = np.indices((size, size), dtype=np.float32) / size

    def noise(width, height):
        grid = rng.uniform(0, 1, (height, width)).astype(np.float32)
        return np.clip(map_coordinates(grid, [y * height, x * width], order=3, mode="grid-wrap"), 0, 1)

    region = noise(7, 5)
    warp = noise(17, 11)
    small = noise(62, 43)
    fragmented = noise(19, 33) * .65 + noise(41, 65) * .35
    fault = .122 * (region - .5) + .037 * (warp - .5)
    direction = y * 5 + x * 2 + fault * 4.3
    phase = direction + .13 * np.sin(2 * np.pi * (x * 3 - y + noise(9, 7) * .41))
    lamina = .5 + .5 * np.cos(2 * np.pi * phase)
    scallop = .5 + .5 * np.cos(2 * np.pi * (phase * 2.0 + warp * .65 + .12))
    pigment = region * .37 + warp * .15 + lamina * .21 + small * .18 + scallop * .09
    seam = np.power(lamina, 8) * np.clip((fragmented - .19) * 1.55, 0, 1)
    cleft = noise(31, 8) * .67 + fragmented * .33
    scree = np.clip((cleft - .31) * 1.8, 0, 1) * (.55 + small * .45)
    channels = np.stack((pigment, seam, scree), axis=-1)
    Image.fromarray(np.rint(channels * 255).astype(np.uint8)).save(ROOT / "atlas_geology.png", optimize=True)


if __name__ == "__main__":
    brush_noise()
    normal_field()
    surface_relief()
    geology()
