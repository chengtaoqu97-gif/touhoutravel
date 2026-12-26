"""Rebuild the canal exterior batches and the shared atlas / collision footprints."""

import collections
import json
import struct
from hashlib import md5
from pathlib import Path

import numpy as np

O = {o[1]: o for o in json.loads(Path("fast.json").read_text(encoding="utf-8"))}
S = 1.28
H = 1.15
B = collections.defaultdict(list)
for k, n, _, f, a, b, m in O.values():
    if k.startswith(("02 ｜", "05 ", "06 ", "14b ", "15 ", "20・")) and n.startswith("袖壁"):
        B[k].append([a, b])
print(len(B))
cols = ["495873", "774936", "f2e0b9", "898581", "c22c26", "deae63", "dfb575", "ff9d43", "266575", "578446"]
stats = collections.Counter()
batches = [[], [], []]


def put(v, t, kind, lod, tint=1, color=None):
    if not len(t):
        return
    rgb = np.frombuffer(bytes.fromhex(color or cols[kind]), "B") / 255.0
    batches[lod].append((v[t], np.r_[np.clip(rgb * tint, 0, 1), kind]))


corners = np.array([[x, y, z] for x in [-1, 1] for y in [-1, 1] for z in [-1, 1]])
tris = np.array(
    [
        [0, 1, 3],
        [0, 3, 2],
        [4, 6, 7],
        [4, 7, 5],
        [0, 4, 5],
        [0, 5, 1],
        [2, 3, 7],
        [2, 7, 6],
        [0, 2, 6],
        [0, 6, 4],
        [1, 5, 7],
        [1, 7, 3],
    ]
)


def box(x, y, z, w, h, d, k, level=0, tint=1, color=None):
    put(corners * [w / 2, h / 2, d / 2] + [x, y, z], tris, k, level, tint, color)


def material(n, mat):
    for kind, chars in [
        (9, "細葉 柳葉 茎"),
        (7, "地紙 火袋 灯籠 光源 燈火 発光"),
        (0, "銀瓦 野地 瓦 破風 熨斗"),
        (5, "金箔 銅 金輪 真鍮 金物"),
        (4, "欄 朱 暖簾 紙傘 和傘 染布 赤 漆塗り"),
        (6, "障子 窓 和紙 硝子"),
        (3, "石 壇 敷石 地蔵"),
        (2, "塗籠 白壁 聚楽壁 土壁 紙 胡粉 漆喰 妻壁"),
        (1, "木 梁 格子"),
    ]:
        if any(w in n + " " + mat for w in chars.split()):
            return kind
    return 1


houses = []


def addhouse(x, z, w, d, h, r, t, dir=1):
    houses.append([round(float(q), 2) for q in (x, z, w, d, h, r)])
    box(x, h / 2 - 0.04, z, w - 0.13, h + 0.03, d - 0.13, 2, 0, t)
    for side in (1, -1):
        y = z + side * (d / 2 - 0.04)
        box(x, 0.48, y, w, 0.93, 0.11, 1, 0, t)
        box(x, 1.69, y, w * 0.92, 1.49, 0.055, 6, 0, t)
        if h > 4.75:
            box(x, h - 1.0, y, w * 0.74, 1.12, 0.05, 6, 0, t * 0.83)
        for j in np.linspace(-0.48, 0.48, 6):
            box(x + w * j, h * 0.5, y, w * 0.014, h, 0.15, 1, 1, t * 0.74)
        box(x, 1.31, y + side * 0.05, 1.35, 2.58, 0.11, 1, 1, 0.83)
        box(x, 2.4, y + side * 0.14, 1.8, 0.48, 0.05, 4, 1, t, "244568" if t < 1.0 else "b0352a")
        for i in [-0.5, 0, 0.5]:
            box(x + i, 2.4, y + side * 0.17, 0.11, 0.2, 0.03, 2, 1)


def simple(x, z, w, d, h, r, t):
    addhouse(x, z, w, d, h, r, t)
    base = corners[[0, 1, 5, 4]] * [w / 2 + 0.5, 0, d / 2 + 0.75] + [x, h, z]
    v = np.vstack([base, [x - w * 0.5, r, z], [x + w * 0.5, r, z]])
    put(v, np.array([[0, 1, 4], [2, 3, 5], [1, 2, 5], [1, 5, 4], [0, 4, 5], [0, 5, 3]]), 0, 0, t)
    box(x, r, z, w + 0.3, 0.22, 0.28, 0)


for i, (k, b) in enumerate(sorted(B.items())):
    lo = np.min(np.array(b)[:, 0], 0)
    hi = np.max(np.array(b)[:, 1], 0)
    x, y = (lo[:2] + hi[:2]) * 0.5
    w, d = hi[:2] - lo[:2]
    if min(w, d) < 2:
        print("small", k)
        continue
    top = max(o[5][2] for o in O.values() if o[0] == k)
    addhouse(x * S, -y * S, w * S, d * S, hi[2] * H, top * H, 0.85 + 0.05 * (i % 6))
