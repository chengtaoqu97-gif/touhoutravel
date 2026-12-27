"""Read the public 02-Human-Village scene with bpy 5.2.1. Run in a scratch directory."""

import json
import sys
from pathlib import Path

import bpy
import mathutils
import numpy as np

bpy.ops.wm.open_mainfile(filepath=str(Path(sys.argv[1]).resolve()), use_scripts=False)
C = {o.name: c.name for c in bpy.data.collections for o in c.objects}


def item(o):
    m = o.matrix_world
    points = [m @ mathutils.Vector(co) for co in o.bound_box]
    return [
        C[o.name],
        o.name,
        o.data.name,
        len(o.data.polygons),
        [round(min(t), 2) for t in zip(*points)],
        [round(max(t), 2) for t in zip(*points)],
        [m.name if m else "?" for m in o.data.materials],
    ]


objects = [item(o) for o in bpy.data.objects if o.type == "MESH" and o.name in C]
Path("fast.json").write_text(json.dumps(objects, ensure_ascii=False), encoding="utf-8")
O = {o[1]: o for o in objects}


def want(k, n, f, a, b, mats):
    # Keep exterior lettering and the articulated roof edge intact; face count
    # alone cannot distinguish sign lettering from invisible indoor geometry.
    if k.startswith("02BY夜"):
        return False
    if k.startswith("30 "):
        return n.startswith("柳 | 古木")
    if k.startswith("12 "):
        return True
    if k.startswith("09 "):
        return n.startswith(("舫杭", "船着", "水面の柳葉", "雁木", "舟寄石"))
    if k.startswith("18 "):
        return not n.startswith(("fern", "shrub", "grass"))
    # Suzunaan exterior joinery, mushikomado attic windows, Bunbunmaru window flyers, shop bell & soba bridgefront
    if k.startswith(("02BF | 01_", "02BF | 02_", "02BF | 09_", "02BF | 13_")):
        return not n.startswith(("02BF | 小釘",))
    # Willow Bridge riverside cooling deck (skip microscopic nails and deep submerged pilings)
    if k.startswith("02BY | 30_共用舞台・01_柳橋の涼み床"):
        return not n.startswith(("02BY | 鎹", "02BY | 杭・没水部"))
    # Unshou-an shingle-and-stone-weighted cottage west of Terakoya (exterior shell + signage)
    if k.startswith(("02BY | 27_運松庵・01_", "02BY | 27_運松庵・02_", "02BY | 27_運松庵・03_")):
        return not n.startswith(("02BY | 畳目", "02BY | 畳", "02BY | 縁布", "02BY | 角釘", "02BY | 天井板"))
    # Roadside Inari Shrine (exterior architecture + calligraphy; Godot provides surrounding trees)
    if k.startswith("22 ｜"):
        return not n.startswith(("fern", "shrub", "grass", "樹冠", "小花", "庭木", "植込み"))
    # Two wooden Edo handcarts
    if k.startswith("19 ｜"):
        return True
    # Village well with pulley & cedar roof
    if k.startswith("02SG | 南畦・02_井桁と釣瓶"):
        return True
    # Four directional road signposts (Shrine / Temple / Bamboo / Woods)
    if k.startswith("02YS | 10_道しるべ・四口"):
        return True
    # Canon Kappa Warehouse (Ashiarai-yashiki) & Lightning-split tree + Mouse Hokora
    if k.startswith("02AW | 02_足洗邸"):
        return not n.startswith(("02AW | 打ち跡", "02AW | 踏み磨きの板間", "02AW | 裏板間", "02AW | 仕切", "02AW | 上り框"))
    if k.startswith("02AW | 03_萱葺"):
        return True
    if k.startswith(("02AW | 08_雷木", "02AW | 09_割れた古木")):
        return True
    if k.startswith("02AW | 10b_雨仕舞"):
        return n.startswith(("02AW | 鎖樋", "02AW | 受水甕", "02AW | 受水縁", "02AW | 口の巻返し", "02AW | 前壺", "02AW | 甕口"))
    # Hieda Mansion pond, gate nameplate, stone lanterns, corridors & Akyuu's study exterior
    if k.startswith("14 ｜"):
        if n.startswith(("fern", "shrub", "grass", "樹冠", "小花", "庭木", "竹骨", "植込み")):
            return False
        return True
    if k.startswith("14b ｜"):
        if n.startswith(("外来本", "箔押", "背題", "溝", "朝顔", "引手", "帯", "題名", "積本", "和本", "書架", "机", "ターンテーブル", "レコード", "レーベル", "桟瓦", "軒丸")):
            return False
        return f <= 1200
    # Terakoya schoolhouse, bamboo yard fence & gate plaque (keep exterior, skip indoor desks/books)
    if k.startswith("15 ｜"):
        if n.startswith(("fern", "shrub", "grass", "樹冠", "小花", "庭木", "植込み", "机", "腰掛", "積本", "外来本", "書架", "半紙", "題簽", "箔押", "背題", "帯", "板書", "習字", "黒板", "桟瓦", "軒丸")):
            return False
        return f <= 1200 or n.startswith(("筆 ｜", "鬼瓦"))
    if k.startswith(("02 ｜", "06 ", "05 ", "13 ", "07 ", "20・", "妻入", "附属")):
        if n.startswith(("鬼瓦", "徳利", "壺", "茶碗", "石灯", "石燈", "筆 ｜", "提灯 ｜")):
            return True
        if n.startswith(("桟瓦", "軒丸")):
            return k.startswith(("02 ｜", "06 "))
    if k.startswith(("03b ", "03c ")):
        return not n.startswith(("鎖", "製本台 | 溝"))
    if k.startswith(("室 V", "室 K", "内室 V", "動線 V")):
        # Recover street-facing exterior calligraphy plaques (奉書), mounting brackets & stone thresholds
        if k.startswith(("室 V", "室 K")):
            if n.startswith("看板受") or n.startswith("玄関石"):
                return True
            if n.startswith("筆 ｜") and any("奉書" in m for m in mats):
                return True
            if n.startswith("看板 | 欅") and any("草木染" in m for m in mats):
                return True
        return (
            n.startswith(
                ("出格子", "障子", "板戸", "表戸", "雨戸", "腰板", "窓", "外壁", "土壁", "建具", "格子")
            )
            and f < 520
        )
    if k.startswith("08 "):
        return n.startswith(("石畳", "笠石"))
    if k.startswith("17 "):
        return not n.startswith(("fern", "grass", "shrub"))
    if k.startswith(
        (
            "02 ｜",
            "05 ",
            "06 ",
            "07 ",
            "10 ",
            "11 ",
            "13 ",
            "20・",
            "妻入",
            "附属",
            "28 ",
            "03c ",
            "03b ",
        )
    ):
        return (
            not n.startswith(
                (
                    "桟瓦",
                    "軒丸",
                    "鬼瓦",
                    "壺",
                    "竹骨",
                    "徳利",
                    "庭木",
                    "花",
                    "庭石",
                    "石灯",
                    "苔",
                    "fern",
                    "草",
                    "樹冠",
                    "grass",
                    "shrub",
                    "茶碗",
                    "石燈",
                )
            )
            and f <= 1200
        )
    return False


rec = []
with open("vraw", "wb") as out:
    for o in bpy.data.objects:
        if o.name not in O:
            continue
        k, n, _, f, a, b, m = O[o.name]
        if not want(k, n, f, a, b, m):
            continue
        d = o.data
        v = np.empty((len(d.vertices), 3), "f")
        d.vertices.foreach_get("co", v.ravel())
        T = np.array(o.matrix_world)
        v = (v @ T[:3, :3].T + T[:3, 3]).astype("f")
        t = np.empty((len(d.loop_triangles), 3), "i")
        d.loop_triangles.foreach_get("vertices", t.ravel())
        if not len(t):
            continue
        if np.linalg.det(T[:3, :3]) < 0:
            t = t[:, ::-1]
        v.tofile(out)
        t.tofile(out)
        rec.append((n, len(v), len(t)))
Path("vraw.json").write_text(json.dumps(rec), encoding="utf-8")
print(len(rec), sum(o[2] for o in rec))
