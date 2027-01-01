"""Bake in metres, X east, Z south. Input is numeric arrays from read.py."""
from pathlib import Path
import re
import sys
import meshoptimizer as opt
import numpy as np
from scipy.interpolate import RegularGridInterpolator
from scipy.ndimage import gaussian_filter
from scipy.spatial.transform import Rotation

src, out = map(Path, sys.argv[1:3])
out.mkdir(exist_ok=True)
rng = np.random.default_rng(707)

def save(name, v, n, c, f):
    assert len(v)==len(n)==len(c) and np.max(f)<len(v) and np.min(f)>=0
    print(name,len(v),len(f))
    with (out / (name+'.bin')).open('wb') as file:
        np.array([len(v)],'<u4').tofile(file)
        for a in [v,n,c]:
            np.asarray(a,'<f4').tofile(file)
        np.asarray(f,'<u4').tofile(file)

# Keep separate palette indices at touching material seams.
palette = [
 ('灯纱|灯芯|美浓纸',7,'ffdd92'), ('灯笼',6,'fa4925'),
 ('绯缎|缨穗|朱漆|朱柱|朱栏|柱头 · 丹|朱绳',4,'be3524'),
 ('鎏金|黄铜|金泥|包角|铜|星点|嵌条',5,'e8af53'),
 ('松绿|青漆|青檀',4,'246d5b'), ('墨松',4,'244637'),
 ('杮葺|板葺き',1,'45303a'), ('础石',3,'888786'),
 ('云杉|虎纹枫|大太鼓',4,'c9571c'),('桧|樱木|白枫',1,'df9b5c'),
 ('银|嵌贝',5,'d8e4e7'), ('铁蓝|绀|青帷',10,'303951'),('铁|乌木|玄漆|五线',5,'302331'),
 ('纸|弓毛|绢|鼓革',2,'f6dfaf'), ('天青',10,'73adbe'),
 ('紫檀|横架|皮',1,'6a3330'),('榉叶',9,'455f35'),('杉 · 梢',9,'274838'),('裂皮',11,'533930'),
 ('蜜黄',16,'ffc008'),('柠檬',16,'ffdf37'),('蜜盘',17,'592c17'),('幼蕊',17,'9b541e'),
 ('授粉环',16,'ed8d0f'),('叶肉',18,'558532'),('脉络|新绿',18,'9eae4a'),('老叶|底叶|干',18,'ae8232'),
 ('总苞|花梗',18,'799433'),('',1,'a05c36')]
def swatch(m):
    for pat,k,h in palette:
        if re.search(pat,m):
            return np.r_[np.frombuffer(bytes.fromhex(h),'u1')/255.,k]

def convert(name, budget=0, alias=None):
    raw = np.load(src/(name+'.npz'))
    data,tri,mats = raw['vertices'],raw['indices'],raw['materials']
    vertices,faces,colors = [],[],[]
    offset = 0
    for m in np.unique(mats):
        f = tri[mats==m]
        if budget and len(f)>30:
            flat = f.ravel().astype('u4')
            dst = np.empty_like(flat)
            target=max(74 if m=="裂皮" else 8,round(len(f)*budget/len(tri)))
            count=opt.simplify_sloppy(dst,flat,data[:,:3].copy(),target_index_count=target*3,target_error=.15 if name.startswith("tree") and m!="裂皮" else .055)
            if count>=12:
                f=dst[:count].reshape(-1,3)
        ids,idx = np.unique(f.ravel(),return_inverse=True)
        a = data[ids]
        faces.append(idx.reshape(-1,3)[:,[0,2,1]]+offset)
        vertices.append(a[:,[0,2,1,3,5,4]]*[1,1,-1,1,1,-1])
        c = np.tile(swatch(m),(len(a),1))
        if name.startswith(('near','mid','grass','tree')):
            c[:,:3]*=np.clip(.62+a[:,2:3]*(.065 if 'tree' in name else .29),.55,1.1)
        else:
            c[:,:3]*=.94+.06*np.sin(a[:,0:1]*4+a[:,1:2]*.8)
        colors.append(c.clip(0,[1,1,1,32]))
        offset+=len(a)
    data=np.vstack(vertices)
    save(alias or name,data[:,:3],data[:,3:],np.vstack(colors),np.vstack(faces))

for name in ['stage','strings','gate','near0','near1','mid0','mid1']:
    convert(name)
for i in range(2):
    convert('tree'+str(i),230)
    convert('grass'+str(i),90)
convert('stage',4200,'skyline')

def smooth(t):
    t=np.clip(t,0,1)
    return t*t*(3-2*t)

# Match original relief to the atlas beyond the tree line, independently of GPU tile LOD.
a=np.load(src/'ground.npy').reshape(793,708,5)
sample=RegularGridInterpolator((a[:,0,1],a[0,:,0]),a[:,:,2:])
x,z=np.meshgrid(np.arange(-204,205),np.arange(-180,157))
g=sample((-z.clip(-144,120),x.clip(-168,168)))
fade=smooth(np.maximum(np.abs(x)-168,np.abs(z+12)-132)/36.)
# Continue the southward grade through the outer collar rather than creating
# a moat around the upland. Shared with Moon.height and precinct_height.
y=g[:,:,0]*(1-fade)+(17.-.065*(z+12))*fade
clouds=[np.load(src/('cloud%d.npy'%i)) for i in range(6)]
flowers=np.vstack(clouds[:4])
# Clear and grade the three runes, without shifting the stage or its approaches.
runes=[(-8,-118),(-5,-3),(0,108)]
for cx,cz in runes:
    weight=smooth((6-np.hypot(x-cx,z-cz))/2.5)
    y+=weight*(y[cz+180,cx+204]-y)
