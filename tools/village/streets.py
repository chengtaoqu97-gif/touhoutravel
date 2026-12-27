"""Build local street furniture, willow cards and canal reflection probes in village metres."""

import struct

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

TAU = 2 * np.pi


def decorate(put, box, houses):
    rng = np.random.default_rng(2409)

    def panel(points, k, color=None, lod=2):
        put(np.array(points), np.array([[0, 1, 2], [0, 2, 3]]), k, lod, 1, color)

    def strip(x, y, z, w, h, d, k=1, color=None, lod=2):
        """An exposed front face, e.g. the ribs of closed shutters."""
        panel(
            [
                (x - w / 2, y - h / 2, z),
                (x + w / 2, y - h / 2, z),
                (x + w / 2, y + h / 2, z + d),
                (x - w / 2, y + h / 2, z + d),
            ],
            k,
            color,
            lod,
        )

    def turn(x, y, z, profile, k, color=None, n=10, lod=2):
        # Revolve a profile with shared rings. Duplicate edges at sharp changes of finish.
        pts = []
        indices = []
        for j, (r, h) in enumerate(profile):
            for i in range(n):
                a = i * TAU / n
                pts.append([x + np.cos(a) * r, y + h, z + np.sin(a) * r])
                if j:
                    l = (j - 1) * n + i
                    h0 = (j - 1) * n + (i + 1) % n
                    indices.extend([[l, l + n, h0], [h0, l + n, h0 + n]])
        put(np.array(pts), np.array(indices), k, lod, 1, color)

    def chochin(x, y, z, red=False):
        # Ribbed paper body, iron cap, silk cord and tassel.
        turn(
            x,
            y,
            z,
            [(0.09, -0.27), (0.196, -0.17), (0.219, 0.0), (0.196, 0.17), (0.09, 0.27)],
            7,
            "e85c31" if red else "ffce83",
            10,
            1,
        )
        for sign in (-1, 1):
            turn(x, y + 0.257 * sign, z, [(0.12, -0.03), (0.12, 0.03), (0.0, 0.03)], 1, "412b29", 10)
        box(x, y + 0.41, z, 0.018, 0.26, 0.018, 1, 2)
        turn(x, y - 0.28, z, [(0.041, -0.147), (0.019, -0.027), (0.044, 0)], 11, "af3326", 6)

    def planter(x, z, wide=False):
        # Ceramic jardiniere with a flared, glazed lip and three sprays of flowers.
        hue = rng.choice(["376361", "876146", "7e4531", "535767"])
        r = 0.34 if wide else 0.23
        turn(x, 0, z, [(r * 0.61, 0), (r, 0.32), (r, 0.37), (r * 0.85, 0.4), (0.01, 0.38)], 12, hue, 10, 1)
        turn(x, 0, z, [(r, 0.31), (r * 1.06, 0.33), (r * 1.06, 0.36), (r, 0.37)], 5, "b1925e", 10)
        for i in range(20 if wide else 13):
            a = TAU * i * 0.618
            d = rng.uniform(0.16, r * 1.78)
            tip = np.array([np.cos(a) * d, rng.uniform(0.57, 0.99) - d * 0.54, np.sin(a) * d])
            base = np.array([x, 0.34, z])
            side = np.array([-np.sin(a), 0, np.cos(a)]) * rng.uniform(0.04, 0.082)
            mid = base + tip * [0.49, 0.35, 0.49]
            end = base + tip - [0, 0.34, 0]
            panel(
                [base, mid + side, end, mid - side], 9, rng.choice(["56855a", "829745", "94a65c", "3b7057"])
            )
            if i % 3 == 1:
                col = rng.choice(["e59595", "e7b94f", "f9e7cd", "baa5e2"])
                for j in range(5):
                    a = j * TAU / 5
                    ray = np.array([np.cos(a), 0.31, np.sin(a)])
                    rib = np.array([-np.sin(a), 0, np.cos(a)]) * 0.029
                    panel([end, end + ray * 0.048 + rib, end + ray * 0.08, end + ray * 0.048 - rib], 12, col)

    for i, (x, z, w, d, h, r) in enumerate(houses):
        # All rows receive granite footings, beams, rain sills, a separate
        # lintel and finials. Avoid covering historic signage at the two shops.
        canal = -12 < z < 0 or 31 < z < 39
        side = 1 if z < 0 else -1
        for s in (1, -1):
            f = z + s * d * 0.5
            for high in [0.89, 2.48, h - 0.08]:
                box(x, high, f + 0.058 * s, w + 0.15, 0.114, 0.14, 1, 1, 0.83)
            for offset in (-0.458, -0.26, 0.26, 0.458):
                box(x + w * offset, 0.29, f + 0.037 * s, 0.237, 0.42, 0.204, 3, 2, 0.89)
            # Shutter tracks and inset sliding doors behind the shop curtains.
            for off in (-0.68, 0, 0.68):
                box(x + off, 1.17, f + 0.12 * s, 0.053, 2.16, 0.066, 1, 2, 0.64)
            for off in (-0.33, 0.33):
                strip(x + off, 1.52, f + 0.153 * s, 0.57, 1.21, 0, 6, "d4ad78")
            for j in range(-5, 6):
                strip(x + j * 0.112, 1.52, f + 0.158 * s, 0.019, 1.24, 0, 1, "573529")
            if h > 4.75:
                box(x, h - 1.63, f + 0.135 * s, w * 0.79, 0.105, 0.36, 1, 1, 0.72)
                for off in np.linspace(-0.37, 0.37, 9):
                    box(x + w * off, h - 0.97, f + 0.046 * s, 0.055, 1.25, 0.055, 1, 2, 0.65)
            if (s == side and canal) or (i < 15 and s != side):
                continue
            # Deep hoods with a contrasting timber fascia, brackets and raised tile courses.
            canopy_y = 2.78 if h < 4.8 else 2.96
            panel(
                [
                    (x - w * 0.49, canopy_y, f + 0.87 * s),
                    (x + w * 0.49, canopy_y, f + 0.87 * s),
                    (x + w * 0.49, canopy_y + 0.44, f),
                    (x - w * 0.49, canopy_y + 0.44, f),
                ],
                0,
                "51616b",
                1,
            )
            box(x, canopy_y - 0.063, f + 0.84 * s, w * 0.991, 0.12, 0.116, 1, 1, 0.79)
            for off in (-0.42, -0.26, 0.26, 0.42):
                box(x + w * off, canopy_y - 0.14, f + 0.36 * s, 0.103, 0.14, 0.82, 1, 2, 0.78)
            # Slotted shop curtains: brocade edges and a small white diamond crest.
            if s == side:
                dye = ["374965", "9b3938", "546756", "996340", "705174"][i % 5]
                box(x, 2.39, f + 0.37 * s, 2.56, 0.05, 0.05, 1, 2)
                for u in (-0.86, -0.287, 0.287, 0.86):
                    q = x + u
                    zz = f + 0.411 * s
                    strip(q, 2.06, zz, 0.55, 0.63, 0, 11, dye, 1)
                    strip(q, 1.807, zz + 0.008 * s, 0.55, 0.021, 0, 10)
                    mark = zz + 0.013 * s
                    panel(
                        [
                            (q - 0.111, 2.07, mark),
                            (q, 2.207, mark),
                            (q + 0.111, 2.07, mark),
                            (q, 1.933, mark),
                        ],
                        10,
                    )
                chochin(x - w * 0.28, canopy_y - 0.57, f + 0.67 * s, i % 2 == 0)
                if i % 2 == 0:
                    planter(x + w * 0.34, f + 0.445 * s)
        if i >= 51:
            # Stacked verge tiles, ridge ends and visible purlins on outlying houses.
            for sx in (-1, 1):
                q = x + sx * (w * 0.5 + 0.13)
                box(q, h * 0.5, z, 0.115, h, 0.2, 1, 1, 0.76)
                box(q, h, z, 0.28, 0.17, d + 1.32, 1, 1, 0.85)
                box(q, (h + r) * 0.5, z, 0.145, r - h, 0.18, 1, 1, 0.85)
                for s in (-1, 1):
                    a1 = z + (d * 0.5 + 0.75) * s
                    panel(
                        [(q, h - 0.12, a1), (q, h + 0.07, a1), (q, r + 0.092, z), (q, r - 0.13, z)],
                        1,
                        "6b493b",
                        1,
                    )
                    for u in np.arange(0.25, d * 0.5 + 0.75, 0.41):
                        box(q, h - 0.184, z + s * u, 0.32, 0.12, 0.134, 1, 2, 0.76)
                box(q, r + 0.105, z, 0.39, 0.22, 0.374, 0, 1, 0.91)
    # Bronze-framed panels on the north bank and a hanging iron lantern grille.
    for x in [-1.13, 0.013, 1.157]:
        for s in (-1, 1):
            box(x, 0.495 * s + 3.7, 1.61, 1.06, 0.029, 0.042, 5, 2)
            box(x + 0.516 * s, 3.7, 1.61, 0.026, 0.99, 0.042, 5, 2)
    for x in [1.086, 6.594]:
        for z in [7.47, 20.69]:
            for s in (-1, 1):
                for h in [2.0, 2.403]:
                    box(x, h, z + 0.319 * s, 0.652, 0.024, 0.032, 1, 2, 0.63)
                    box(x + 0.319 * s, h, z, 0.032, 0.024, 0.652, 1, 2, 0.63)
                box(x, 2.2, z + 0.321 * s, 0.023, 0.65, 0.032, 1, 2, 0.63)
                box(x + 0.321 * s, 2.2, z, 0.032, 0.65, 0.023, 1, 2, 0.63)
            for h in [1.82, 2.58]:
                box(x, h, z, 0.78, 0.034, 0.78, 5, 2, 0.92)
            for h in [0.36, 1.61]:
                box(x, h, z, 0.306, 0.09, 0.306, 5, 2, 0.78)
    # Square balusters, studded brass plates and contrasting trim on the three bridges.
    for x in [-28.16, 3.84, 40.96]:
        big = x == 3.84
        for s in [-1, 1]:
            for z in np.linspace(8.16, 20.0, 23):
                y = (0.56 if big else 0.30) * (1.0 - ((z - 14.08) / 6.55) ** 2)
                q = x + s * (2.07 if big else 1.55)
                box(q, y + 0.485, z, 0.054, 0.58, 0.056, 4, 2, 0.74)
                box(q, y + 0.68, z, 0.077, 0.055, 0.074, 5, 2)
    # Carved basins and arrangements are outside the clear pedestrian strips.
    for x, z in [
        (-4.18, 1.27),
        (4.65, 1.16),
        (-7.5, 1.14),
        (-15.0, 1.06),
        (-23.5, 1.18),
        (-27.8, 1.5),
        (8.3, 28.2),
        (16.8, 28.18),
        (19.0, 28.37),
        (35.0, 28.4),
        (24.9, 2.0),
        (52.0, 1.6),
    ]:
        planter(x, z, True)
    for x, z in [
        (-40.4, 7.61),
        (-19.73, 7.6),
        (-6.1, 7.64),
        (10.7, 7.63),
        (26.3, 7.63),
        (52.0, 7.6),
        (-49.0, 20.55),
        (-34.0, 20.55),
        (-13.0, 20.55),
        (10.2, 20.55),
        (21.6, 20.55),
        (36.0, 20.55),
        (56.6, 20.55),
    ]:
        for s in (-1, 1):
            box(x + 1.28 * s, 0.085, z, 0.155, 0.18, 1.02, 3, 1, 0.83)
            box(x, 0.085, z + 0.48 * s, 2.67, 0.18, 0.114, 3, 1, 0.83)
        box(x, 0.064, z, 2.46, 0.13, 0.9, 9, 1, 0.66)
        for i in range(50):
            a = rng.random() * TAU
            q = x + rng.uniform(-1.16, 1.16)
            r = z + rng.uniform(-0.45, 0.45)
            h = rng.uniform(0.23, 0.63)
            panel(
                [
                    (q - 0.04, 0.113, r),
                    (q + 0.04, 0.113, r),
                    (q + 0.11 * np.cos(a), h, r + 0.12 * np.sin(a)),
                    (q - 0.05, h * 0.72, r),
                ],
                9,
                rng.choice(["4f7451", "acb863", "738835"]),
            )
    # Recessed masonry edges and wooden fenders at the landing.
    for z in (8.35, 19.81):
        for x in np.arange(-68.4, 69, 1.2):
            box(x, 0.103, z, 1.176, 0.16, 0.56, 3, 1, rng.uniform(0.77, 1.05))
    for x, z in [(-14.5, 9.0), (-5.6, 9.0), (17.85, 19.2), (26.91, 19.2)]:
        turn(x, 0, z, [(0.13, -0.07), (0.105, 0.77), (0.001, 0.79)], 1, "654938", 10, 1)
        for h in [0.39, 0.45, 0.51]:
            turn(x, h, z, [(0.12, 0.0), (0.136, 0.02), (0.122, 0.054)], 13, "ccac77", 9)
    # Six stalls face the gate street. Keep their wares inside the existing footprints.
    for s in (-1, 1):
        for j, z in enumerate((62.0, 73.0, 84.0)):
            x = s * 10.96
            dye = ["b94c3e", "476873", "ad793e"][(j + int(s)) % 3]
            # Pegged uprights, slatted skirting and a two-tier shelf sit against
            # the original kiosk. All baskets are seated on the lower shelf.
            for end in (-1, 1):
                q = z + end * 1.86
                box(x, 1.22, q, 0.15, 2.55, 0.15, 1, 1)
                box(x + 0.21 * s, 2.42, q, 0.98, 0.085, 0.12, 1, 1)
                box(x, 0.18, q, 0.248, 0.36, 0.24, 3, 2)
                box(x, 2.24, q, 0.193, 0.086, 0.174, 5, 2)
            box(x, 0.45, z, 0.139, 0.86, 3.61, 16, 1)
            for q in np.linspace(z - 1.74, z + 1.74, 15):
                box(x - 0.083 * s, 0.47, q, 0.054, 0.71, 0.067, 1, 2, 0.73)
            box(x, 0.158, z, 0.252, 0.125, 3.72, 1, 2)
            box(x, 2.32, z, 0.074, 0.08, 3.92, 1, 1)
            box(x + 0.54 * s, 1.17, z, 0.441, 0.09, 3.45, 1, 1)
            for q in np.linspace(z - 1.435, z + 1.435, 6):
                turn(
                    x + 0.51 * s,
                    1.21,
                    q,
                    [(0.124, 0), (0.17, 0.23), (0.084, 0.33), (0.095, 0.4), (0.0, 0.405)],
                    12,
                    rng.choice(["3e656b", "5a4230", "bd7645", "cec294"]),
                    9,
                )
            planter(x + 0.11 * s, z + 2.162, True)
            for n in range(7):
                q = z + (n - 3) * 0.531
                panel(
                    [
                        (x, 2.34, q - 0.26),
                        (x, 2.34, q + 0.26),
                        (x - s * 0.33, 1.85, q + 0.26),
                        (x - s * 0.33, 1.85, q - 0.26),
                    ],
                    11,
                    dye,
                    1,
                )
                box(x - s * 0.335, 1.86, q, 0.023, 0.028, 0.52, 10, 2)
                # Screen-printed lozenge on each panel of the noren.
                panel(
                    [
                        (x - s * 0.176, 2.10, q - 0.113),
                        (x - s * 0.095, 2.22, q),
                        (x - s * 0.176, 2.10, q + 0.113),
                        (x - s * 0.256, 1.982, q),
                    ],
                    10,
                )
            chochin(x - 0.35 * s, 1.84, z + 1.76, True)
            box(x, 0.874, z, 0.544, 0.117, 3.57, 14, 1)
            for n in range(4):
                q = z + (n - 1.5) * 0.79
                box(x, 0.994, q, 0.52, 0.15, 0.751, 1, 1, 1.33)
                for i in range(8):
                    t = 0.086 + rng.random() * 0.014
                    turn(
                        x + (i % 2 - 0.5) * 0.194,
                        1.063,
                        q + (i // 2 - 1.5) * 0.17,
                        [(t * 0.8, 0), (t, 0.071), (t * 0.57, 0.143), (0.0, 0.15)],
                        12,
                        ["c53920", "f29a39", "93b751", "e4c07e"][(n + j) % 4],
                        6,
                    )

    # Sagging rope lights at the ends of the south market. Link the cord
    # to every lamp at a constant drop. Keep four metres clear underneath.
    for z in (58.7, 87.9):
        for x in (-8.26, 8.26):
            turn(x, 0, z, [(0.174, 0.0), (0.111, 6.32), (0.0, 6.32)], 1, "724631", 10, 1)
            turn(x, 0, z, [(0.34, 0.0), (0.34, 0.31), (0.22, 0.49), (0.17, 0.51)], 3, None, 8, 1)
            for y in (0.55, 5.95, 6.27):
                turn(x, y, z, [(0.18, -0.064), (0.191, 0.0), (0.182, 0.064)], 5, None, 8, 1)

        def height(t):
            return 4.9 + 1.17 * (t / 8.26) ** 2

        for a, b in zip(np.linspace(-8.26, 8.26, 19), np.linspace(-8.26, 8.26, 19)[1:]):
            panel(
                [(a, height(a), z), (b, height(b), z), (b, height(b) + 0.038, z), (a, height(a) + 0.038, z)],
                13,
                "704632",
                1,
            )
        for j, x in enumerate(np.linspace(-7.23, 7.23, 11)):
            chochin(x, height(x) - 0.53, z, j % 2 == 0)

    # A pair of rain barrels and lid hoops outside each end cottage.
    for i, (x, z, w, d, _, _) in enumerate(houses[51:]):
        side = 1 if z < 0 else -1
        z += side * (d * 0.5 + 0.51)
        for j in range(1 + i % 2):
            q = x - w * 0.32 + j * 0.72
            turn(q, 0, z, [(0.24, 0), (0.306, 0.33), (0.27, 0.63), (0.0, 0.63)], 16, "935e36", 12)
            for y, r in ((0.109, 0.276), (0.33, 0.314), (0.531, 0.291)):
                turn(q, y, z, [(r, -0.033), (r, 0.033)], 1, "372729", 12)


def export_willows(objects, s, h):
    """Drape the project's painted willow fronds on the original branch tips."""
    rng = np.random.default_rng(376)
    vertices = []
    indices = []
    for _, n, _, _, a, b, _ in objects:
        if not n.startswith("柳 | 細葉") or rng.random() > 0.68:
            continue
        x = (a[0] + b[0]) * s * 0.5
        z = -(a[1] + b[1]) * s * 0.5
        y = b[2] * h
        length = (b[2] - a[2]) * h + 0.52
        # Leave a walkable clearance over both pavements.
        if z < 7.15 or z > 21.2:
            length = min(length, y - 2.26)
        if length < 0.38:
            continue
        ang = rng.uniform(0, TAU)
        wide = rng.uniform(0.24, 0.43)
        r = np.array([np.cos(ang), 0, np.sin(ang)])
        bend = np.array([r[2], 0, -r[0]]) * rng.uniform(0.04, 0.28)
        shade = rng.uniform(0.72, 1.17)
        tint = (
            np.clip(np.array([0.23, 0.413, 0.251]) + np.array([0.35, 0.32, 0.037]) * (y - 1.0) / 9.0, 0, 1)
            * shade
        )
        base = len(vertices)
        for j, t in enumerate([0, 0.48, 1.0]):
            p = np.array([x, y + 0.12 - length * t, z]) + bend * np.sin(t * 2.2)
            for u in (0, 1):
                v = p + r * (u - 0.5) * wide * (1.64 - 0.27 * t)
                vertices.append([*v, u, t, *tint])
            if j:
                i = base + (j - 1) * 2
                indices.extend([i, i + 2, i + 1, i + 1, i + 2, i + 3])
    with open("willows.bin", "wb") as f:
        f.write(struct.pack("<I", len(vertices)))
        pts = np.array(vertices, "f")
        pts[:, :3].tofile(f)
        pts[:, 3:5].tofile(f)
        np.column_stack((pts[:, 5:8], np.ones(len(pts), "f"))).tofile(f)
        np.array(indices, "i").tofile(f)
    return pts[::2]


def bake_bank(batches, fronds):
    """Project the actual two shore elevations to a reflection lookup, not a second camera."""
    w, h = 2048, 256
    image = Image.new("RGB", (w, h * 2), (46, 67, 79))
    draw = ImageDraw.Draw(image)
    p = np.concatenate([v for batch in batches for v, _ in batch])
    c = np.repeat(
        [col for batch in batches for _, col in batch],
        [len(v) for batch in batches for v, _ in batch],
        axis=0,
    )
    center = p.mean(1)
    for side in range(2):
        depth = (center[:, 2] - 14.08) * (2 * side - 1)
        keep = (depth > 5.46) & (depth < 36.0) & (abs(center[:, 0]) < 77.0) & (center[:, 1] > 0)
        ids = np.flatnonzero(keep)
        xy = p[ids, :, :2] * [w / 154.0, -h / 13] + [w / 2, h * (side + 1) - 0.5]
        xy[:, :, 1] = xy[:, :, 1].clip(side * h, (side + 1) * h - 1)
        xy = xy.astype("i")
        # Store lit paper as a bright warm key for the night reflection.
        for j in np.argsort(-depth[ids]):
            poly = xy[j]
            if np.ptp(poly[:, 1]) == 0 or np.ptp(poly[:, 0]) == 0:
                continue
            col = c[ids[j]]
            rgb = col[:3] * 0.71
            if round(col[3]) in (6, 7):
                rgb = np.array([1.0, 0.69, 0.32])
            draw.polygon(poly.reshape(-1).tolist(), tuple((rgb.clip(0, 1) * 255).astype(int)))
        # A willow spray masks shop light only on the bank it grows from.
        for a, b, d in fronds.reshape(-1, 3, 8):
            if (a[2] < 14.08) != (side == 0):
                continue
            points = [(v[0] * w / 154.0 + w / 2, h * (side + 1) - v[1] * h / 13.0) for v in (a, b, d)]
            draw.line(points, tuple((a[5:8] * 143).astype(int)), width=3)
    image.filter(ImageFilter.GaussianBlur(1.6)).save("banks.png")

    # Pack near-ground occlusion, paper lantern pools and the broad shadow of
    # roofs into one linear lookup. Nothing in this texture affects physics.
    dim = 1024
    occ = Image.new("L", (dim, dim))
    canopy = occ.copy()
    lamps = occ.copy()
    uv = (p[:, :, [0, 2]] * 4 + dim / 2).astype("i")

    def stamp(tex, mask):
        draw = ImageDraw.Draw(tex)
        for poly in uv[mask]:
            draw.polygon(poly.reshape(-1).tolist(), 255)

    stamp(occ, (center[:, 1] < 0.51) & (center[:, 1] > 0.10) & (c[:, 3] != 15) & (c[:, 3] != 9) & (c[:, 3] != 21))
    stamp(canopy, (center[:, 1] > 2.75) & ((c[:, 3] == 0) | (c[:, 3] == 20)))
    stamp(lamps, (c[:, 3] == 7) | (c[:, 3] == 23))

    def blur(tex, r):
        return np.float32(tex.filter(ImageFilter.GaussianBlur(r)))

    red = blur(occ, 1.45) * 0.59 + blur(occ, 5.4) * 0.41
    green = blur(lamps.filter(ImageFilter.MaxFilter(11)), 7.0) * 1.8
    blue = blur(canopy, 7.5)
    Image.fromarray(np.stack([red, green, blue], axis=2).clip(0, 255).astype("uint8")).save(
        "street_light.png"
    )
