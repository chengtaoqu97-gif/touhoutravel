"""Rebuild the canal exterior batches and the shared atlas / collision footprints."""

import collections
import json
import struct
from hashlib import md5
from pathlib import Path

import numpy as np
from streets import bake_bank, decorate, export_willows

O = {o[1]: o for o in json.loads(Path("fast.json").read_text(encoding="utf-8"))}
S = 1.28
H = 1.15
B = collections.defaultdict(list)
for k, n, _, f, a, b, m in O.values():
    if k.startswith(("02 ｜", "05 ", "06 ", "14b ", "15 ", "20・")) and n.startswith("袖壁"):
        B[k].append([a, b])
print(len(B))
# Each palette entry maps to a finish in canal.gdshader.
cols = [
    "586572",
    "845947",
    "e0cba5",
    "979289",
    "ae3829",
    "b89150",
    "e3bd83",
    "ffb85e",
    "407872",
    "729451",
    "f8da92",
    "b34734",
    "bc7650",
    "c6b692",
    "997556",
    "978978",
    "6d5240",
    "d7c59f",
    "9a9a88",
    "516c69",
]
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
    box(x, 0.17, z, w + 0.12, 0.37, d + 0.13, 3, 0, t * 0.87)
    for side in (1, -1):
        # Timber belt and exposed end walls, including the rows outside the original core.
        side_x = x + side * w * 0.5
        box(side_x, 1.28, z, 0.105, 2.28, d - 0.08, 16, 1, t * 0.91)
        box(side_x, h - 0.12, z, 0.24, 0.23, d + 0.26, 1, 1, t * 0.7)
        box(side_x, 2.46, z, 0.16, 0.14, d + 0.17, 1, 1, t * 0.75)
        for j in [-0.48, -0.21, 0.21, 0.48]:
            box(side_x, h * 0.51, z + d * j, 0.17, h * 0.98, 0.13, 1, 1, t * 0.9)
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
    put(v, np.array([[0, 1, 4], [2, 3, 5]]), 2, 0, t)
    put(v, np.array([[1, 2, 5], [1, 5, 4], [0, 4, 5], [0, 5, 3]]), 0, 0, t)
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
        paint = m[0] if m else ""
        tag = material(typ, paint)
        lod = 1
        color = None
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
                "熨斗瓦",
                "柳 | 古木",
                "龍身",
                "鼻隠し",
                "破風",
            )
        ) or k.startswith(("10 ", "11 ", "13 ", "12 ", "17 ")):
            lod = 0
        # Fine decoration lives in local cells, never decimate strokes or silhouette curves.
        if typ.startswith(
            (
                "桟瓦",
                "軒丸瓦",
                "鬼瓦",
                "出格子",
                "格子子",
                "鰭",
                "鼻隠し",
                "垂木",
                "腰 | 縦羽目",
                "小柱",
                "竹垣",
                "蓋",
                "桶 |",
                "箍",
                "壺",
                "丸紋",
                "梅鉢",
                "提灯 ｜",
                "染抜",
                "経の巻",
                "装飾",
                "茶碗",
                "急須",
                "青果",
                "徳利",
                "引手",
                "竹骨",
            )
        ) or k.startswith(("03b ", "03c ")):
            lod = 2
        if k.startswith("08 "):
            centers = v[t].mean(1)
            t = t[(abs(centers[:, 0]) < 68.7) & (abs(centers[:, 2] - 14.08) > 5.59)]
            tag = 15 if typ == "石畳" else 3
            # The play surface is 5 cm above the terrain, below the thresholds.
            v[:, 1] += 0.005 if tag == 15 else 0.06
            lod = 1
        elif k.startswith("12 "):
            # The source water lies 1.1m below grade. Two hulls use local plank
            # coordinates but world coordinates for all beams and cargo.
            if typ in ("側板", "舟底"):
                left = "-" in k
                yaw = 0.065 if left else np.pi + 0.065
                v[:, [0, 2]] = v[:, [0, 2]] @ np.array(
                    [[np.cos(yaw), np.sin(yaw)], [-np.sin(yaw), np.cos(yaw)]]
                )
                v += [-10.02 if left else 22.31, -1.25, 10.39 if left else 17.78]
            v[:, 1] += 1.22
            tag = 14
        elif k.startswith("09 "):
            if typ == "水面の柳葉":
                v[:, 1] = 0.041
                tag = 9
            elif typ == "舫杭":
                v[:, 1] += 0.28
                tag = 1
            else:
                continue
        elif typ == "柳 | 古木":
            tag = 16
            color = "684e40"
        elif typ.startswith("龍身"):
            tag = 19
        elif typ.startswith("龍眼"):
            tag = 10
        elif typ in ("火袋", "提灯 | 地紙"):
            tag = 7
            color = "fa9144" if "朱" in paint else "ffce8a"
        elif typ in ("火袋台", "火袋 | 桟", "提灯 | 口輪", "金輪", "箍", "常夜燈 | 柱"):
            tag = 1
            color = "4d3029" if typ not in ("箍", "金輪") else "493937"
        elif typ.startswith(("宝珠", "擬宝珠", "額縁", "沓金")):
            tag = 5
        elif typ == "燈 | 銅笠":
            tag = 19
        elif typ == "橋板":
            tag = 14
        elif typ.startswith(("瓦", "野地", "桟瓦", "軒丸", "熨斗", "鬼瓦")):
            tag = 0
        elif typ in ("鼻隠し", "破風"):
            tag = 1
        elif "欄" in typ:
            tag = 4 if k.startswith(("10 ", "11 ")) else 1
        elif typ.startswith(
            ("筆 ｜", "庵号", "染抜", "丸紋", "梅鉢", "提灯 ｜", "題簽 ｜", "題名 ｜", "短冊 | 掲示")
        ):
            tag = 10
            if typ.startswith(("提灯 ｜", "題簽 ｜", "題名 ｜", "短冊 | 掲示")):
                color = "452822"
            if typ.startswith(("染抜", "梅鉢", "丸紋")):
                v[:, 2] += 0.065 if v[:, 2].mean() < 14 else -0.066
        elif typ.startswith(("見本台", "脚", "箱 |", "桶 |", "蓋")):
            tag = 14
        elif typ.startswith(("一字額", "看板 |")):
            tag = 1
            color = "543328"
        elif typ.startswith(
            (
                "積本 | 表紙",
                "表紙",
                "積本 | 背",
                "外来本",
                "和本",
                "落款",
                "短冊",
                "題簽",
                "幟 | 染布",
                "暖簾 | 染布",
                "青果",
                "和傘 | 油紙",
                "壺",
                "茶碗",
                "急須",
                "徳利",
                "茶",
            )
        ):
            tag = 11 if "染布" in typ or "油紙" in typ else 12
            dyes = {
                "紺": "233e5c",
                "朱": "b13527",
                "茜": "a13331",
                "山吹": "e49b42",
                "緑青": "41837d",
                "藍": "345278",
                "松": "48715e",
                "奉書": "f7dfaa",
                "下草": "91ae4b",
                "白磁": "dbd8c3",
                "群青": "375083",
                "若竹": "60855b",
                "鼠": "84847d",
            }
            color = next((v for key, v in dyes.items() if key in paint), None)
            if typ.startswith(("短冊", "和本", "題簽")):
                color = "efddaf"
            if typ.startswith("落款"):
                color = "ad2924"
            if not color:
                color = ["27506d", "be4031", "846488", "477864", "b6753b"][int(abs(a[0]) * 2) % 5]
        elif paint.startswith("黒鉄"):
            color = "403532"
        elif "奉書" in paint:
            tag = 13
        if typ.startswith("小花"):
            continue
        if typ.startswith("出格子") and nt > 2500:
            continue
        if (
            typ.startswith("柳 | 古木")
            or typ == "青果"
            or (nt > 2200 and typ in ("龍身・鱗", "汀", "植込み"))
        ):
            grid = 0.135 if typ.startswith("柳") else (0.052 if typ == "青果" else 0.046)
            _, ix, inv = np.unique(
                np.rint(v / grid).astype("i"), axis=0, return_index=True, return_inverse=True
            )
            v = v[ix]
            t = inv.reshape(-1)[t]
            t = t[(t[:, 0] != t[:, 1]) & (t[:, 0] != t[:, 2]) & (t[:, 2] != t[:, 1])]
        if tag == 0 and typ.startswith(("軒丸瓦", "桟瓦")):
            color = "63707a"
        stats[lod, typ] += len(t)
        tint = 0.93 + md5(n.encode()).digest()[0] / 1650
        put(v, t, tag, lod, tint, color)