for key,points in [('flowers',flowers),('grass',clouds[4]),('tree',clouds[5])]:
    for cx,cz in runes:
        points=points[np.hypot(points[:,0]-cx,points[:,1]+cz)>4.]
    if key!='tree':
        points=points[~((np.abs(points[:,0]-7.74)<2.65)&(points[:,1]>25.6)&(points[:,1]<35.))]
    if key=='flowers':
        flowers=points
    points[:,2]=RegularGridInterpolator((z[:,0],x[0,:]),y)((-points[:,1],points[:,0]))
    if key=='grass':
        points=points[::3]
    if key=='tree':
        points[:,9]=points[:,9]>=6
    # Reuse bases and quantize angles. Positions always retain sub-centimetre precision.
    angles=np.round(points[:,3:6]*[16,16,10])/[16,16,10]
    scale=np.round(points[:,6:9]*12)/12.
    basis=Rotation.from_euler('xyz',angles).as_matrix()*scale[:,None,:]
    conv=np.array([[1,0,0],[0,0,1],[0,-1,0]])
    buf=np.empty((len(points),3,4),'f')
    buf[:,:,:3]=conv@basis@conv.T
    buf[:,:,3]=points[:,:3]@conv.T
    size=64 if key=='tree' else 8
    # Split trees by species. Each flower tile takes one of two shapes per detail tier.
    ids=np.floor(buf[:,[0,2],3]/size).astype(int)
    ident=ids[:,0]*1000+ids[:,1]*10+(points[:,9].astype(int) if key=='tree' else 0)
    order=np.argsort(ident)
    with (out/(key+'.dat')).open('wb') as f:
        for group in np.split(order,np.flatnonzero(np.diff(ident[order]))+1):
            i=group[0]
            variant=int(points[i,9])%2
            np.array([*ids[i],variant,len(group)],'<i4').tofile(f)
            buf[group].tofile(f)
    print(key,len(points))

y.astype('<f4').tofile(out/'floor.f32')
dz,dx=np.gradient(y)
norm=np.stack((-dx,np.ones_like(dx),-dz),2)
norm/=np.linalg.norm(norm,axis=2,keepdims=True)
field=np.zeros_like(y)
np.add.at(field,(np.rint(180-flowers[:,1]).astype(int),np.rint(204+flowers[:,0]).astype(int)),1)
mask=np.clip(gaussian_filter(field,1.06)/3.1,0,1)
road=np.maximum(g[:,:,1],g[:,:,2])*(1.-fade)
palette_map=np.stack([mask,road,rng.uniform(.15,.95,x.shape),np.full(x.shape,32)],2)
for name,step in [('land',1),('highland',4)]:
    coords=np.stack([x,y,z],2)[::step,::step]
    h,w=coords.shape[:2]
    indices=np.arange(w*h).reshape(h,w)[:-1,:-1].ravel()
    save(name,coords.reshape(-1,3),norm[::step,::step].reshape(-1,3),palette_map[::step,::step].reshape(-1,4),
         (indices[:,None]+[0,1,w,1,w+1,w]).reshape(-1,3))
# Centre of the authored winding trail, from north pass to southern footpath.
print('path',[(int(np.argmax(road[i,188:220]))-16,i-180) for i in range(36,301,6)])

# Opaque, silhouette-preserving stand-ins for windy slopes beyond the leaf-detail radius.
def proxy(name, horizon):
    vertices=[]
    faces=[]
    colors=[]
    def fan(points, color):
        start=len(vertices)
        vertices.extend(points)
        colors.extend([color]*len(points))
        for i in range(2,len(points)):
            faces.append([start,start+i-1,start+i])
    if not horizon:
        fan([(-.022,-.07,0),(.022,-.07,0),(.02,1.67,.12),(-.02,1.67,.12)],swatch('花梗'))
        for theta,h in [(1.,.65),(3.7,.93),(-.6,1.2),(2.2,1.42)]:
            s,c=np.sin(theta),np.cos(theta)
            fan([(0,h,.08),(.19*c-.16*s,h+.15,.19*s+.16*c+.08),(.42*c,h-.02,.42*s+.08),
                 (.19*c+.16*s,h+.12,.19*s-.16*c+.08)],swatch('叶肉'))
    else:
        fan([(-.31,.58,0),(.31,.58,0),(0,1.78,.14)],swatch('叶肉'))
    def disk(rad,depth,n,color):
        fan([(rad*np.cos(a),1.68+.91*rad*np.sin(a),.18+depth-.41*rad*np.sin(a))
             for a in np.arange(n)*np.pi*2/n],swatch(color))
    disk(.291 if horizon else .258,0,7 if horizon else 10,'蜜黄')
    disk(.107 if horizon else .093,.019,5 if horizon else 7,'蜜盘')
    v=np.array(vertices)
    save(name,v,np.tile([0.,.41,.91],(len(v),1)),colors,faces)
proxy('bloom',False)
proxy('distant',True)