# Rows facing north and the southern market, outside the canal quarter.
for s in (-1, 1):
    for i in range(6):
        x = s * (13 + i * 12.8)
        for z in [-92, 90]:
            if z > 0 and i == 0:
                continue
            h = 4.1 + ((i * 3 + int(s) + z) % 7) * 0.35
            simple(x, z, 10 + i % 2, 9 + i % 3, h, h + 2.75, 0.82 + i * 0.05)
    for i in range(3):
        simple(s * (10 + i * 13), -71, 11, 10, 4.8, 7.6, 0.88 + i * 0.11)
    for z in [-73, -55, 49, 68]:
        if s > 0 and z == -55:
            continue
        simple(s * 94, z, 10, 10, 4.8, 7.4, 1.05)
# Spatially cluster distant ornament vertices; retain original eaves, bridges and signs.
with open("vraw", "rb") as fh:
    for n, nv, nt in json.loads(Path("vraw.json").read_text(encoding="utf-8")):
        k, _, _, f, a, b, m = O[n]
        v = np.fromfile(fh, "f", nv * 3).reshape(nv, 3)[:, [0, 2, 1]] * [S, H, -S]
        t = np.fromfile(fh, "i", nt * 3).reshape(nt, 3)
        typ = n.split(".")[0]
        if k.startswith("08 "):
            t = t[np.abs(v[t][:, :, 0]).max(axis=1) < 69.0]
            v[:, 1] += 0.033
        tag = material(typ, m[0] if m else "")
        lod = 1
        if typ.startswith(
            (
                "野地",
                "塗籠",
                "妻壁",
                "袖壁",
                "胴差",
                "土塀",
                "束",
                "控塀",
                "庇桁",
                "通し柱",
                "柱",
                "火袋",
                "提灯 | 地紙",
            )
        ) or k.startswith(("10 ", "11 ", "13 ", "17 ")):
            lod = 0
        if typ.startswith(
            (
                "鼻隠し",
                "破風",
                "石畳",
                "提灯 | 口輪",
                "急須",
                "汀",
                "植込み",
                "蓋",
                "垂木",
                "箍",
                "経の巻",
                "鎖",
                "桶 | 杉",
                "窓内縁",
                "格子子",
                "鰭",
                "丸紋",
                "梅鉢",
                "腰 | 縦羽目",
            )
        ):
            continue
        if typ.startswith("出格子") and (abs(a[1]) > 32 or abs(a[0]) > 35):
            continue
        if (
            k.startswith(("03", "06 ", "18 ", "28 "))
            and nt > 180
            and typ.startswith(("徳", "棚", "茶", "酒", "布", "器", "折", "箱", "水", "樽", "皿", "卓", "持"))
        ):
            continue
        color = None
        if typ.startswith("柳 | 細葉"):
            continue
        if typ in ["擬宝珠", "龍身・鱗", "高欄 | 小束"]:
            lod = 1
        if k.startswith(("10 ", "11 ")) and "欄" in n:
            tag = 4
        if "染布" in typ:
            color = ["234471", "ae3627", "825679", "4d736f"][int(abs(a[0]) * 0.25) % 4]
        if typ == "柳 | 古木":
            lod = 0
        if typ.startswith("石畳"):
            lod = 1
        if (
            (nt > 160 or typ in ["擬宝珠", "提灯 | 地紙", "幟 | 染布", "暖簾 | 染布"])
            and tag != 0
            and "石畳" not in typ
        ):
            grid = (
                0.19
                if typ == "柳 | 古木"
                else 0.10
                if tag == 7 or typ in ["龍身・鱗", "擬宝珠", "幟 | 染布", "暖簾 | 染布"]
                else (0.065 if nt > 1000 else 0.028)
            )
            _, ix, inv = np.unique(
                np.rint(v / grid).astype("i"), axis=0, return_index=True, return_inverse=True
            )
            v = v[ix]
            t = inv.reshape(-1)[t]
            t = t[(t[:, 0] != t[:, 1]) & (t[:, 0] != t[:, 2]) & (t[:, 2] != t[:, 1])]
        if nt > 620 and typ.startswith("出格子"):
            continue
        stats[lod, typ] += len(t)
        put(v, t, tag, lod, 0.85 + md5(n.encode()).digest()[0] / 850, color)
