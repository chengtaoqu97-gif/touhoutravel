"""Bake grove cells and reusable curved culms, cedar whorls and blossom sprays."""

import json
from pathlib import Path
import math
import numpy as np
from scipy.ndimage import map_coordinates
from PIL import Image

rng = np.random.default_rng(530)
rand = rng.uniform
pi = np.pi
sin, cos = math.sin, math.cos
up = np.array([0.0, 1.0, 0.0])
target = Path("06/plants")
target.mkdir(exist_ok=True)


class Plant:
    def __init__(self):
        self.p, self.n, self.c, self.t = [], [], [], []

    def vertex(self, p, n, c, k=9):
        self.p.append(p)
        self.n.append(n)
        self.c.append([*c, k])
        return len(self.p) - 1

    def stem(self, a, b, r1, r2, c, sides, k=13):
        d = (b - a) / np.linalg.norm(b - a)
        t = np.cross(d, [0, 0, 1])
        t /= np.linalg.norm(t)
        s = np.cross(d, t)
        i = len(self.p)
        for h in range(sides):
            f = h * pi * 2 / sides
            n = t * cos(f) + s * sin(f)
            self.vertex(a + n * r1, n, c * 0.82, k)
            self.vertex(b + n * r2, n, c, k)
            j = i + h * 2
            l = i + ((h + 1) % sides) * 2
            self.t.extend([[j, j + 1, l], [l, j + 1, l + 1]])

    def blade(self, a, b, w, c, curve=0.05):
        d = b - a
        v = np.cross(up, d)
        v = v * w / max(0.0001, np.linalg.norm(v))
        n = np.cross(d, v)
        n = n / max(0.0001, np.linalg.norm(n))
        m = a + 0.46 * d + up * curve
        i = self.vertex(a, n, c * 0.76)
        self.vertex(m + v, n, c)
        self.vertex(b, n, c * 1.09)
        self.vertex(m - v, n, c * 0.94)
        self.t.extend([[i, i + 1, i + 2], [i, i + 2, i + 3]])

    def save(self, name):
        with open(target / (name + ".bin"), "wb") as f:
            np.array([len(self.p)], "i").tofile(f)
            for x in (self.p, self.n, self.c):
                np.array(x, "f").tofile(f)
            np.array(self.t, "i").tofile(f)


def dir3(a):
    return np.array([cos(a), 0, sin(a)])


for lod in range(3):
    stem = Plant()
    if lod < 2:
        a = np.zeros(3) - up * 0.36
        for i in range(4 if lod == 0 else 2):
            u = (i + 1) / (4 if lod == 0 else 2)
            b = up * (u * 15) + np.array([0.83, 0, 0.41]) * u * u
            stem.stem(
                a,
                b,
                0.108 * (1.23 - 0.89 * u),
                0.103 * (1.15 - 0.98 * u),
                np.array([0.295, 0.443, 0.288]),
                8 if lod == 0 else 4,
            )
            a = b
    for j in range([13, 8, 5][lod]):
        theta = j * 2.4
        u = 0.35 + 0.64 * j / [13, 8, 5][lod]
        if lod == 2:
            u = 0.69 + 0.29 * j / 5
        a = up * u * 15 + np.array([0.83, 0, 0.41]) * u * u
        b = a + up * rand(0.4, 1.0) + dir3(theta) * rand(1.0, 2.65) * (1.36 - 0.70 * u)
        if lod == 0:
            stem.stem(a, b, 0.027, 0.008, np.array([0.29, 0.45, 0.18]), 3)
        color = np.array([0.279, 0.496, 0.283]) * (0.66 + 0.36 * u) * rand(0.74, 1.15)
        for i in range([12, 4, 5][lod]):
            d = dir3(theta + rand(-1.8, 1.8))
            o = a + (b - a) * rand(0.2, 1.0)
            p = o + d * rand(0.32, 0.96) - up * rand(-0.23, 0.55)
            if lod == 0:
                stem.blade(o, p, rand(0.038, 0.087), color * rand(0.72, 1.12), 0.12)
            else:
                stem.blade(
                    o,
                    b + d * rand(0.7, 1.7) - up * rand(0.1, 0.95),
                    0.33 if lod == 1 else 0.79,
                    color,
                    0.13,
                )
    stem.save(["bamboo", "reed", "tuft"][lod])