# The daylight and lantern strips share the same world-space coordinate frame as the geometry.
decorate(put, box, houses)
fronds = export_willows(O.values(), S, H)
bake_bank(batches, fronds)
put(
    np.array([[-69.0, 0.031, z] for z in (8.36, 19.8)] + [[69.0, 0.031, z] for z in (8.36, 19.8)]),
    np.array([[0, 1, 2], [2, 1, 3]]),
    8,
    0,
)
# Two banks and short canal end caps.
for z in (8.35, 19.81):
    box(0, 0.0, z, 139, 0.15, 0.51, 3)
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
    # Posted notices, ink columns, cinnabar chop and brass tack heads.
    for j in range(7):
        for row in range(4):
            box(
                x + 0.211 - 0.071 * j,
                1.698 - 0.14 * row,
                2.842,
                0.014 if j else 0.029,
                0.106 - 0.013 * ((j + row) % 3),
                0.006,
                1,
                2,
                0.47,
            )
    box(x - 0.158, 1.155, 2.843, 0.116, 0.117, 0.008, 4, 2)
    for side in (-1, 1):
        box(x + 0.275 * side, 1.78, 2.851, 0.026, 0.025, 0.019, 5, 2)
print(stats.most_common(35))
d = Path.cwd()
(d / "blocks.gd").write_text(
    "extends RefCounted\n## Canal quarter and outer rows. Local X, Z, width, depth, eaves and ridge in metres.\nconst HOUSES := [\n"
    + "".join("\t" + str(r) + ",\n" for r in houses)
    + "]\n"
)


def write_mesh(name, p, c):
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
    print(name, len(p), len(u))
    with open(name, "wb") as file:
        file.write(struct.pack("<I", len(u)))
        u[:, :3].tofile(file)
        u[:, 3:6].tofile(file)
        u[:, 6:10].tofile(file)
        idx.reshape(-1, 3)[:, ::-1].astype("i").tofile(file)


for i, batch in enumerate(batches):
    p = np.concatenate([v for v, col in batch])
    c = np.repeat(np.array([col for v, col in batch]), [len(v) for v, col in batch], axis=0)
    if i < 2:
        write_mesh(f"canal{i}.bin", p, c)
    else:
        # Split by 24m squares. Avoid replicating arrays when iterating over every block.
        cells = np.floor((p.mean(1)[:, [0, 2]] + 12) / 24).astype(int)
        ids = cells[:, 0] + 32 * cells[:, 1]
        order = ids.argsort(kind="stable")
        for j, idx in enumerate(np.split(order, np.flatnonzero(np.diff(ids[order])) + 1)):
            write_mesh(f"carving{j}.bin", p[idx], c[idx])
        Path("carvings.txt").write_text(str(j + 1))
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
