"""Rebuild the canal exterior batches and the shared atlas / collision footprints."""

import collections
import json
import os
import struct
import subprocess
from hashlib import md5
from pathlib import Path

import numpy as np
from courtyards import detail
from PIL import Image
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
    "9c865b",
    "2f6a64",
    "f4d786",
    "ffcb7a",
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
                "泉水",
                "門柱",
                "門扉",
                "冠木",
            )
        ) or k.startswith(("10 ", "11 ", "13 ", "12 ", "17 ")):
            lod = 0
        # Fine decoration lives in local cells, never decimate strokes or silhouette curves.
        if (
            typ.startswith(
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
                    "石灯籠",
                    "行灯",
                    "看板受",
                    "玄関石",
                )
            )
            or k.startswith(
                (
                    "03b ",
                    "03c ",
                    "02BF |",
                    "19 ｜",
                    "02SG |",
                    "02YS |",
                    "02AW | 08_",
                    "02AW | 09_",
                    "02AW | 10b_",
                )
            )
            or (k.startswith(("室 V", "室 K")) and typ.startswith(("筆 ｜", "看板 | 欅", "看板受", "玄関石")))
        ):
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
        elif k.startswith("22 ｜"):
            # Rotate +Z front of Inari Shrine to face -X west through the Torii, then shift +6.0m east clear of Lane 14.
            dx = v[:, 0] - 75.52
            dz = v[:, 2] - 20.80
            v[:, 0] = 81.52 - dz
            v[:, 2] = 20.80 + dx
            if typ in ("小祠", "基壇", "緋柱", "野地", "破風", "熨斗瓦"):
                lod = 1
            else:
                lod = 2
            if typ == "緋柱":
                tag = 4
            elif typ in ("基壇", "石"):
                tag = 3
            elif typ == "筆 ｜ 稲荷":
                tag = 10
                color = "f8d77a"
        elif k.startswith("19 ｜"):
            # Park the two wooden handcarts neatly along curbs clear of all villager lanes.
            if "-" in k:
                v[:, 0] += 3.4
            else:
                v[:, 2] += 3.6
            if typ in ("車輪", "輻", "轂", "軸", "轅", "荷台", "支柱", "柵") or typ.startswith("箱 |"):
                tag = 14
            elif typ == "鉄輪":
                tag = 1
                color = "3b3432"
        elif k.startswith("02SG | 南畦・02_井桁と釣瓶"):
            # Place the village well in the open stone plaza south of Hieda corridor & east of Terakoya fence (1.8, -16.8).
            v += [11.2, 0.0, -95.0]
            if typ.endswith(("濡れ縁石", "井戸・井筒")):
                tag = 3
            elif typ.endswith(("井戸端の綱", "引き縄")):
                tag = 13
                color = "b69e74"
            elif typ.endswith(("釣瓶の箍", "滑車・耳", "滑車心")):
                tag = 5
            elif typ.endswith("井の笠"):
                tag = 0
                color = "5d6870"
            else:
                tag = 14
        elif k.startswith("02YS | 10_道しるべ・四口"):
            # Relocate the four merged road signposts cleanly beside the four village gates on flat DECK.
            east_m = v[:, 0] > 100.0
            west_m = v[:, 0] < -100.0
            south_m = v[:, 2] > 90.0
            north_m = v[:, 2] < -80.0
            v[east_m] += [-38.0, 0.0, -16.0]
            v[west_m] += [34.0, 0.0, -1.5]
            v[south_m] += [4.5, 0.0, -9.5]
            v[north_m] += [10.5, 0.0, 4.0]
            if "墨書" in typ:
                tag = 10
                color = "f2e2b6"
            elif "植石" in typ or "長石" in typ:
                tag = 3
            elif "笠木" in typ:
                tag = 0
            elif "金具" in typ:
                tag = 5
            else:
                tag = 1
                color = "57382b"
        elif k.startswith("02BY | 30_共用舞台・01_柳橋の涼み床"):
            # Riverside cooling terrace on the north bank east of Willow Bridge.
            if any(
                w in typ for w in ("張り板", "渡り", "桁", "根太", "高欄", "親柱", "岸受", "鼻板", "水切")
            ):
                lod = 1
            else:
                lod = 2
            tag = 14 if any(w in typ for w in ("張り板", "渡り", "目板", "継ぎ目")) else 1
            if "杭" in typ or "岸受" in typ:
                color = "5c4537"
        elif k.startswith("02BY | 27_運松庵"):
            if any(
                w in typ
                for w in (
                    "杉柱",
                    "下見板",
                    "土壁",
                    "白土",
                    "葺下地",
                    "破風",
                    "棟木",
                    "濡れ縁",
                    "踏石",
                    "路地",
                )
            ):
                lod = 1
            else:
                lod = 2
            if "墨書" in typ:
                tag = 10
                color = "f4e2b4"
            elif "石置" in typ or "踏石" in typ or "束石" in typ or "青石" in typ:
                tag = 3
            elif "白土" in typ or "妻土" in typ:
                tag = 2
            elif "榑板" in typ or "葺下地" in typ:
                tag = 16
                color = "6c5848"
            elif "出格子" in typ or "組子" in typ or "引戸" in typ:
                tag = 1
                color = "5d3e2e"
            else:
                tag = 1
        elif k.startswith("02AW |"):
            if k.startswith("02AW | 02_足洗邸"):
                lod = (
                    1
                    if any(
                        w in typ
                        for w in ("羽目板", "通し柱", "石場建て", "小屋梁", "枠柱", "明り取り", "油煙板")
                    )
                    else 2
                )
                if "墨書" in typ:
                    tag = 10
                    color = "ebd6a6"
                elif "石" in typ:
                    tag = 3
                elif "明り取り" in typ:
                    tag = 6
                else:
                    tag = 16
                    color = "634a3b"
            elif k.startswith("02AW | 03_萱葺"):
                lod = (
                    1
                    if any(w in typ for w in ("萱床", "野地", "葺厚", "棟木", "棟押え", "隅棟", "垂木"))
                    else 2
                )
                tag = (
                    20
                    if any(w in typ for w in ("切藁", "稲茎", "刈込束", "萱床", "葺厚", "隅莚", "棟縛り"))
                    else 1
                )
            elif k.startswith("02AW | 08_雷木"):
                if "社縄" in typ:
                    tag = 13
                    color = "d4be8a"
                elif "鈴" in typ:
                    tag = 5
                elif "白垂" in typ:
                    tag = 2
                else:
                    tag = 1
                    color = "704f3a"
            elif k.startswith("02AW | 09_割れた古木"):
                tag = 9 if "苔" in typ else 16
                color = "4e6c45" if "苔" in typ else "4b3930"
            elif k.startswith("02AW | 10b_"):
                tag = 5 if "鎖樋" in typ else 12
                color = "53665d" if "鎖樋" in typ else "5e473a"
        elif k.startswith("02BF |"):
            if "墨書" in typ:
                tag = 10
                color = "3b241d" if "文文" in typ or "貸本" in typ else "f7e2b2"
            elif "鈴" in typ or "真鍮" in typ or "鋲" in typ or "受金" in typ or "六葉" in typ:
                tag = 5
            elif "朱印" in typ or "短幕" in typ:
                tag = 4
            elif "掲示 | 紙" in typ:
                tag = 13
                color = "f2e5c5"
            elif "袖瓦" in typ or "軒丸" in typ:
                tag = 0
            elif "白縁" in typ or "垂れ壁" in typ:
                tag = 2
            else:
                tag = 1
                color = "5e3e2f"
        elif typ == "泉水":
            tag = 21
            v[:, 1] = np.maximum(v[:, 1], 0.035)
            lod = 0
        elif typ == "石灯籠":
            # Lantern firebox sits near the upper mid-section (Y ~ 1.15..1.55)
            mid_y = float(v[:, 1].mean())
            if 1.16 < mid_y < 1.54 and (v[:, 1].max() - v[:, 1].min()) < 0.38:
                tag = 23
            else:
                tag = 3
        elif typ == "行灯":
            tag = 7
            color = "ffd58e"
        elif typ == "竹垣":
            tag = 9
            color = "7f8b52"
        elif typ == "柳 | 古木":
            tag = 16
            color = "684e40"
        elif typ.startswith("龍身"):
            tag = 19
        elif typ.startswith("龍眼"):
            tag = 22
        elif typ in ("火袋", "提灯 | 地紙"):
            tag = 7
            color = "fa9144" if "朱" in paint else "ffce8a"
        elif typ in ("火袋台", "火袋 | 桟", "火袋 | 柱", "提灯 | 口輪", "金輪", "箍", "常夜燈 | 柱"):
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
            ("筆 ｜", "庵号", "店号", "染抜", "丸紋", "梅鉢", "提灯 ｜", "題簽 ｜", "題名 ｜", "短冊 | 掲示")
        ):
            tag = 10
            if typ.startswith(("提灯 ｜", "題簽 ｜", "題名 ｜", "短冊 | 掲示")):
                color = "452822"
            elif typ.startswith("筆 ｜") and k.startswith(("室 V", "室 K")):
                color = "f4e7c6"
            elif typ in ("筆 ｜ 稗田邸", "筆 ｜ 寺子屋"):
                color = "f8dc8c"
            if typ.startswith(("染抜", "梅鉢", "丸紋")):
                v[:, 2] += 0.065 if v[:, 2].mean() < 14 else -0.066
        elif typ.startswith(("見本台", "脚", "箱 |", "桶 |", "蓋")):
            tag = 14
        elif typ.startswith(("一字額", "看板 |")):
            tag = 1
            color = "27405d" if "紺" in paint else "543328"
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
        # Smart spatial vertex quantization on ultra-dense organic/thatch/rope meshes to keep mobile budgets lean.
        quant_grid = 0.0
        if typ.startswith("柳 | 古木"):
            quant_grid = 0.135
        elif typ == "青果":
            quant_grid = 0.052
        elif nt > 2200 and typ in ("龍身・鱗", "汀", "植込み"):
            quant_grid = 0.046
        elif typ in ("02AW | 軒 | 切藁", "02AW | 稲茎", "02AW | 刈込束"):
            quant_grid = 0.105
        elif typ in ("02AW | 社縄", "02AW | 鎖樋", "02SG | 井戸端の綱"):
            quant_grid = 0.045
        elif typ in ("02BY | 榑板", "02BY | 石置"):
            quant_grid = 0.075
        if quant_grid > 0.0:
            _, ix, inv = np.unique(
                np.rint(v / quant_grid).astype("i"), axis=0, return_index=True, return_inverse=True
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
# Historic Fire Watchtower (火見櫓) with tapered cedar legs, X-bracing, ladder, lookout balcony & bronze alarm bell.
for sx in (-1, 1):
    for sz in (-1, 1):
        # Tapered stone base plinth + cedar leg climbing from wide footing (1.42m) to upper gallery (1.15m)
        bx0, bz0 = 19.9 + sx * 1.42, 34.2 + sz * 1.42
        bx1, bz1 = 19.9 + sx * 1.16, 34.2 + sz * 1.16
        box(bx0, 0.25, bz0, 0.54, 0.52, 0.54, 3, 1, 0.9)
        for seg in range(4):
            t0, t1 = seg / 4.0, (seg + 1) / 4.0
            ym = 0.45 + 12.15 * (t0 + t1) * 0.5
            xm = bx0 + (bx1 - bx0) * (t0 + t1) * 0.5
            zm = bz0 + (bz1 - bz0) * (t0 + t1) * 0.5
            box(xm, ym, zm, 0.25, 3.16, 0.25, 1, 0, 0.84)
for tier, y in enumerate((2.9, 5.7, 8.5, 10.75, 12.55)):
    t = min(1.0, y / 12.55)
    span = 2.84 - 0.52 * t
    if tier == 3:
        # Upper lookout deck + overhanging gallery floor
        box(19.9, y, 34.2, 3.45, 0.24, 3.45, 14, 0, 0.92)
        for s in (-1, 1):
            box(19.9, y + 0.95, 34.2 + s * 1.66, 3.45, 0.12, 0.12, 1, 1, 0.78)
            box(19.9 + s * 1.66, y + 0.95, 34.2, 0.12, 0.12, 3.45, 1, 1, 0.78)
            for bal in np.linspace(-1.45, 1.45, 7):
                box(19.9 + bal, y + 0.52, 34.2 + s * 1.66, 0.08, 0.86, 0.08, 1, 2, 0.78)
                box(19.9 + s * 1.66, y + 0.52, 34.2 + bal, 0.08, 0.86, 0.08, 1, 2, 0.78)
    else:
        for s in (-1, 1):
            box(19.9, y, 34.2 + s * span * 0.5, span + 0.28, 0.18, 0.18, 1, 1, 0.78)
            box(19.9 + s * span * 0.5, y, 34.2, 0.18, 0.18, span + 0.28, 1, 1, 0.78)


# Continuous slanted diagonal X-bracing struts on all four bays & north-side wooden climbing ladder
def strut(p0, p1, thick=0.11, k=1, level=2, tint=0.72):
    d = p1 - p0
    u = np.cross(d, np.array([0.0, 1.0, 0.0]))
    if np.linalg.norm(u) < 1e-4:
        u = np.array([1.0, 0.0, 0.0])
    u = u / np.linalg.norm(u) * (thick * 0.5)
    w = np.cross(d, u)
    w = w / np.linalg.norm(w) * (thick * 0.5)
    pts = np.array(
        [
            p0 - u - w,
            p0 + u - w,
            p0 + u + w,
            p0 - u + w,
            p1 - u - w,
            p1 + u - w,
            p1 + u + w,
            p1 - u + w,
        ]
    )
    put(pts, tris, k, level, tint)


for y0, y1 in ((0.55, 2.9), (2.9, 5.7), (5.7, 8.5), (8.5, 10.75)):
    s0 = 2.84 - 0.52 * (y0 / 12.55)
    s1 = 2.84 - 0.52 * (y1 / 12.55)
    for side in (-1, 1):
        for d in (-1, 1):
            # Front/back faces (Z = +/- span/2)
            strut(
                np.array([19.9 - d * s0 * 0.46, y0, 34.2 + side * s0 * 0.48]),
                np.array([19.9 + d * s1 * 0.46, y1, 34.2 + side * s1 * 0.48]),
            )
            # Left/right faces (X = +/- span/2)
            strut(
                np.array([19.9 + side * s0 * 0.48, y0, 34.2 - d * s0 * 0.46]),
                np.array([19.9 + side * s1 * 0.48, y1, 34.2 + d * s1 * 0.46]),
            )
for lx in (19.62, 20.18):
    box(lx, 5.4, 32.72, 0.09, 10.6, 0.09, 1, 2, 0.82)
for ly in np.arange(0.55, 10.55, 0.42):
    box(19.9, ly, 32.72, 0.62, 0.06, 0.06, 14, 2, 0.9)
# New bell, round torii and matching courtyards share the street surface.
detail(put, box)
# Historic notice stand (高札場).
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
bake_bank(batches, fronds)
print(stats.most_common(35))
d = Path.cwd()
(d / "blocks.gd").write_text(
    "extends RefCounted\n## Canal quarter and outer rows. Local X, Z, width, depth, eaves and ridge in metres.\nconst HOUSES := [\n"
    + "".join("\t" + str(r) + ",\n" for r in houses)
    + "]\n"
)


def write_mesh(name, p, c):
    assert np.isfinite(p).all(), name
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
# Generate the far mesh from the same illuminated vertices as the near mesh.
# Never apply this step twice to previously packed vertex colours.
binary = d / "bake_transport"
subprocess.run(
    [
        os.getenv("CXX", "c++"),
        "-O3",
        "-std=c++17",
        "-fopenmp",
        str(Path(__file__).with_name("transport.cpp")),
        "-o",
        str(binary),
    ],
    check=True,
)
subprocess.run(
    [str(binary), "canal0.bin", "canal1.bin", *[f"carving{i}.bin" for i in range(j + 1)]], check=True
)
with Image.open("street_light.png") as lighting:
    lighting.putalpha(Image.frombytes("L", lighting.size, Path("heights.bin").read_bytes()))
    lighting.save("street_light.png")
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
    | (tags == 21)
    | ((tags == 20) & (areas > 0.22))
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
