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


def want(k, n, f, a, b):
    # Keep exterior lettering and the articulated roof edge intact; face count
    # alone cannot distinguish sign lettering from invisible indoor geometry.
    if k.startswith("30 "):
        return n.startswith("柳 | 古木")
    if k.startswith("12 "):
        return True
    if k.startswith("09 "):
        return n.startswith(("舫杭", "船着", "水面の柳葉", "雁木", "舟寄石"))
    if k.startswith("18 "):
        return not n.startswith(("fern", "shrub", "grass"))
    if k.startswith(("02 ｜", "06 ", "05 ", "13 ", "07 ", "14b ", "15 ", "20・", "妻入", "附属")):
        if n.startswith(("鬼瓦", "徳利", "壺", "茶碗", "石灯", "石燈", "筆 ｜", "提灯 ｜")):
            return True
        if n.startswith(("桟瓦", "軒丸")):
            return k.startswith(("02 ｜", "06 "))
    if k.startswith(("03b ", "03c ")):
        return not n.startswith(("鎖", "製本台 | 溝"))
    if k.startswith(("室 V", "内室 V", "動線 V")):
        return (
            n.startswith(
                ("出格子", "障子", "板戸", "表戸", "雨戸", "腰板", "窓", "外壁", "土壁", "建具", "格子")
            )
            and f < 520
        )
    if k.startswith("08 "):
        return n.startswith(("石畳", "笠石"))
    if k.startswith("15 ") and (n.startswith(("机", "竹垣", "腰掛", "積本", "外来本"))):
        return False
    if k.startswith("17 "):
        return not n.startswith(("fern", "grass", "shrub"))
    if k.startswith("14b ") and f > 350:
        return False
    if k.startswith(
        (
            "02 ｜",
            "05 ",
            "06 ",
            "07 ",
            "10 ",
            "11 ",
            "13 ",
            "14 ",
            "14b ",
            "15 ",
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
        if not want(k, n, f, a, b):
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