# Sparse leaves and five-petalled sprays use the actual branch tip positions.
flowers = Plant()
for j in range(5):
    a = dir3(2.4 * j) * rand(0.06, 0.44) + up * rand(-0.25, 0.24)
    d = dir3(j * 2.41)
    e = np.cross(d, up) * 0.65 + up * rand(-0.82, 0.81)
    c = np.array([0.975, 0.693, 0.748]) * rand(0.82, 1.17)
    for i in range(5):
        f = i * 2 * pi / 5
        b = a + (0.078 + j * 0.011) * (d * cos(f) + e * sin(f))
        flowers.blade(a, b, 0.045, c, 0.015)
flowers.save("sakura")
leaves = Plant()
for i in range(10):
    a = dir3(i * 1.44) * rand(0.05, 0.25) + up * rand(-0.16, 0.21)
    leaves.blade(
        a,
        a + dir3(i * 2.37) * rand(0.18, 0.42) + up * rand(-0.14, 0.16),
        0.062,
        np.array([0.335, 0.509, 0.265]) * rand(0.83, 1.18),
        0.12,
    )
leaves.save("sprig")
fern = Plant()
for i in range(6):
    d = dir3(i * 2.4)
    side = np.cross(d, up)
    c = np.array([0.315, 0.512, 0.241]) * rand(0.73, 1.16)
    base = np.zeros(3)
    for j in range(1, 6):
        u = j / 5.0
        tip = d * u * rand(0.43, 0.49) + up * (0.17 * u + 0.21 * sin(pi * u))
        fern.blade(base, tip, 0.013, c, 0.008)
        for s in [-1, 1]:
            fern.blade(base, tip + side * s * 0.105 * (1.0 - 0.63 * u), 0.023, c * 1.13, 0.015)
        base = tip
fern.save("fern")
pine = Plant()
pine.stem(-up * 0.65, up * 17.5, 0.35, 0.07, np.array([0.36, 0.24, 0.15]), 7, 1)
for i in range(13):
    u = i / 13.0
    for j in range(10):
        a = up * (u * 12.0 + 6.0)
        d = dir3(i * 1.41 + j * 0.6283)
        c = np.array([0.154, 0.286, 0.245]) * rand(0.68, 1.21) * (0.86 + 0.37 * u)
        pine.blade(
            a,
            a + d * rand(2.2, 3.9) * (1.0 - 0.83 * u) - up * rand(0.84, 2.45),
            (0.94 - 0.62 * u) * rand(0.95, 1.42),
            c,
            -0.43,
        )
pine.save("cedar")

# Match MoonSites in the Godot project. Source 06 uses +Y north; local +z points out of the gate.
atlas = np.asarray(Image.open(Path(__file__).resolve().parents[2] / "godot/atlas_height.png"), dtype=float)
atlas = (atlas[:, :, 0] * 256.0 + atlas[:, :, 1]) * (2048.0 / 65535) - 64
floor = np.fromfile("06/floor.f32", "f").reshape(389, 361)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def grade(x, z):
    wx = -145.0 - 0.866025404 * x - 0.5 * z
    wz = 2386.0 + 0.5 * x - 0.866025404 * z
    terrain = map_coordinates(atlas, [(wz + 5700) * 0.2048, (wx + 8500) * 2048 / 12000], order=1)
    d = np.maximum(abs(x) - 90, abs(z - 27) - 97)
    raised = 156 + map_coordinates(floor, [(z + 70) * 2, (x + 90) * 2], order=1, mode="constant")
    return raised + smooth(12, 148, d) * (terrain - raised) - 156.0


def path(z):
    return np.where(
        z > 124,
        -14 + 42 * np.sin((z - 124) * 0.014) + 22 * np.sin((z - 124) * 0.025),
        np.interp(z, [27, 38, 51, 62, 75, 92, 110, 124], [11, 6, -4, -7, -4, 1, -9, -14]),
    )


groups = {}


