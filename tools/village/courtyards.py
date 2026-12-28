"""Street-level joinery and garden props, built in local village coordinates."""

import itertools
from math import cos, sin, tau

import numpy as np

TIMBER = "623b28"
GOLD = "ce9c51"
BASALT = "575a5a"
COPPER = "475f5b"
HEMP = "c19864"
SCARLET = "b43724"


def detail(put, box):
    rng = np.random.default_rng(52001)

    def quad(a, b, c, d, k, hue, lod=2):
        put(np.array([a, b, c, d]), np.array([[0, 1, 2], [0, 2, 3]]), k, lod, 1, hue)

    def lathe(p, profile, k, hue, n=12, lod=2, axis=(0, 1, 0), squash=1.0, angle=0.0):
        # Radius and height are specified in metres along the local axis.
        up = np.array(axis, dtype=float)
        up /= np.linalg.norm(up)
        u = np.cross(up, [0, 0, 1] if abs(up[2]) < 0.92 else [1, 0, 0])
        u /= np.linalg.norm(u)
        v = np.cross(u, up)
        a = (np.arange(n) * tau / n + angle)[:, None]
        circle = np.cos(a) * u + np.sin(a) * v * squash
        points = np.concatenate([p + circle * r + up * h for r, h in profile])
        i = np.arange(n * (len(profile) - 1))
        j = i + 1 - (i % n == n - 1) * n
        put(points, np.vstack([np.c_[i, i + n, j], np.c_[j, i + n, j + n]]), k, lod, 1, hue)

    def rod(a, b, r, k=1, hue=TIMBER, n=7, lod=2):
        d = np.subtract(b, a)
        if np.linalg.norm(d) < 1e-5:
            return
        lathe(a, [(r, 0), (r, np.linalg.norm(d))], k, hue, n, lod, d)

    def oval(p, scale, k, hue, n=9, lod=2, axis=(0, 1, 0)):
        x, h, z = scale
        lathe(
            p,
            [(x * r, y * h) for y, r in [(-1, 0), (-0.61, 0.79), (0.09, 1), (0.73, 0.684), (1, 0)]],
            k,
            hue,
            n,
            lod,
            axis,
            z / x,
        )

    def medallion(p, axis, r):
        a = np.array(axis)
        lathe(p, [(r, 0), (r, 0.018), (0.91 * r, 0.024), (0.0, 0.026)], 5, GOLD, 16, 2, a)
        lathe(p, [(r * 0.81, 0.027), (0.0, 0.028)], 1, TIMBER, 16, 2, a)
        for i in range(5):
            t = tau * i / 5
            offset = np.cross(a, [0, 1, 0]) * (sin(t) * 0.404 * r) + np.array([0, cos(t) * 0.404 * r, 0])
            lathe(p + offset, [(r * 0.26, 0.029), (r * 0.22, 0.033), (0, 0.034)], 5, GOLD, 8, 2, a)

    def lamp(x, z, s):
        # Carved stone lantern with an octagonal cap, finial and framed paper windows.
        p = (x, 0, z)

        def shape(profile, k=3, hue="8b8778", n=8):
            lathe(p, [(r * s, y * s) for r, y in profile], k, hue, n, 1, angle=tau / (2 * n))

        shape(
            [
                (0.395, 0),
                (0.395, 0.13),
                (0.283, 0.23),
                (0.228, 0.24),
                (0.142, 0.32),
                (0.116, 0.91),
                (0.18, 1.02),
                (0.32, 1.12),
                (0.32, 1.19),
                (0.0, 1.19),
            ]
        )
        shape([(0.276, 1.18), (0.276, 1.59)], 23, "ffd788", 4)
        for sx in [-1, 1]:
            for sz in [-1, 1]:
                box(
                    x + sx * s * 0.19,
                    1.39 * s,
                    z + sz * s * 0.19,
                    0.062 * s,
                    0.438 * s,
                    0.062 * s,
                    3,
                    2,
                    0.63,
                )
        shape(
            [
                (0.22, 1.577),
                (0.46, 1.62),
                (0.48, 1.69),
                (0.37, 1.72),
                (0.145, 1.865),
                (0.10, 1.93),
                (0, 1.93),
            ],
            3,
            "5a6867",
        )
        shape([(0.119, 1.88), (0.119, 1.96), (0.07, 1.974), (0.107, 2.04), (0.072, 2.114), (0, 2.20)])

    def paving(x, z, rows, cols, w, d):
        for i in range(rows):
            for j in range(cols):
                box(
                    x + (j - (cols - 1) * 0.5) * w,
                    -0.021,
                    z + i * d,
                    w - 0.021,
                    0.079 + rng.uniform(0.0, 0.014),
                    d - 0.016,
                    15,
                    1,
                    rng.uniform(0.91, 1.14),
                )

    def garden(x, z, size, flower=True):
        # A low, offset cluster of mossy rocks with folded iris leaves.
        for i in range(3):
            a = i * 2.4
            r = size * rng.uniform(0.14, 0.28)
            oval(
                (x + size * 0.23 * cos(a), r * 0.21, z + size * 0.23 * sin(a)),
                (r * 1.4, r * 0.86, r),
                3,
                rng.choice(["686d62", "63655e", "87867a"]),
                7,
            )
        for i in range(22):
            a = i * 2.4
            offset = np.array([cos(a), 0, sin(a)])
            side = np.array([-sin(a), 0, cos(a)]) * 0.049 * size
            p = np.array([x, 0.02, z]) + offset * rng.uniform(0.12, 0.39) * size
            col = rng.choice(["58763a", "7d963e", "3d624b", "829355"])
            tip = p + (offset * 0.32 + [0, rng.uniform(0.24, 0.62), 0]) * size
            mid = 0.5 * (p + tip) + [0, 0.155 * size, 0]
            quad(p, mid - side, tip, mid + side, 9, col)
            if flower and i % 5 == 0:
                rod(p, tip, 0.011, 9, "56814e", 4)
                dye = rng.choice(["e2bf9a", "ad7099", "e69899", "f6cf8d"])
                for j in range(5):
                    t = tau * j / 5
                    ray = np.array([cos(t), 0.56, sin(t)]) * size * 0.094
                    cross = np.array([-sin(t), 0, cos(t)]) * size * 0.038
                    quad(tip, tip + ray * 0.61 - cross, tip + ray, tip + ray * 0.61 + cross, 12, dye)

    # The roadside shrine faces west. Round vermilion columns sit on two-stage
    # stone shoes. The black kasagi turns upward above the supporting shimaki.
    tx, tz = 78.2, 20.8
    for sign in (-1, 1):
        z = tz + sign * 1.28
        lathe(
            (tx, 0, z),
            [(0.37, 0), (0.37, 0.19), (0.286, 0.285), (0.261, 0.33), (0.245, 0.59), (0.21, 0.66)],
            3,
            BASALT,
            12,
            1,
        )
        lathe((tx, 0, z), [(0.195, 0.64), (0.169, 3.33), (0.264, 3.42), (0.262, 3.55)], 4, SCARLET, 18, 1)
        for r, h, mat, color in [
            (0.258, 0.635, 5, COPPER),
            (0.208, 0.758, 5, GOLD),
            (0.187, 2.809, 5, "43302c"),
            (0.229, 3.359, 5, GOLD),
        ]:
            lathe(
                (tx, 0, z),
                [(r - 0.014, h - 0.053), (r, h - 0.027), (r, h + 0.021), (r - 0.014, h + 0.038)],
                mat,
                color,
                16,
            )
        box(tx, 3.024, z + sign * 0.21, 0.319, 0.096, 0.59, 1, 2, 0.73)
        lamp(tx + 1.05, tz + sign * 1.95, 0.86)
        garden(tx + 1.3, tz + sign * 2.57, 0.89)
    box(tx, 2.995, tz, 0.217, 0.174, 3.97, 4, 1)
    for radius, y, h, depth, tag, hue in [
        (2.07, 3.528, 0.168, 0.349, 4, SCARLET),
        (2.243, 3.687, 0.178, 0.499, 1, "352d2d"),
        (2.249, 3.791, 0.042, 0.521, 5, COPPER),
    ]:

        def ring(z, y=y, radius=radius, depth=depth, h=h):
            center = y + 0.26 * (z / radius) ** 4
            return np.array(
                [
                    (tx + dx * depth / 2, center + dy * h / 2, tz + z)
                    for dx, dy in [(-1, -1), (-1, 1), (1, 1), (1, -1)]
                ]
            )

        sections = [ring(z) for z in np.linspace(-radius, radius, 21)]
        for a, b in itertools.pairwise(sections):
            for i in range(4):
                quad(a[i - 1], a[i], b[i], b[i - 1], tag, hue, 1)
        for a in (sections[0], sections[-1]):
            quad(*a, 5, GOLD, 1)
    box(tx - 0.12, 3.274, tz, 0.169, 0.603, 0.44, 1, 1, 1, "392824")
    medallion((tx - 0.207, 3.263, tz), (-1, 0, 0), 0.167)

    def rope(t):
        return np.array([tx - 0.185, 2.517 + 0.348 * t * t, tz + t * 1.25])

    for t in np.linspace(-1, 1, 34, endpoint=False):
        mid = t + 1 / 34
        h = 0.039 + 0.031 * (1 - mid * mid)
        rod(rope(t), rope(t + 2 / 34), h, 13, HEMP if round((t + 1) * 17) % 2 else "d8b778")
    for t in (-0.74, -0.36, 0, 0.36, 0.74):
        p = rope(t)
        for j in range(4):
            a = p + np.array([-0.014 * j, -0.071 * j, 0.043 * (j % 2)])
            b = p + np.array([-0.014 * (j + 1), -0.071 * (j + 1), 0.043 * ((j + 1) % 2)])
            quad(a - [0, 0, 0.05], b - [0, 0, 0.05], b + [0, 0, 0.05], a + [0, 0, 0.05], 2, "f8efe0")
    paving(78.2, tz - 1.06, 3, 6, 0.77, 1.06)
    # Paired stone foxes. Muzzles, tails, bibs and ears follow the facing direction.
    for side in (-1, 1):
        x, z = 77.05, tz + side * 1.89
        hue = "99968a"
        box(x, 0.105, z, 0.93, 0.22, 0.84, 3, 1, 0.72)
        box(x, 0.36, z, 0.749, 0.366, 0.65, 3, 1, 0.83)
        box(x, 0.585, z, 0.889, 0.112, 0.771, 3, 1, 0.98)
        oval((x + 0.077, 0.96, z), (0.246, 0.35, 0.184), 3, hue, 10, 1, (-0.265, 1, 0))
        oval((x - 0.137, 1.355, z), (0.188, 0.191, 0.178), 3, hue, 12, 1)
        oval((x - 0.304, 1.31, z), (0.14, 0.082, 0.10), 3, "b9b1a1")
        oval((x - 0.430, 1.338, z), (0.036, 0.028, 0.044), 3, "423c38", 7)
        for sign in (-1, 1):
            lathe(
                (x - 0.132, 1.46, z + sign * 0.113),
                [(0.103, 0), (0.06, 0.11), (0, 0.234)],
                3,
                hue,
                7,
                1,
                (0.095, 1, 0.21 * sign),
            )
            oval((x - 0.292, 1.38, z + sign * 0.092), (0.017, 0.018, 0.027), 1, "393633", 6)
            rod((x - 0.139, 0.663, z + sign * 0.089), (x - 0.101, 1.109, z + sign * 0.086), 0.056, 3, hue)
            oval((x - 0.173, 0.701, z + sign * 0.089), (0.106, 0.053, 0.063), 3, hue, 7)
        lathe(
            (x - 0.094, 1.083, z),
            [(0.24, 0), (0.181, 0.138), (0.194, 0.166), (0.18, 0.183)],
            11,
            "bd3426",
            12,
            1,
        )
        oval((x + 0.3, 0.944, z + side * 0.121), (0.104, 0.31, 0.129), 3, hue, 9, 1, (0.16, 1, 0.1 * side))
        medallion((x - 0.377, 0.369, z), (-1, 0, 0), 0.112)
        garden(x - 0.62, z + side * 0.21, 0.92)

    # Hieda estate gate: decorated beams, metal straps, paired nail rosettes,
    # plinths, paved threshold, garden border and a winding path by the pond.
    cx = 16.55
    paving(cx, -36.9, 30, 3, 1.124, 0.767)
    for side in (-1, 1):
        x = cx + side * 2.353
        box(x, 0.185, -19.34, 0.62, 0.372, 0.63, 3, 1, 0.72)
        for y in (0.49, 2.88):
            box(x, y, -19.292, 0.506, 0.244, 0.477, 5, 2, 0.81, COPPER)
            medallion((x, y, -19.047), (0, 0, 1), 0.091)
        for j in range(3):
            box(x, 3.021 + j * 0.171, -19.065, 0.58 + j * 0.29, 0.155, 0.54 + j * 0.18, 1, 2, 0.81)
        box(cx + side * 0.949, 3.293, -18.21, 0.048, 0.69, 0.053, 5, 2)
        for j in range(6):
            box(cx + side * (2.934 + 0.529 * j), 0.254, -19.09, 0.494, 0.495, 0.186, 3, 1, 0.827)
        x = cx + side * 3.91
        lamp(x, -17.745, 0.929)
        for j in range(4):
            garden(x + side * (j - 0.52) * 1.12, -18.16, 1.0 + 0.16 * (j % 2))
    for y in [2.965, 3.628]:
        box(cx, y, -18.21, 1.925, 0.04, 0.053, 5, 2)
    for j in range(9):
        x = cx + (j - 4) * 0.831
        box(x, 3.854, -18.871, 0.143, 0.155, 1.035, 1, 2, 0.79)
        box(x, 3.862, -18.341, 0.105, 0.106, 0.039, 5, 2)
    for j in range(22):
        a = tau * j / 22
        p = np.array([23.49 + 3.99 * cos(a), 0.119, -29.23 + 4.074 * sin(a)])
        if j % 3 == 0:
            garden(p[0], p[2], rng.uniform(0.58, 1.1))
        if j % 4 == 0:
            continue
        p += np.array([-cos(a), 0, -sin(a)]) * rng.uniform(0.7, 1.77)
        r = rng.uniform(0.18, 0.365)
        lathe(p, [(r, 0), (r * 0.76, 0.012), (0, 0.0)], 9, "4b835e", 11, 2, (0.045, 1, 0.046))
        if j % 3 == 1:
            for i in range(8):
                t = tau * i / 8
                ray = np.array([cos(t), 1.0, sin(t)])
                oval(p + ray * 0.068, (0.036, 0.11, 0.046), 12, "eda7b3" if i % 2 else "fce0d3", 6, 2, ray)
    # Bamboo fence cap bindings and cedar veranda at the school.
    for x in np.linspace(-18.87, -4.29, 15):
        box(x, 0.164, -24.38, 1.03, 0.214, 1.05, 14, 1, 0.91)
        for j in (0, 1, 2):
            box(x, 0.278, -24.69 + 0.329 * j, 1.023, 0.045, 0.306, 14, 2, 0.81 + 0.073 * j)
    for side in (-1, 1):
        for j in range(5):
            x = -11.55 + side * (2.92 + 1.13 * j)
            if j in (1, 3):
                garden(x, -22.76, 1.02)
            box(x, 1.21, -24.85, 0.11, 2.359, 0.134, 1, 2, 0.78)
            for y in (0.47, 1.92):
                box(x, y, -24.83, 0.144, 0.062, 0.161, 5, 2, 0.73, COPPER)
        lamp(-11.55 + side * 2.17, -23.26, 0.61)
    paving(-11.55, -23.329, 9, 3, 0.867, 0.682)
    # Kappa storehouse: thatch cut ends, bamboo battens, timber shutters,
    # coopered casks, fish drying rack and coiled line.
    for sign in (-1, 1):
        x = -114.56 + sign * 1.804
        for y in (0.775, 1.98, 2.97):
            box(x, y, 25.797, 0.319, 0.099, 0.322, 5, 2, 0.68, COPPER)
        box(x + sign * 2.41, 3.187, 25.675, 5.09, 0.147, 0.178, 1, 1, 0.66)
        for i in range(14):
            box(x + sign * (0.22 + i * 0.335), 3.381, 25.302, 0.117, 0.143, 1.03, 1, 2, 0.72)
    for i in range(4):
        x = -114.56 + (i - 1.5) * 0.801
        box(x, 1.739, 26.235, 0.795, 2.636, 0.11, 16, 1, 0.79)
        for y in (0.642, 1.384, 2.861):
            box(x, y, 26.136, 0.806, 0.091, 0.116, 1, 2, 0.74)
        for j in range(6):
            box(x + (j - 2.5) * 0.126, 2.123, 26.169, 0.026, 1.458, 0.039, 1, 2, 0.66)
    for i in range(116):
        x = -122.14 + i * 0.132
        p = (x, rng.uniform(3.401, 3.637), 24.381)
        quad(
            p,
            (x + 0.124, p[1] + 0.073, 24.376),
            (x + 0.104, 4.027, 24.571),
            (x - 0.017, 4.026, 24.57),
            20,
            rng.choice(["b19058", "ab834d", "c49b62"]),
        )
    for i in range(4):
        x = -120.286 + i * 0.797
        z = 25.098 - 0.14 * (i % 2)
        h = 0.913 if i in (1, 3) else 0.691
        lathe((x, 0, z), [(0.267, 0.0), (0.347, h * 0.52), (0.291, h), (0, h)], 16, "9f7042", 14, 1)
        for y, r in ((0.126, 0.303), (0.48, 0.355), (0.86, 0.317)):
            lathe((x, 0, z), [(r, h * y - 0.032), (r, h * y + 0.032)], 5, COPPER, 14)
        for j in range(i % 3 + 1):
            lathe(
                (x, h, z),
                [(0.178, 0.032 * j), (0.204, 0.032 * j + 0.017), (0.179, 0.032 * j + 0.041)],
                13,
                HEMP,
                16,
            )
    for x in (-111.82, -108.89):
        rod((x, 0.01, 24.33), (x, 2.64, 24.33), 0.051)
        box(x, 0.146, 24.33, 0.262, 0.334, 0.261, 3, 2)
    for y in (0.627, 2.40):
        rod((-111.92, y, 24.33), (-108.78, y, 24.33), 0.045)
    for side in (-1, 1):
        for j in range(-6, 18):
            start = -111.76 + j * 0.164
            a, b = max(start, -111.76), min(start + 1.13, -108.971)
            if b <= a:
                continue

            def net(x, start=start, side=side):
                return (x, 1.51 + side * ((x - start) * 1.51 - 0.853), 24.314 + side * 0.004)

            rod(net(a), net(b), 0.009, 13, HEMP, 4)
    garden(-108.3, 24.53, 1.17)
    garden(-120.87, 24.88, 1.34)

    # Bronze hansho, cast ribs and a suspended wooden striker.
    p = (19.9, 11.328, 34.2)
    lathe(
        p,
        [
            (0.29, 0.063),
            (0.334, 0.0),
            (0.417, 0.008),
            (0.405, 0.076),
            (0.351, 0.145),
            (0.304, 0.61),
            (0.289, 0.705),
            (0.227, 0.757),
            (0.109, 0.788),
            (0, 0.805),
        ],
        19,
        "506963",
        24,
        1,
    )
    for r, y in ((0.402, 0.095), (0.365, 0.159), (0.32, 0.565), (0.31, 0.635)):
        lathe(p, [(r - 0.018, y - 0.023), (r, y), (r - 0.012, y + 0.019)], 5, "aa864e", 24)
    for i in range(12):
        a = tau * i / 12
        for y in (0.447, 0.511):
            oval(
                (19.9 + cos(a) * 0.326, 11.328 + y, 34.2 + sin(a) * 0.326),
                (0.033, 0.032, 0.033),
                5,
                "b1894f",
                6,
            )
    rod((19.9, 12.113, 34.2), (19.9, 12.656, 34.2), 0.069, 5, COPPER, 9, 1)
    rod((19.9, 11.531, 32.89), (19.9, 11.531, 33.723), 0.081, 14, "95592d", 11, 1)
    for z in (32.99, 33.59):
        rod((19.9, 11.514, z), (19.9, 12.538, 33.08), 0.013, 13, HEMP, 5)
    for x in [18.292, 21.508]:
        for z in (32.592, 35.808):
            lathe((x, 11.695, z), [(0.11, 0), (0.12, 0.104), (0.064, 0.171), (0, 0.241)], 5, GOLD, 10)

    # Brass interlocking surrounds on Suzunaan's three signboards.
    for x in (-1.13, 0.013, 1.157):
        for side in (-1, 1):
            for top in (-1, 1):
                box(x + 0.461 * side, 3.7 + 0.437 * top, 1.64, 0.114, 0.025, 0.019, 5, 2)
                box(x + 0.409 * side, 3.7 + 0.47 * top, 1.64, 0.023, 0.079, 0.019, 5, 2)
                oval((x + 0.472 * side, 3.7 + 0.466 * top, 1.658), (0.024, 0.024, 0.014), 5, GOLD, 6)
    # Slender timber boat thwarts and a removable sculling oar for each hull.
    for x, z, sign in [(-10.02, 10.39, 1), (22.31, 17.78, -1)]:
        a = np.array([x - 2.06, 0.59, z + sign * 0.36 - 0.14])
        b = np.array([x + 2.07, 0.555, z + sign * 0.452 + 0.133])
        rod(a, b, 0.032, 14, "804f32", 8)
        oval(a, (0.089, 0.381, 0.033), 14, "986439", 8, 2, (1, 0, 0.061))

    # Paired brass rhombi, cedar lattice and a plum blossom seal in each
    # illuminated panel of the main bridge lamps.
    for x in (1.086, 6.594):
        for z in (7.47, 20.69):
            for up in (1, -1):
                for axis in [(up, 0, 0), (0, 0, up)]:
                    outward = np.array(axis)
                    across = np.cross(outward, [0, 1, 0])
                    p = np.array([x, 2.201, z]) + outward * 0.347
                    for j in (-1, 1):
                        a = p + np.array([0, 0.182 * j, 0])
                        for k in (-1, 1):
                            rod(a, p + across * k * 0.182, 0.013, 1, "593421", 4)
                        for h in [-0.245, 0.246]:
                            a = p + across * j * 0.209 + [0, h, 0]
                            rod(a, a + across * 0.073 * j, 0.013, 5, GOLD, 5)
                            rod(a, a + [0, -h * 0.28, 0], 0.013, 5, GOLD, 5)
                    medallion(p, axis, 0.099)
            for y, r in [(1.741, 0.255), (0.267, 0.224)]:
                lathe((x, y, z), [(r, 0), (r, 0.041), (r * 0.89, 0.061)], 5, COPPER, 8, angle=tau / 16)
    for x in (-28.16, 3.84, 40.96):
        for side in (-1, 1):
            for end in (7.76, 20.4):
                px = x + side * (2.08 if x == 3.84 else 1.648)
                for j in (-1, 1):
                    medallion((px, 0.91, end + 0.127 * j), (0, 0, j), 0.092)

    # Bamboo water spout and scooped granite basin on the west side of the
    # Hieda garden. The stepping stones are flush with the walking surface.
    base = np.array([12.034, 0, -28.18])
    lathe(
        base,
        [
            (0.464, 0),
            (0.589, 0.21),
            (0.56, 0.521),
            (0.508, 0.626),
            (0.428, 0.611),
            (0.366, 0.468),
            (0.0, 0.405),
        ],
        3,
        "736e65",
        13,
        1,
    )
    lathe(base, [(0.406, 0.558), (0, 0.558)], 12, "548b81", 13)
    for dx in (0.24, 0.61):
        rod(base + [dx, 0.0, -0.483], base + [dx, 1.22, -0.483], 0.072, 13, "81946b", 9)
        for h in (0.36, 0.73, 1.132):
            rod(base + [dx, h, -0.483], base + [dx, h + 0.043, -0.483], 0.081, 13, "594d31", 9)
    rod(base + [0.41, 1.364, -0.974], base + [0.41, 0.92, -0.057], 0.084, 13, "b59452", 11)
    rod(base + [0.096, 1.12, -0.488], base + [0.733, 1.12, -0.488], 0.044)
    for i in range(19):
        a = i * 0.252 - 0.726
        x, z = 23.55 + 5.207 * cos(a), -29.351 + 5.265 * sin(a)
        lathe(
            (x, 0, z),
            [(0.539, -0.07), (0.49, 0.032), (0, 0.037)],
            3,
            rng.choice(["858576", "96927f", "817f72"]),
            8,
            1,
            squash=0.87,
            angle=a,
        )
        if i % 3 == 0:
            garden(x + 0.94 * cos(a), z + 1.05 * sin(a), 1.21)
    for i in range(13):
        garden(10.91 + sin(i) * 0.465, -22.38 - i * 1.06, 1.198, i % 3 == 0)
    # Slatted bench with red felt and a small tea service beside the pond.
    for x in (21.96, 24.18):
        for z in (-23.77, -23.126):
            box(x, 0.22, z, 0.077, 0.446, 0.078, 1, 2)
    box(23.07, 0.452, -23.45, 2.8, 0.115, 0.854, 14, 1)
    box(22.86, 0.527, -23.45, 1.734, 0.045, 0.871, 11, 2, 1, "ae3524")
    lathe((24.091, 0.511, -23.45), [(0.259, 0.0), (0.269, 0.028), (0.0, 0.03)], 1, "513025")
    for s in (-1, 1):
        lathe(
            (24.091 + s * 0.115, 0.542, -23.45),
            [(0.044, 0), (0.075, 0.113), (0.067, 0.113), (0.051, 0.071), (0.0, 0.069)],
            12,
            "a9c8be",
        )
    # Bamboo rain gutters, hanging glazed wind bells with paper slips and
    # climbers above the quieter shops, clear of the entrance and shop name.
    for x, z, sign in [
        (-12.47, 0.32, 1),
        (10.84, 0.28, 1),
        (21.63, 0.27, 1),
        (33.06, 0.28, 1),
        (-14.89, 29.49, -1),
        (27.04, 29.24, -1),
    ]:
        for side in (-1, 1):
            y = 2.69
            q = x + side * 3.207
            stem = (q, y, z)
            rod(stem, (q, y, z + sign * 1.06), 0.028, 1, TIMBER)
            stem = (q, y - 0.474, z + sign * 0.883)
            rod(stem, (q, y, stem[2]), 0.009, 1, TIMBER, 4)
            lathe(
                stem,
                [(0.126, -0.032), (0.097, 0.094), (0.031, 0.122), (0, 0.131)],
                12,
                "588480" if side == 1 else "ae5747",
            )
            rod(stem, (q, y - 0.706, stem[2]), 0.006, 13, "deb352", 4)
            box(q, y - 0.784, stem[2], 0.069, 0.213, 0.009, 11, 2, 1, "f7dfae")
        for i in range(4):
            q = x - 3.54 + 0.395 * i
            box(q, 3.97, z + 0.569 * sign, 0.339, 0.245, 0.294, 16, 2, 0.84)
            for j in range(5):
                tip = np.array(
                    [
                        q + rng.uniform(-0.17, 0.17),
                        rng.uniform(3.617, 4.277),
                        z + sign * rng.uniform(0.824, 0.94),
                    ]
                )
                anchor = np.array([q, 4.12, z + sign * 0.571])
                blade = np.array([0.073, 0.049, 0])
                quad(
                    anchor,
                    anchor * 0.4 + tip * 0.6 - blade,
                    tip,
                    anchor * 0.4 + tip * 0.6 + blade,
                    9,
                    "60864b",
                )
                if j % 2 == 0:
                    oval(tip, (0.055, 0.06, 0.049), 12, "de9fa1" if i % 2 == 0 else "ebbe62", 6)
