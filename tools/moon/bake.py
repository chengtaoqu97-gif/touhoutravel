"""Reduce the released Blender surfaces in metres, splitting near trim from distant silhouettes."""

import json
import re
import sys
from pathlib import Path
from collections import defaultdict
import numpy as np
import meshoptimizer as mo
from scipy.interpolate import RegularGridInterpolator

code = sys.argv[1]
temple = code == "08"
out = Path(code)
out.mkdir(exist_ok=True)
rng = np.random.default_rng(int(code))
# The final byte is a shader finish. Timber and stone use the game's own tileable textures.
palette = [
    ("瓦|roof", 0, "526177"),
    ("朱|唐紅|丹 |辰砂|緋|red|wine|seal|lac", 4, "ae3727"),
    ("障子|lamp|昼の火袋", 6, "f3dbb1"),
    ("灯紙|灯明|炎 |ember|青磁の火|燐光", 7, "ffcc80"),
    ("胡粉|白漆|象牙|晒麻|奉書|paper|cream|帆・乾|亜麻|vellum|linen|絹", 2, "e5d7b7"),
    ("銀|古銅|金|磨金|唐金|copper|chrys|saffron", 5, "d59a4c"),
    ("緑青|青磁|燻銅|jade|patina", 5, "527b76"),
    ("苔|青石|moss|草地", 3, "687356"),
    ("参道|石畳|砂利|grit|岩|基壇|地蔵|石積|rock", 3, "94918d"),
    ("幹|樹肌|縦溝|裸木", 1, "5d4432"),
    ("初紅葉|落葉", 9, "d74a27"),
    ("花霞|花弁|薄紅|flower", 9, "ffb6be"),
    ("若草|常磐|竹|草|稈|笹|針葉|fern|shrub|reed|葉", 9, "699345"),
    ("藍|lapis|帆・墨染|indigo|紺|桔梗|blue", 4, "353b63"),
    ("黒|呂色|深影|tar", 1, "302529"),
    ("柿|蜜色|雨痕|杉厚|teak|rope|月見", 1, "af7048"),
    ("老杉|円柱|梁柱|透漆|胡桃", 1, "703324" if not temple else "713e2c"),
    ("地表|路 |damp|dry|path", 11, "8c8553"),
]


def paint(mat):
    tag, col = next(((k, c) for pattern, k, c in palette if re.search(pattern, mat)), (1, "8c5436"))
    return [*list(np.array(list(bytes.fromhex(col))) / 255.0), tag]


def reduce(v, t, budget, sloppy=True):
    if len(t) <= budget:
        return t
    tri = np.ascontiguousarray(t.ravel(), np.uint32)
    dest = np.empty_like(tri)
    n = (mo.simplify_sloppy if sloppy else mo.simplify)(
        dest,
        tri,
        np.ascontiguousarray(v, "f"),
        target_index_count=budget * 3,
        target_error=0.13 if sloppy else 0.006,
    )
    return dest[:n].reshape(-1, 3) if n else t[:0]


def emit(target, v, t, c):
    if not len(t):
        return
    unique, t = np.unique(t.ravel(), return_inverse=True)
    target.append((v[unique], t.reshape(-1, 3), c))