def batch(name, x, y, z, scale, width, ids, span):
    rot = rand(-pi, pi, len(x))
    weights = np.broadcast_to(width, x.shape)
    keys = np.floor(x / span).astype(int) * 1000 + np.floor(z / span).astype(int)
    zeros = np.zeros_like(x)
    buf = np.stack(
        [
            np.cos(rot) * weights,
            zeros,
            np.sin(rot) * weights,
            x,
            zeros,
            scale,
            zeros,
            y,
            -np.sin(rot) * weights,
            zeros,
            np.cos(rot) * weights,
            z,
        ],
        1,
    )
    for key in np.unique(keys[ids]):
        p = buf[ids & (keys == key)]
        groups[name + "_" + str(key)] = p


def placements(k, a):
    return np.array([b[1:7] for b in a if b[0] == k]).T


for code in ("06", "08"):
    _, a = json.load(open(code + ".json"))
    groups.clear()
    if code == "06":
        x, z, _, _, _, h = placements("culm", a)
        z = -z
        # Wrapping forest reaches the southeastern basin; leave the narrow path and the approach unobstructed.
        xx = rand(-490, 560, 205000)
        zz = rand(-395, 1095, len(xx))
        r = np.hypot((xx - 35) / 525, (zz - 350) / 745)
        density = rand(0.0, 1.0, len(xx))
        cluster = (
            0.58
            + 0.22 * np.sin(0.17 * xx + 0.04 * zz)
            + 0.16 * np.cos(0.23 * zz - 0.14 * xx)
            + 0.13 * np.sin(xx * 0.054 + zz * 0.087)
        )
        keep = (
            (r < 1.0)
            & (np.maximum(abs(xx) - 90, abs(zz - 27) - 97) > 0.0)
            & (density < cluster * (1 - smooth(0.90, 1.0, r)))
        )
        xx, zz = xx[keep], zz[keep]
        x = np.r_[x, xx]
        z = np.r_[z, zz]
        h = np.r_[h, rand(9, 19, len(xx)) + np.cos(xx * 0.12) * 1.6]
        y = grade(x, z)
        ok = ~((z > 25) & (np.abs(x - path(z)) < 1.55 + np.where(z > 124, 0.52, 0.05)))
        ok &= np.hypot(x - 11, z - 32) > 4.0
        ok &= np.hypot(x - path(1040), z - 1040) > 5.0
        ok &= np.hypot(x + 6, z - 66) > 4.0
        sz = np.clip(h / 15.0, 0.55, 1.48)
        radius = np.sqrt(sz) * rand(0.80, 1.26, len(x))
        batch("bamboo", x, y, z, sz, radius, ok, 36)
        batch("reed", x, y, z, sz, radius, ok & (rand(0, 1, len(x)) < 0.62), 36)
        batch("tuft", x, y, z, sz * 1.03, radius * 1.78, ok & (rand(0, 1, len(x)) < 0.18), 72)
        x, z, _, w, _, _ = placements("fern", a)
        batch(
            "fern",
            x,
            grade(x, -z) - 0.028,
            -z,
            w * 0.85,
            w * 0.74,
            (w < 1.8) & (abs(x - path(-z)) > 1.05),
            24,
        )
        print("road head", path(1040), grade(np.array([path(1040)]), np.array([1040.0])))
    else:
        for k in ["cedar", "pink", "leaf", "shrub"]:
            x, z, y, w, _, h = placements(k, a)
            if k == "cedar":
                # Keep temple sight lines and the stair clear, including at the first landing.
                ok = ~((x > 12.0) & (x < 35.0) & (z < -41.0) & (z > -74.0))
                batch(k, x, np.full_like(x, -0.09), -z, h / 18.0, np.clip(w / 10, 0.54, 1.5), ok, 36)
            elif k == "shrub":
                batch("fern", x, np.full_like(x, -0.095), -z, w, w, (w < 1.7) & (abs(x) > 3.0), 32)
            else:
                batch(
                    "sakura" if k == "pink" else "sprig",
                    x,
                    y,
                    -z,
                    w * 0.89,
                    w * 0.89,
                    (h > 0) & (y > 1.88),
                    32,
                )
    # All transforms are pre-grouped by the authored cell, making LOD changes cheap at runtime.
    dest = Path(code)
    with open(dest / "groves.dat", "wb") as file:
        sizes = {}
        for name, transforms in groups.items():
            transforms.astype("f").tofile(file)
            sizes[name] = len(transforms)
    (dest / "groves.json").write_text(json.dumps(sizes))
    print(code, len(groups), sum(sizes.values()))
