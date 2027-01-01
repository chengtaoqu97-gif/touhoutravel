"""Extract only original #07 terrain, planting, stage, & gate. No embedded scripts."""
from pathlib import Path
import sys
import bpy
import numpy as np

path, out = map(Path, sys.argv[-2:])
bpy.ops.wm.open_mainfile(filepath=str(path.resolve()), use_scripts=False)
out.mkdir(exist_ok=True)

def field(objs, name, n=1, dtype='f'):
    data = np.empty((len(objs), n), dtype)
    objs.foreach_get(name, data.ravel())
    return data

def geometry(o, world):
    mesh = o.data
    v = field(mesh.vertices, 'co', 3)
    n = field(mesh.vertices, 'normal', 3)
    if world:
        matrix = np.array(o.matrix_world)
        v = v @ matrix[:3,:3].T + matrix[:3,3]
        n = n @ np.linalg.inv(matrix[:3,:3])
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6)
    faces = field(mesh.loop_triangles, 'vertices', 3, 'i')
    if world and np.linalg.det(matrix[:3,:3]) < 0:
        faces = faces[:,::-1]
    idx = field(mesh.loop_triangles, 'material_index', 1, 'i')[:,0]
    mats = [m.name if m else '' for m in mesh.materials] or ['']
    return v, n, faces, np.array(mats)[idx]

def save(name, objects, world=True):
    vertices, indices, materials = [], [], []
    offset = 0
    for obj in objects:
        if obj.type!='MESH' or obj.hide_render or obj.name.startswith("G07H_星野气"):
            continue
        v, n, f, m = geometry(obj, world)
        vertices.append(np.hstack((v,n)))
        indices.append(f+offset)
        materials.append(m)
        offset += len(v)
    np.savez(out / name, vertices=np.vstack(vertices).astype('f'),
             indices=np.vstack(indices), materials=np.concatenate(materials))

for key, prefixes in [('stage',('檜舞台','长凳','06 ·','11 ·','12 ·','13 ·','15 ·','16 ·','P07_R1')),
                      ('strings',('14 ·',)), ('gate',tuple('G07H_0%d ·'%i for i in range(1,5)))]:
    save(key,(o for c in bpy.data.collections if c.name.startswith(prefixes) for o in c.objects))
for key, group, ids in [('near','近野 · 折瓣',[0,4]),('mid','远坡 · 风带',[0,3]),
                        ('tree','混交林 · 林冠',[0,8]),('grass','岸草 · 金穗与野花',[0,6])]:
    objects = sorted(bpy.data.collections['苗圃 · '+group].objects,key=lambda o:o.name)
    for i,index in enumerate(ids):
        save(key+str(i),[objects[index]],False)
for i,name in enumerate(['花径 · 蕊丝','近野 · 折瓣','坡中 · 花浪','远坡 · 风带','岸草 · 金穗与野花','混交林 · 林冠']):
    m = bpy.data.objects[name].data
    a = np.hstack((field(m.vertices,'co',3),field(m.attributes['Wind'].data,'vector',3),
                   field(m.attributes['Size'].data,'vector',3),field(m.attributes['Form'].data,'value',1,'i')))
    np.save(out / ('cloud%d'%i),a.astype('f'))
    print(name,len(a),a.min(0).round(2),a.max(0).round(2))
m = bpy.data.objects['01 · 南倾地表'].data
a = np.hstack((field(m.vertices,'co',3),field(m.attributes['tone'].data,'value'),
               field(m.attributes['P07_trample'].data,'value')))
print('land',a.shape,a.min(0),a.max(0),len(np.unique(a[:,0])),len(np.unique(a[:,1])))
np.save(out/'ground',a)