def write(name, groups):
    V, T, C = [], [], []
    start = 0
    for v, t, c in groups:
        V.append(v)
        T.append(t + start)
        C.append(np.broadcast_to(c, (len(t), 4)))
        start += len(v)
    v = np.concatenate(V).astype("f")[:, [0, 2, 1]]
    v[:, 2] *= -1
    t = np.concatenate(T).astype("i")
    c = np.concatenate(C).astype("f")
    norm = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    length = np.linalg.norm(norm, axis=1)
    good = length > 1.0e-9
    t, c, norm = t[good], c[good], norm[good] / length[good, None]
    # Split hard corners for the posts and eaves. Keep leaves two-sided.
    axis = np.argmax(abs(norm), axis=1)
    region = axis * 2 + (norm[np.arange(len(t)), axis] < 0)
    region[c[:, 3] == 9] = 0
    ix, idx, inv = np.unique(
        (t.astype("int64") * 256 + (region + c[:, 3].astype(int) * 8)[:, None]).ravel(),
        return_index=True,
        return_inverse=True,
    )
    v = v[ix // 256]
    n = np.zeros_like(v)
    tt = inv.reshape(-1, 3)
    for j in range(3):
        np.add.at(n, tt[:, j], norm)
    n /= np.maximum(0.0001, np.linalg.norm(n, axis=1)[:, None])
    n[np.linalg.norm(n, axis=1) < 0.1] = (0, 1, 0)
    c = c[idx // 3]
    with open(out / (name + ".bin"), "wb") as f:
        np.array([len(v)], "i").tofile(f)
        np.round(v, 4).tofile(f)
        n.tofile(f)
        c.tofile(f)
        tt[:, ::-1].astype("i").tofile(f)
    return len(tt)


def ground(v):
    grid = v.reshape(697, 375, 3)
    u = np.linspace(-90, 90, 361)
    z = np.linspace(-124, 70, 389)
    X, Y = np.meshgrid(u, z)
    H = RegularGridInterpolator(
        (
            grid[:, 0, 1],
            grid[0, :, 0],
        ),
        grid[:, :, 2],
        bounds_error=False,
        fill_value=None,
    )((Y, X))
    d = np.minimum(90 - abs(X), 97 - abs(Y + 27))
    a = np.clip(d / 17.0, 0, 1)
    H *= a * a * (3 - 2 * a)
    H -= np.clip(1.0 - d / 2, 0, 1) * 0.35
    H[::-1].astype("f").tofile(out / "floor.f32")
    p = np.stack([X, Y, H], axis=-1).reshape(-1, 3).astype("f")
    j = np.arange(len(p)).reshape(H.shape)[:-1, :-1].ravel()
    t = np.vstack([np.stack([j, j + 1, j + 362], 1), np.stack([j, j + 362, j + 361], 1)])
    tri = reduce(p, t, 68000, False)
    write("bank", [(p, tri, [0.48, 0.51, 0.30, 11])])


def staircase(v):
    # Original treads are all horizontal groups of eight vertices.
    for i in range(0, len(v), 8):
        b = v[i : i + 8]
        l, h = b.min(0), b.max(0)
        if h[2] - l[2] < 0.3:
            stairs.append([l[0], -h[1], h[0], -l[1], h[2]])


rows, plants = json.load(open(code + ".json"))
sections = defaultdict(list)
stairs = []
sky = []
lamps = []
with open(code + ".raw", "rb") as src:
    for layer, n, nv, nt, mats, species in rows:
        v = np.fromfile(src, "f", nv * 3).reshape(-1, 3)
        t = np.fromfile(src, "i", nt * 3).reshape(-1, 3)
        mi = np.fromfile(src, "i", nt)
        cat = layer.split(" ")[0]
        if species:
            continue
        if n.startswith("迷途 | 連続地表"):
            ground(v)
            continue
        lo, hi = v.min(0), v.max(0)
        x, y, z = (lo + hi) / 2
        wide = (hi - lo).max()
        if n.startswith(("08V | 厚踏板", "08V | 栈橋板")):
            staircase(v)
        if hi[2] < (-0.13 if temple else -5) or wide < 0.032:
            continue
        if temple and n.startswith(("敷地", "庭 | 庫裏の切欠")):
            continue
        if cat == "08L" and lo[2] < -1:
            continue
        if cat == "08V" and "雲" in n:
            continue
        if cat in ("25", "55") and hi[2] < -0.17:
            continue
        if cat == "55" and n.startswith("湖石") and nt > 170 and wide < 0.25:
            continue
        if cat == "BF06" and nt > 3000:
            continue
        # Group each original material separately only when necessary.
        base = paint(mats[min(len(mats) - 1, int(np.bincount(mi).argmax()))])
        if base[-1] == 7 and 0.15 < wide < 2.2:
            lamps.append([x, z, -y])
        if n.startswith("裂葉"):
            base = [0.94, 0.21 + 0.16 * rng.random(), 0.067, 9]
            t = t.reshape(-1, 12, 3)[::8].reshape(-1, 3)
            v = v.copy()
            # Keep the fan silhouette on fewer, slightly wider leaves.
            ids = t.reshape(-1, 36)
            mid = v[ids].mean(axis=1)[:, None, :]
            v[ids] = mid + (v[ids] - mid) * 1.75
            nt = len(t)
        if "燈 | 組糸" in n or "提灯 | 線" in n:
            continue
        if cat == "25" and n.startswith(("rock", "苔衣")):
            base = [0.40, 0.45, 0.30, 3]
        if "幟" in n and ("字" in n or "筆" in n):
            base = [1.0, 0.91, 0.65, 10]
        if n.startswith(("書 |", "筆 |")):
            base[-1] = 10
        base[:3] = np.clip(np.array(base[:3]) * rng.uniform(0.93, 1.06), 0, 1)
        # Keep roof substrates continuous. For dense sets of cylindrical tiles,
        # decimate ridge ornament and let the ceramic shader recover the glaze.
        tile = any(s in n for s in ("丸瓦", "平瓦", "瓦当", "巴瓦", "軒丸", "瓦 |", "瓦 | 筋"))
        large = wide >= 1.4 and (nt < 3500 or wide > 4.0 or base[-1] in (6, 7)) and not tile
        if cat in ("08V", "08Z") and wide > 3.0:
            large = True
        if n.startswith("裂葉"):
            large = True
        if wide < 0.17 and nt > 180 and base[-1] not in (5, 7, 10):
            continue
        if wide < 0.31 and nt > 700 and cat not in ("15", "31", "16", "10", "08V", "13", "34"):
            continue
        walkable = n.startswith(
            (
                "青石 | 切敷",
                "延段 | 縁石",
                "踏石",
                "飛石",
                "縁 | 拭き板",
                "舞台 | 杉厚板",
                "08V | 厚踏板",
                "08V | 栈橋板",
                "08V | 甲板・埋木",
                "08V | 甲板・目地受",
                "踏板",
            )
        )
        if walkable:
            large = True
            if nt > 160:
                emit(sky, v, t, base)
        elif wide > 1.6 and (wide > 3.8 or nt < 180) and not tile and cat not in ("25", "55"):
            t2 = reduce(v, t, max(12, min(420, int(nt * 0.09))))
            if len(t2):
                emit(sky, v, t2, base)
        if walkable:
            budget = nt
        elif tile and nt > 3600:
            budget = int(nt * (0.12 if "丸瓦" in n else 0.09))
        elif n.startswith("裂葉"):
            budget = nt
        elif base[-1] == 10:
            budget = min(nt, 900)
        elif nt <= 96:
            budget = nt
        else:
            budget = max(20, min(int(nt * 0.60), int((wide + 0.1) * 130), int(nt * 0.20 + 80)))
            if cat in ("25", "55", "08.3", "R22", "N06") or "瓔珞" in n:
                budget = min(budget, 100)
            if nt > 4000 and wide > 2.5:
                budget = max(budget, min(3500, nt // 8))
            if n.startswith("08V | 大帆"):
                budget = 12000
        if n.startswith("踏面 | 磨耗"):
            tri = reduce(v, t, max(350, budget), False)
        elif nt > budget:
            tri = reduce(v, t, budget, not (wide > 3.0 and not tile))
            if len(tri) > budget * 2:
                tri = reduce(v, t, budget, True)
            if len(tri) < 3 and wide > 0.14:
                tri = reduce(v, t, max(18, budget), False)
        else:
            tri = t
        if not len(tri):
            continue
        cell = "beams" if large else "detail_%d_%d" % (np.floor((x + 90) / 18), np.floor((y + 130) / 18))
        if base[-1] == 9 and n.startswith("裂葉"):
            cell = "maple"
        emit(sections[cell], v, tri, base)
print("distant", write("distant", sky))
for cell, groups in sorted(sections.items()):
    print(cell, write(cell, groups))
np.array(stairs, "f").tofile(out / "steps.f32")
np.array(lamps, "f").tofile(out / "lamps.f32")
print("steps", len(stairs), "lamps", len(lamps))