# Bundle the source drooping boughs into wind-tapered leaf sprays.
rng = np.random.default_rng(172)
for k, n, m, f, a, b, mat in O.values():
    if not n.startswith("柳 | 細葉") or rng.random() > 0.60:
        continue
    a = np.array(a)
    b = np.array(b)
    c = (a + b) * 0.5
    p = np.array([c[0] * S, b[2] * H, -c[1] * S])
    ang = rng.random() * 6.28
    r = np.array([np.cos(ang), 0, np.sin(ang)])
    mid = p + [0, -0.52 * (b[2] - a[2]) - 0.2, 0] + np.roll(r, 2) * 0.18
    end = mid + [0, -0.78 * (b[2] - a[2]) - 0.34, 0] + r * 0.16
    # Slender drooping shoots, with shorter outlying tips.
    t = rng.random()
    vs = [
        p,
        mid + r * 0.109,
        end,
        mid - r * 0.109,
        mid + r * 0.27 + [0, -0.55, 0],
        mid - r * 0.24 + [0, -0.62, 0],
        p + r * 0.22 + [0, -0.61, 0],
    ]
    put(
        np.array(vs),
        np.array([[0, 1, 2], [0, 2, 3], [0, 1, 4], [0, 3, 5], [0, 1, 6]]),
        9,
        0,
        0.48 + b[2] * 0.059 + t * 0.34,
        "718743",
    )
box(0, 0.006, 14.08, 138, 0.04, 11.3, 8)
# Two banks and short canal end caps.
for z in (8.35, 19.81):
    box(0, 0.02, z, 139, 0.22, 0.53, 3)
for x in (-69, 69):
    box(x, 0, 14.08, 0.65, 0.4, 11.48, 3)
# Historic lookout and notice stand.
for x in (18.7, 21.1):
    for z in (33, 35.4):
        box(x, 6.48, z, 0.27, 13.0, 0.27, 1)
for y in (3, 6, 9, 12.6):
    box(19.9, y, 34.2, 3.2, 0.26, 3.2, 1)
for x in (-9.75, -7.25):
    box(x, 1.1, 2.7, 0.16, 2.2, 0.15, 1)
box(-8.5, 1.43, 2.7, 2.8, 1.1, 0.2, 1)
box(-8.5, 2.15, 2.7, 3.25, 0.17, 0.8, 0)
for x in (-9.3, -8.5, -7.7):
    box(x, 1.43, 2.82, 0.64, 0.81, 0.03, 2)
print(stats.most_common(35))
d = Path.cwd()
(d / "blocks.gd").write_text(
    "extends RefCounted\n## Canal quarter and outer rows. Local X, Z, width, depth, eaves and ridge in metres.\nconst HOUSES := [\n"
    + "".join("\t" + str(r) + ",\n" for r in houses)
    + "]\n"
)
for i, batch in enumerate(batches[:2]):
    p = np.concatenate([v for v, col in batch])
    c = np.repeat(np.array([col for v, col in batch]), [len(v) for v, col in batch], axis=0)
    n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    mag = np.linalg.norm(n, axis=1)
    ok = mag > 1e-5
    p = p[ok]
    n = n[ok] / mag[ok, None]
    c = c[ok]
    data = np.column_stack((p.reshape(-1, 3), np.repeat(n, 3, 0), np.repeat(c, 3, 0))).astype("f")
    data[:, :3] = data[:, :3].round(3)
    data[:, 3:6] = data[:, 3:6].round(2)
    u, idx = np.unique(data, axis=0, return_inverse=True)
    print(i, len(p), len(u))
    with open(f"canal{i}.bin", "wb") as file:
        file.write(struct.pack("<I", len(u)))
        u[:, :3].tofile(file)
        u[:, 3:6].tofile(file)
        u[:, 6:10].tofile(file)
        idx.reshape(-1, 3)[:, ::-1].astype("i").tofile(file)
# Retain roofs, walls, bridges and large branches at flight distances.
with open("canal0.bin", "rb") as f:
    n = struct.unpack("<I", f.read(4))[0]
    v = np.fromfile(f, "f", n * 3).reshape(-1, 3)
    norm = np.fromfile(f, "f", n * 3).reshape(-1, 3)
    c = np.fromfile(f, "f", n * 4).reshape(-1, 4)
    t = np.fromfile(f, "i").reshape(-1, 3)
a, b, d = v[t].swapaxes(0, 1)
areas = np.linalg.norm(np.cross(a - b, a - d), axis=1) * 0.5
tags = c[t[:, 0], 3].astype(int)
for i in range(10):
    print(i, *[(areas[tags == i] > s).sum() for s in [0, 0.08, 0.4, 1]])
keep = (
    (areas > 0.5)
    | (tags == 0)
    | (tags == 8)
    | ((tags == 4) & (areas > 0.08))
    | ((tags == 1) & (areas > 0.18) & (a[:, 1] > 4.5))
    | ((tags == 2) & (areas > 0.15))
    | ((tags == 9) & (areas > 0.103))
)
used, new = np.unique(t[keep], return_inverse=True)
print("reduced", len(t), keep.sum())
with open("canal2.bin", "wb") as f:
    f.write(struct.pack("<I", len(used)))
    v[used].tofile(f)
    norm[used].tofile(f)
    c[used].tofile(f)
    new.astype("i").tofile(f)
