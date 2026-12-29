"""Extract only the two surface precincts, in source (east, north, up) coordinates."""

import bpy
import sys
import json
import numpy as np
from pathlib import Path

source = Path(sys.argv[1]).resolve()
code = source.name[:2]
assert code in ("06", "08")
bpy.ops.wm.open_mainfile(filepath=str(source), use_scripts=False)
layers = {o.name: c.name for c in bpy.data.collections for o in c.objects}
rows, plants, samples = [], [], {}
stream = open(code + ".raw", "wb")
for obj in bpy.data.objects:
    name = obj.name
    layer = layers.get(name, "")
    cat = layer.split(" ")[0]
    if code == "06":
        if (
            cat
            not in "10 11 12 13 14 15 16 20 30 32 33 34 40 41 44 50 51 52 53 55 56 57 60 61 62 63 64 65 R01 R02 R09 R10 R11 R19 R22 N06 RT06 BF06".split()
        ):
            continue
        if name.startswith(("波環", "灯のにじみ", "水鏡")):
            continue
    else:
        if (
            cat
            not in "10 11 13 14 15 17 18 20 23 24 25 30 31 33 34 35 36 S1 S2 S3 S4 S5 S6 K L G B H 08.3 08V 08L 08D 08Z".split()
        ):
            continue
        if cat == "08L" and "01 " not in layer or cat == "08Z" and "舳先" not in layer:
            continue
        if name.startswith(("玉砂利", "08.3 | 那智目")) or "千切れ雲" in layer:
            continue
    if obj.type not in {"MESH", "CURVE", "FONT"} or obj.hide_render:
        continue
    transform = np.array(obj.matrix_world, dtype="f")
    # Preserve the placement of individual plants and flower masses. Reuse
    # representative meshes for foliage originally containing millions of leaves.
    species = ""
    if code == "06" and cat in ("30", "32", "57"):
        species = {"30": "culm", "32": "fern", "57": "herb"}[cat]
    if code == "08" and cat in ("23", "24", "25"):
        if cat == "23":
            species = "cedar"
        elif cat == "24" and name.startswith(("葉 ", "山桜 | 五弁", "小枝")):
            species = "pink" if name.startswith("山") else "twig" if name.startswith("小") else "leaf"
        elif cat == "25" and name.startswith(("shrub", "fern", "grass")):
            species = "shrub"
    if species:
        bounds = np.array(obj.bound_box) @ transform[:3, :3].T + transform[:3, 3]
        a, b = bounds.min(0), bounds.max(0)
        if species in ("cedar", "culm"):
            vv = obj.data.vertices
            co = np.empty((len(vv), 3), "f")
            vv.foreach_get("co", co.ravel())
            co = co @ transform[:3, :3].T + transform[:3, 3]
            foot = co[co[:, 2] < co[:, 2].min() + 0.07].mean(axis=0)
        else:
            foot = (a + b) * 0.5
        plants.append([species, *foot.tolist(), *(b - a).tolist(), name])
        if species in ("pink", "leaf", "twig") or samples.get(species, 0) >= 8:
            continue
        samples[species] = samples.get(species, 0) + 1
    convert = obj.type != "MESH"
    mesh = obj.to_mesh() if convert else obj.data
    try:
        if not mesh or not len(mesh.polygons):
            continue
        v = np.empty((len(mesh.vertices), 3), "f")
        mesh.vertices.foreach_get("co", v.ravel())
        v = v @ transform[:3, :3].T + transform[:3, 3]
        t = np.empty((len(mesh.loop_triangles), 3), "i")
        mesh.loop_triangles.foreach_get("vertices", t.ravel())
        if np.linalg.det(transform[:3, :3]) < 0:
            t = t[:, ::-1]
        m = np.empty(len(t), "i")
        mesh.loop_triangles.foreach_get("material_index", m)
        if not len(t):
            continue
        mats = [s.name if s else "?" for s in mesh.materials] or ["?"]
        v.tofile(stream)
        t.tofile(stream)
        m.tofile(stream)
        rows.append([layer, name, len(v), len(t), mats, species])
    finally:
        if convert:
            obj.to_mesh_clear()
stream.close()
Path(code + ".json").write_text(json.dumps([rows, plants], ensure_ascii=False))
print(code, len(rows), len(plants), sum(r[3] for r in rows))
