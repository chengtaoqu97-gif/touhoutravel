#!/usr/bin/env python3
"""Bake Scarlet Mansion • exterior edition. Requires Python 3.10+, Pillow, NumPy.
No external art, fonts, or plugins. Coordinates: metres, +Y up, front +Z.
Run from any directory. All materials are embedded in one ordinary glTF 2 GLB.
"""
import io, json, struct
from math import sin, cos, radians, pi, sqrt, atan2, hypot
from pathlib import Path
from collections import defaultdict
import numpy as np
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent / 'godot/architecture/scarlet'
OUT.mkdir(exist_ok=True, parents=True)
TAU = 2*pi
rng = np.random.default_rng(314159)
textures, materials, views, accessors, images = [], [], [], [], []
binary = bytearray()


def block(data, target=None):
    binary.extend(b'\0'*(-len(binary)%4))
    views.append(dict(buffer=0, byteOffset=len(binary), byteLength=len(data)))
    if target:
        views[-1]['target'] = target
    binary.extend(data)
    return len(views)-1


def image(name, pixels):
    stream = io.BytesIO()
    if isinstance(pixels, np.ndarray):
        pixels = Image.fromarray(np.clip(pixels, 0, 255).astype('uint8'))
    pixels.save(stream, format='PNG')
    images.append(dict(name=name, mimeType='image/png', bufferView=block(stream.getvalue())))
    textures.append(dict(sampler=0, source=len(images)-1))
    return dict(index=len(textures)-1)


def material(name, tex=None, rough=.8, metal=0., glow=0., relief=None):
    pbr = dict(metallicFactor=metal, roughnessFactor=rough)
    mat = dict(name=name, pbrMetallicRoughness=pbr)
    if tex is not None:
        pbr['baseColorTexture'] = image(name, tex)
    if relief is not None:
        mat['normalTexture'] = image(name+'_relief', relief)
    if glow:
        mat['emissiveFactor'] = [glow]*3
        if tex is not None:
            mat['emissiveTexture'] = pbr['baseColorTexture']
    materials.append(mat)
    return len(materials)-1


def masonry(name, nx, ny, unit, tint, slate=False):
    """Seamless running bond / overlapping scale slates with baked relief."""
    N = 512
    v,u = np.mgrid[0:N,0:N]/N
    rows = v*ny
    cols = u*nx+(np.floor(rows)%2)*.5
    h,w = rows%1, cols%1
    i,j = rows.astype(int)%ny, cols.astype(int)%nx

    def noise(n):
        a = rng.normal(size=(n,n)).astype('float32')
        ext = np.pad(a,1,'wrap')
        return np.asarray(Image.fromarray(ext).resize((N+2*N//n,)*2, Image.Resampling.BICUBIC))[N//n:N//n+N,N//n:N//n+N]
    grain = noise(8)*3 + noise(32)*3 + noise(128)*2 + noise(512)*2
    var = rng.normal(size=(ny,nx))[i,j]
    if slate:
        d = np.minimum(np.minimum(w,1-w)*1.2, np.minimum(h,1-h))
        raised = np.clip((d+grain*.001)/.043,0,1)
        height = raised*(.46+.6*h)
        scalar = .76+.26*h+.048*var+grain*.004-(1-raised)*.3+.13*np.exp(-((h-.92)/.025)**2)
    else:
        d = np.minimum(np.minimum(w,1-w)*2, np.minimum(h,1-h))
        raised = np.clip((d-.02+grain*.0025)/.06,0,1)
        height = (1-(1-raised)**2)*.62 + grain*.003
        scalar = .92+grain*.005+var*.061-.23*(1-raised)+.10*np.exp(-((h-.072)/.026)**2)
    bump = np.stack([(np.roll(height,1,1)-np.roll(height,-1,1))*.6,
                     (np.roll(height,-1,0)-np.roll(height,1,0))*.6,
                     np.ones_like(h)], axis=2)
    bump /= np.linalg.norm(bump,axis=-1,keepdims=True)
    rgb = scalar[:,:,None]*tint
    rgb[:,:,0] += 2*var
    rgb[:,:,2] -= 2*var
    ident = material(name,rgb,rough=.65 if slate else .87,relief=(1+bump)*127.5)
    tiling[ident]=unit
    return ident


def radial(n, r, phase=0., center=(512,512)):
    return [(center[0]+r*sin(i*TAU/n+phase),center[1]-r*cos(i*TAU/n+phase)) for i in range(n)]


def dial(rose=False):
    """Original rosette and Roman numeral chapter ring; no font dependency."""
    im = Image.new('RGB',(1024,1024),'#25192a')
    d = ImageDraw.Draw(im)
    def circ(r, fill=None, color=None, w=1, p=(512,512)):
        x,y=p
        d.ellipse((x-r,y-r,x+r,y+r),fill,color,w)
    gilt, dark, ivory = '#ebb36a','#292131','#ffdc9b'
    if rose:
        circ(491,'#8e2445',gilt,16)
        for r in (140,181,297,320,418,442,469):
            circ(r,None,'#ec9059',11)
        for i in range(16):
            a = i*TAU/16
            def pt(r,s=0): return (512+r*sin(a+s),512-r*cos(a+s))
            points=[pt(465),pt(385,.121),pt(278,.15),pt(121),pt(278,-.15),pt(385,-.121)]
            d.polygon(points,'#662544' if i%2 else '#c92c54',dark,10)
            d.polygon([pt(420),pt(325,.085),pt(207),pt(325,-.085)],'#eb5370','#ffb458',6)
            d.polygon([pt(384),pt(325,.038),pt(265),pt(325,-.038)],ivory)
            circ(34, '#6b203c', dark,8,pt(421,.19635))
            circ(13, '#ff8a65', None,1,pt(421,.19635))
        for r,fill in ((156,dark),(140,ivory),(127,'#aa2948')):
            circ(r,fill)
        d.polygon([radial(16,118 if i%2==0 else 57)[i] for i in range(16)],ivory)
        circ(47,'#e53150',dark,7)
        return im
    circ(508,'#6b3438',ivory,9)
    circ(492,dark,gilt,11)
    circ(466,'#f5cb92',dark,13)
    circ(427,'#ffe6b7',dark,7)
    circ(289,'#d99e66',dark,7)
    circ(276,'#ffe5b6',dark,6)
    for i in range(60):
        a = i*TAU/60
        def xy(r,dx=0): return (512+sin(a)*r+cos(a)*dx,512-cos(a)*r+sin(a)*dx)
        d.line([xy(456),xy(423 if i%5==0 else 439)], dark, 10 if i%5==0 else 5)
        if i%5: continue
        numeral = ['XII','I','II','III','IV','V','VI','VII','VIII','IX','X','XI'][i//5]
        widths = [29 if k=='I' else 60 for k in numeral]
        start = -sum(widths)/2
        for k,q in zip(numeral,widths):
            left,right,mid = start+5,start+q-5,start+q/2
            def stroke(x,y,w=12): d.line([xy(402,x),xy(312,y)],dark,w)
            if k=='I': stroke(mid,mid)
            elif k=='X': stroke(left,right,15); stroke(right,left,10)
            else: stroke(left,mid,15); stroke(right,mid,10)
            d.line([xy(404,left-4),xy(404,right+4)],dark,8)
            d.line([xy(311,left-4),xy(311,right+4)],dark,7)
            start+=q
        d.polygon([xy(262),xy(184,35),xy(75),xy(184,-35)],'#d18d54')
        circ(9,dark,None,1,xy(482))
    circ(147,None,'#bd7547',6)
    circ(120,None,'#da9e5a',5)
    circ(64,dark,gilt,12)
    return im


def window_light(variant):
    """Two by three ruby lights, gilded lead cames, quatrefoils, fanlight."""
    im = Image.new('RGB',(480,1200),'#23182a')
    d = ImageDraw.Draw(im)
    bronze='#b06b4c'
    if variant:
        # Narrow exterior windows behave like leaded ruby glass, not light boxes.
        outer,inner,glint = (('#632636','#291728','#af614a'),
                             ('#802333','#411d31','#d98555'),
                             ('#ad3535','#6c222e','#efae69'))[variant-1]
        for i in range(2):
            for j in range(4):
                x,y=15+230*i,252+233*j
                d.rectangle((x,y,x+216,y+221), outer,'#45202a',8)
                d.rectangle((x+13,y+14,x+203,y+207), inner,glint,4)
                u,v=x+108,y+109
                d.polygon([(u,v-88),(u+87,v),(u,v+88),(u-87,v)],inner,outer,5)
                d.polygon([(u,v-26),(u+22,v),(u,v+26),(u-22,v)],outer,glint,3)
                d.line([(x+22,y+194),(x+194,y+194)], outer,4)
        d.pieslice((11,12,469,472),180,360,inner,bronze,7)
        for a in (-1,1):
            d.arc((240-185+(-185 if a<0 else 0),52,240+(185 if a>0 else 0)+185,389),201,339,outer,8)
            cx,cy=240+100*a,164
            d.ellipse((cx-62,cy-64,cx+62,cy+64),outer,glint,8)
            d.ellipse((cx-45,cy-46,cx+45,cy+46),inner,glint,4)
            d.line((cx,cy+56,cx+25*a,cy+16,cx-28*a,cy-16),glint,8)
        d.polygon(((240,39),(268,116),(240,206),(212,116)),outer,glint,6)
        return im.resize((256,640), Image.Resampling.LANCZOS)
    for i in range(2):
        for j in range(3):
            x,y=16+230*i,253+312*j
            d.rectangle((x,y,x+216,y+300), '#792439',bronze,6)
            d.rectangle((x+16,y+15,x+200,y+285), '#391e39','#fa9b60',5)
            x+=108; y+=150
            for w,h,c in ((91,133,'#9f2544'),(80,115,'#e13a51'),(60,93,'#ff794b'),(54,85,'#802039')):
                d.polygon(((x-w,y),(x,y-h),(x+w,y),(x,y+h)),c)
            for a,b in ((1,0),(-1,0),(0,1),(0,-1)):
                cx,cy=x+21*a,y+28*b
                d.ellipse((cx-17,cy-20,cx+17,cy+20),'#ff8e67','#ffcc8c',3)
            d.polygon(((x,y-35),(x-12,y),(x,y+35),(x+12,y)),'#ffda85')
    d.pieslice((11,12,469,472),180,360,'#872443',bronze,7)
    for i in range(9):
        a=(i-4)*pi/9
        def pt(r,b=0): return (240+r*sin(a+b),240-r*cos(a+b))
        d.polygon((pt(14),pt(144,-.138),pt(216),pt(144,.138)),'#f04956','#ffc57f',4)
    return im.resize((256,640), Image.Resampling.LANCZOS)


tiling = {}
BRICK = masonry('Ox-blood brick',8,16,3.84,[167,66,63])
SLATE = masonry('Crimson scale tiles',12,16,4.2,[147,40,54],True)
STONE = masonry('Ashlar plinth',4,8,3.2,[138,116,117])
CAST = material('Limestone and iron')
GOLD = material('Old brass',rough=.35,metal=.51)
glass_atlas = np.concatenate([np.asarray(window_light(k)) for k in range(4)],axis=1)
RUBY = material('Ruby stained glass',glass_atlas,.38,.09,.24)
CLOCK = material('Ivory clock',dial(),.68,.06,.15)
ROSE = material('Blood rose',dial(True),.23,.11,.55)
LAMP = material('Honey glass',np.tile([255,181,93],(4,4,1)),.26,0,.93)
PARCH='e7bf94'; LIGHT='f3d6b0'; RED='b74e44'; UMBER='9b5a50'; MUTE='ac826e'; DARK='432936'
BAND='583441'; INK='302738'; STEEL='453c4c'; GILT='e9ad5d'; BRONZE='986041'
SNOW='ffffff'
# All elements are merged by material; no per-window scene nodes or runtime boilerplate.
parts=defaultdict(lambda: ([],[],{}))
cos_a,sin_a,tx,ty,tz = (1.,0.,0.,0.,0.)


def frame(x=0,y=0,z=0,a=0):
    global cos_a,sin_a,tx,ty,tz
    cos_a,sin_a,tx,ty,tz=cos(a),sin(a),x,y,z


def rgb(hexcode,shade=1.):
    if isinstance(hexcode,str):
        value=np.array([int(hexcode[i:i+2],16) for i in (0,2,4)])/255.
        return tuple(np.clip(np.round(255*shade*((value+.055)/1.055)**2.4),0,255).astype(int))
    return hexcode

colors = {}


def poly(pts, color=SNOW, mat=CAST, uv=None, reverse=False):
    """Emit a convex polygon, CCW. Physical UV scales for all built surfaces."""
    if reverse:
        pts = pts[::-1]
        if uv: uv=uv[::-1]
    (x,y,z),(u,v,w),(i,j,k)=pts[:3]
    x1,y1,z1=u-x,v-y,w-z
    x2,y2,z2=i-x,j-y,k-z
    nx,ny,nz=y1*z2-z1*y2,z1*x2-x1*z2,x1*y2-y1*x2
    m=sqrt(nx**2+ny**2+nz**2)
    if m<1.e-8: return
    nx,ny,nz=nx/m,ny/m,nz/m
    normal=((nx*cos_a+nz*sin_a),ny,(nz*cos_a-nx*sin_a))
    if uv is None and mat in tiling:
        scale=tiling[mat]
        horizontal=hypot(nx,nz)
        if horizontal<1e-5:
            uv=[(x/scale,z/scale) for x,y,z in pts]
        else:
            uv=[((x*nz-z*nx)/(horizontal*scale),((x*nx+z*nz)*ny/horizontal-y*horizontal)/scale) for x,y,z in pts]
    if uv is None: uv = [(0.,0.)]*len(pts)
    if color not in colors: colors[color]=rgb(color)
    col=colors[color]
    vertex,indices,dedup=parts[mat]
    face=[]
    for (x,y,z),tex in zip(pts,uv):
        key=(tx+x*cos_a+z*sin_a,ty+y,tz+z*cos_a-x*sin_a,*normal,*tex,*col,255)
        idx=dedup.get(key)
        if idx is None:
            idx=dedup[key]=len(vertex)
            vertex.append(key)
        face.append(idx)
    for i in range(1,len(pts)-1):
        indices.extend((face[0],face[i],face[i+1]))


def box(x,y,z,w,h,d,c=SNOW,m=CAST, omit=''):
    """Centred block; omit occluded faces using FBRLTU."""
    a,b=x-w/2,x+w/2
    i,j=y-h/2,y+h/2
    s,t=z-d/2,z+d/2
    if 'F' not in omit: poly([(a,i,t),(b,i,t),(b,j,t),(a,j,t)],c,m)
    if 'B' not in omit: poly([(b,i,s),(a,i,s),(a,j,s),(b,j,s)],c,m)
    if 'L' not in omit: poly([(a,i,s),(a,i,t),(a,j,t),(a,j,s)],c,m)
    if 'R' not in omit: poly([(b,i,t),(b,i,s),(b,j,s),(b,j,t)],c,m)
    if 'T' not in omit: poly([(a,j,t),(b,j,t),(b,j,s),(a,j,s)],c,m)
    if 'U' not in omit: poly([(a,i,s),(b,i,s),(b,i,t),(a,i,t)],c,m)


def tube(p,q,r,c=INK,m=CAST,n=5,r2=None):
    """Rod with arbitrary axis; open ends are embedded in surrounding trim."""
    axis=np.subtract(q,p)
    axis=axis/np.linalg.norm(axis)
    ref=[1,0,0] if abs(axis[0])<.9 else [0,0,1]
    u=np.cross(axis,ref)
    u=u/np.linalg.norm(u)
    v=np.cross(axis,u)
    ring=[cos(i*TAU/n)*u+sin(i*TAU/n)*v for i in range(n)]
    base=[tuple(p+r*t) for t in ring]
    top=[tuple(q+(r if r2 is None else r2)*t) for t in ring]
    for i in range(n):
        poly([base[i-1],base[i],top[i],top[i-1]],c,m)


def disk(x,y,z,r,c,m=CAST,n=48):
    for i in range(n):
        a,b=i*TAU/n,(i+1)*TAU/n
        poly([(x,y,z),(x+r*cos(a),y+r*sin(a),z),(x+r*cos(b),y+r*sin(b),z)],
             c,m,[(.5,.5),(.5+.5*cos(a),.5-.5*sin(a)),(.5+.5*cos(b),.5-.5*sin(b))])


def ring(x,y,z,r,t,d,c,m=CAST,n=32,start=0,end=TAU,flat=False):
    """Moulded circular surround with front annulus and extruded deep return."""
    for i in range(n):
        a=(end-start)*i/n+start
        b=(end-start)*(i+1)/n+start
        def pt(h,q,l=0.):return (x+q*cos(h),y+q*sin(h),z+l)
        poly([pt(a,r),pt(a,r+t),pt(b,r+t),pt(b,r)],c,m)
        if flat or not d: continue
        poly([pt(a,r+t,-d),pt(b,r+t,-d),pt(b,r+t),pt(a,r+t)],c,m)
        poly([pt(a,r),pt(b,r),pt(b,r,-d),pt(a,r,-d)],c,m)


def lathe(x,z,profile,n=12,cap=True,base=False):
    """Faceted radial generatrix. Parameters are inradii, starting at the bottom."""
    def point(i,y,r):
        a=(i-.5)*TAU/n
        radius=r/cos(pi/n)
        return (x+radius*sin(a),y,z+radius*cos(a))
    for j in range(1,len(profile)):
        y0,r0=profile[j-1][:2]
        y1,r1,c,m=profile[j]
        for i in range(n):
            pts = [point(i,y0,r0),point(i+1,y0,r0),point(i+1,y1,r1)]
            if r1>0: pts.append(point(i,y1,r1))
            poly(pts,c,m)
    for j,enabled in ((0,base),(-1,cap)):
        y,r=profile[j][:2]
        if enabled and r>0:
            poly([point(i,y,r) for i in range(n)],*profile[j or 1][2:],reverse=j==0)


def collar(x,z,y,r,h,c,m=CAST,n=12):
    lathe(x,z,[(y-h/2,r),(y+h/2,r,c,m)],n,True,True)


def finial(x,y,z,s=1):
    lathe(x,z,[(y,s*.12),(y+s*.38,s*.18,BRONZE,GOLD),
       (y+s*.59,s*.22,GILT,GOLD),(y+s*.79,s*.12,GILT,GOLD),
       (y+s*1.13,s*.065,INK,CAST),(y+s*1.42,s*.14,GILT,GOLD),(y+s*2.,0,GILT,GOLD)],8)


def hip(x,z,y,w,d,rise,tw,td,c=SNOW,m=SLATE):
    def corners(h,a,b):return [(x+sx*a/2,y+h,z+sz*b/2) for sx,sz in ((-1,1),(1,1),(1,-1),(-1,-1))]
    p,q=corners(0,w,d),corners(rise,tw,td)
    for i in range(4):poly([p[i-1],p[i],q[i],q[i-1]],c,m)
    poly(q,c,m)
    poly(p,DARK,reverse=True)
    return p,q


# Windows. Glass geometry follows its crown; no alpha cutouts.
def lancet(x,y,z,w,h,detail=True,variant=None):
    r=w*.5
    shoulder=y+h-r
    if variant is None:
        tint=int(abs(tx+x)*7+abs(tz+z)*3+y*11)%11
        variant=1 if tint<6 else (2 if tint<10 else 3)
    def glass(x1,y1): return ((variant+.012+.976*(x1-x+r)/w)*.25,1-(y1-y)/h)
    outline=[(x-r,y),(x+r,y)]+[(x+r*cos(i*pi/8),shoulder+r*sin(i*pi/8)) for i in range(9)]
    poly([(a,b,z+.045) for a,b in outline],SNOW,RUBY,[glass(a,b) for a,b in outline])
    if FAR:return
    for s in (-1,1):
        box(x+s*(r+.04),y+(h-r)*.5,z+.065,.125,h-r,.20,MUTE,omit='BTU')
    ring(x,shoulder,z+.165,r-.02,.13,.16,MUTE,n=8,end=pi)
    box(x,y-.045,z+.076,w+.47,.13,.38,PARCH,omit='B')
    box(x,y-.145,z+.05,w+.26,.09,.24,BAND,omit='BT')
    if not detail: return
    box(x,y+(h-r)*.5,z+.1,.049,h-r,.07,INK,omit='BTU')
    # Paired gothic hoods rising to a pointed apex above every main sash.
    for s in (-1,1):
        a=(x+s*(r+.11),shoulder,z+.19)
        b=(x+s*r*.74,shoulder+.45*w,z+.19)
        top=(x,y+h+.32*w,z+.19)
        tube(a,b,.078,PARCH,n=4)
        tube(b,top,.078,PARCH,n=4)
        box(a[0],shoulder-.025,z+.105,.23,.095,.29,PARCH,omit='B')
    box(x,y+h+w*.27,z+.13,.12,.21,.19,GILT,GOLD,omit='B')


def balustrade(x0,z0,x1,z1,y,s=1.,slim=False):
    w=hypot(x1-x0,z1-z0)
    n=max(1,round(w/(s*(.5 if not slim else .37))))
    tube((x0,y,z0),(x1,y,z1),.135*s,BAND,n=4)
    tube((x0,y+.87*s,z0),(x1,y+.87*s,z1),.115*s,PARCH,n=4)
    if FAR:return
    for i in range(n):
        a=float(i+.5)/n
        x,z=x0+a*(x1-x0),z0+a*(z1-z0)
        if slim:
            box(x,y+.43*s,z,.052*s,.87*s,.052*s,STEEL,omit='TU')
            if i%2==0: collar(x,z,y+.52*s,.065*s,.16*s,GILT,GOLD,4)
        else:
            lathe(x,z,[(y,.096*s),(y+.26*s,.063*s,MUTE,CAST),
                (y+.48*s,.135*s,PARCH,CAST),(y+.78*s,.065*s,PARCH,CAST)],5,False)


def vase(x,y,z,s=1.):
    lathe(x,z,[(y,.22*s),(y+s*.12,.26*s,PARCH,CAST),
        (y+s*.28,.14*s,MUTE,CAST),(y+s*.54,.31*s,LIGHT,CAST),
        (y+s*.74,.29*s,PARCH,CAST),(y+s*.86,.23*s,UMBER,CAST),
        (y+s*.92,.28*s,GILT,GOLD),(y+s*1.05,.09*s,PARCH,CAST),
        (y+s*1.2,.075*s,GILT,GOLD)],8)


def arcade(x,y,z,r,d,top,c=PARCH,rear=False):
    """Spandrel and soffit, open under the arch."""
    n=6 if FAR else 14
    for i in range(n):
        a=pi*i/n; b=pi*(i+1)/n
        u,v=x+r*cos(a),y+r*sin(a)
        j,k=x+r*cos(b),y+r*sin(b)
        poly([(j,k,z),(u,v,z),(u,top,z),(j,top,z)],c)
        poly([(j,k,z-d),(u,v,z-d),(u,v,z),(j,k,z)],MUTE)
        if rear:poly([(u,v,z-d),(j,k,z-d),(j,top,z-d),(u,top,z-d)],c)
    if not FAR:
        ring(x,y,z+.09,r-.04,.145,.11,LIGHT,n=n,end=pi)
        box(x,y+r+.09,z+.046,.22,.29,.18,GILT,GOLD,omit='B')


def blind(x,y,z,w,h,deep):
    """Recessed ornamental arcades under the gateway statuary."""
    if FAR:return
    r=w/2
    shoulder=y+h-r
    outline=[(x-r,y,z+.035),(x+r,y,z+.035)]+[(x+r*cos(i*pi/8),shoulder+r*sin(i*pi/8),z+.035) for i in range(9)]
    poly(outline,deep)
    ring(x,shoulder,z+.094,r,.072,.064,MUTE,n=8,end=pi)
    for s in (-1,1):
        box(x+s*(r+.036),y+(h-r)/2,z+.05,.072,h-r,.097,MUTE,omit='BTU')


def winged_guard(x,y,z,s):
    """Original crouching winged rainwater spout, looking away from the door."""
    box(x,y+.075,z,.68,.15,.68,INK)
    lathe(x,z,[(y+.14,.19),(y+.38,.26,STEEL,CAST),
        (y+.67,.15,INK,CAST),(y+.88,.14,STEEL,CAST)],7)
    tube((x,y+.76,z),(x+s*.14,y+.75,z+.4),.155,STEEL,n=6,r2=.065)
    for t in (-1,1):
        tube((x+t*.09,y+.82,z),(x+t*.15,y+1.04,z-.05),.065,INK,n=5,r2=.01)
        tube((x+t*.14,y+.46,z),(x+t*.18,y+.19,z+.24),.078,STEEL,n=6)
        a=(x+t*.11,y+.54,z)
        b=(x+t*.57,y+1.13,z-.13)
        c=(x+t*.98,y+.89,z-.24)
        d=(x+t*.56,y+.78,z-.11)
        e=(x+t*.44,y+.46,z-.26)
        for p,q in ((b,c),(c,d),(d,e)):
            poly([a,p,q],INK)
            poly([q,p,a],STEEL)
        tube(a,b,.052,STEEL,n=4)
        tube(b,c,.036,STEEL,n=4)


def rose_medallion(x,y,z,r):
    if FAR:return
    disk(x,y,z,r,UMBER,n=24)
    ring(x,y,z+.063,r,.082,.12,PARCH,n=28)
    # Layered spiral petals modeled as relief rather than a painted plane.
    for k in range(3):
        n=(7,5,4)[k]
        for i in range(n):
            a=i*TAU/n+.47*k
            def pt(u,v,w):return (x+r*u*cos(a+v),y+r*u*sin(a+v),z+.074*k+w)
            a0=pt(.09,0,.03)
            prev=None
            for j in range(7):
                amt=j/6
                p=pt((.73+.19*sin(amt*pi))*(1-.26*k),TAU*(amt-.47)*1.12/n,.052+.06*amt)
                if prev is not None:
                    poly([a0,prev,p],(PARCH,LIGHT,GILT)[k])
                prev=p
    disk(x,y,z+.26,.12*r,GILT,GOLD,12)


def entrance():
    """Double-panelled door, floral relief, portico and bowed roof loggia."""
    # Steps end at +18.4, no backing geometry behind the closed doors.
    for i in range(6):
        w=10.6-.35*i
        end=18.4-.48*i
        box(0,.09+.18*i,(end+10.72)/2,w,.18,end-10.72,MUTE if i<5 else PARCH,omit='BU')
        if not FAR:
            box(0,.155+.18*i,end,w+.04,.058,.07,PARCH,omit='B')
    if not FAR:
        for s in (-1,1):
            box(s*2.76,1.088,13.42,.12,.01,4.99,UMBER)
            box(s*2.64,1.089,13.42,.04,.01,4.99,BRONZE,GOLD)
    box(0,4.18,1,12.4,8.36,20,SNOW,BRICK)
    box(0,4.99,0,12,9.98,16.3,'c2a5a0',BRICK)
    # Central face and door surround.
    box(0,3.11,11.04,4.8,4.18,.20,DARK,omit='B')
    box(0,5.25,11.18,5.4,.25,.51,PARCH,omit='B')
    poly([(-2.46,5.36,11.06),(2.46,5.36,11.06),(1.59,6.42,11.06),(0,7.2,11.06),(-1.59,6.42,11.06)],BAND)
    if not FAR:
        rose_medallion(0,6.17,11.12,.77)
    for s in (-1,1):
        x=s*1.064
        box(x,3.105,11.18,2.096,4.05,.21,'692e2d',omit='B')
        box(s*2.33,3.11,11.24,.33,4.15,.48,MUTE,omit='B')
        box(s*2.33,5.04,11.28,.54,.24,.65,LIGHT,omit='B')
        for a,b in [((0,7.28),(1.6,6.51)),((1.6,6.51),(2.55,5.28))]:
            tube((s*a[0],a[1],11.18),(s*b[0],b[1],11.18),.16,PARCH,n=6)
        if FAR:continue
        # Recessed walnut panels, decorative locks and ring pulls.
        for yy,h in ((1.79,1.01),(3.21,1.51),(4.56,.72)):
            for xx in (x-.46,x+.46):
                box(xx,yy,11.307,.814,h,.061,BRONZE,omit='B')
                box(xx,yy,11.349,.725,h-.084,.04,DARK,omit='B')
                box(xx,yy,11.375,.604,h-.194,.038,'814033',omit='B')
        for yy in (1.41,4.9):
            box(s*1.76,yy,11.413,.67,.09,.06,STEEL,omit='B')
            for h in (1.49,1.8,2.045):disk(s*h,yy,11.448,.029,GILT,GOLD,6)
        box(s*.214,2.96,11.414,.21,.65,.066,BRONZE,GOLD,omit='B')
        disk(s*.214,3.11,11.46,.12,GILT,GOLD,12)
        ring(s*.214,2.963,11.56,.114,.044,.094,GILT,GOLD,16)
        box(s*.065,3.1,11.37,.05,4.07,.12,MUTE,omit='B')
        for j in range(7):
            a=j*.125
            xx=.99+.9*a
            yy=5.5+.65*sin(pi*a)
            tube((s*xx,yy,11.21),(s*(xx+.16),yy+.12,11.21),.055,GILT,GOLD,n=5,r2=.013)
        for off in (-1,1):
            tube((s*.91,5.51,11.18),(s*1.64,5.86+off*.29,11.18),.11,MUTE,n=5,r2=.015)
    # Freestanding front columns and their two cross-vaults.
    arcade(0,4.88,14.85,3.03,.52,8.21,PARCH,True)
    box(0,8.28,12.96,7.1,.19,4.27,BAND)
    box(0,8.425,12.96,7.36,.14,4.38,LIGHT)
    box(0,8.85,14.925,6.95,.74,.22,UMBER)
    box(0,9.3,14.94,7.1,.19,.37,PARCH)
    for i in range(-5,6):
        blind(i*.54,8.52,15.05,.36,.59,DARK)
    for s in (-1,1):
        x=s*3.34
        lathe(x,14.62,[(1.08,.48),(1.39,.48,MUTE,CAST),(1.5,.38,LIGHT,CAST),
             (1.68,.32,PARCH,CAST),(4.36,.27,PARCH,CAST),(4.43,.36,MUTE,CAST),
             (4.59,.32,PARCH,CAST),(4.79,.44,LIGHT,CAST),(4.95,.44,MUTE,CAST)],12,True,True)
        box(x,6.54,14.59,.62,3.34,.52,PARCH)
        box(x,8.82,14.77,.61,1.13,.60,PARCH)
        if not FAR:
            for y in (1.64,4.26,4.74,7.98,8.57,9.28):collar(x,14.72 if y>5 else 14.62,y,.41,.078,GILT,GOLD)
            vase(x,9.38,14.77,1.12)
        frame(x,0,12.61,s*pi*.5)
        arcade(0,5.07,.26,1.72,.51,8.21,PARCH,True)
        box(0,7.5,0,3.54,1.4,.48,PARCH)
        balustrade(-1.75,.15,1.76,.15,8.51,.95)
        frame()
        # Deep masonry cheeks with narrow blind arcades and corner lanterns.
        xx=s*4.97
        box(xx,4.15,12.29,2.58,8.3,3.24,SNOW,BRICK)
        for y,h,c in ((.53,1.06,DARK),(1.13,.21,MUTE),(4.13,.21,PARCH),(7.95,.18,MUTE),(8.37,.24,LIGHT)):
            box(xx,y,12.34,2.74,h,3.4,c)
        for a in (0,s*pi/2):
            frame(xx+(1.29*s if a else 0),0,12.36 if a else 13.91,a)
            for dx in (-.8,0,.8):
                blind(dx,1.4,0,.64,2.44,'72333b')
                blind(dx,4.49,0,.64,3.08,'823b40')
            frame()
        if not FAR:
            winged_guard(xx,8.5,13.55,s)
            box(xx,3.77,14.12,.4,.16,.79,INK)
            lathe(xx,14.49,[(2.61,.035),(2.79,.24,INK,CAST),(3.42,.31,SNOW,LAMP),
                (3.49,.36,INK,CAST),(3.72,.05,INK,CAST)],6)
            for i in range(6):
                a=(i+.5)*TAU/6
                tube((xx+.28*cos(a),2.75,14.49+.28*sin(a)),(xx+.36*cos(a),3.44,14.49+.36*sin(a)),.027,INK,n=4)
    # Upper balcony back wall & trefoil group of very tall arched windows.
    box(0,11.94,4.34,8.8,7.15,9.66,'bd9281',BRICK)
    for x in (-2.55,0,2.55):lancet(x,8.99,9.17,1.52,4.87,variant=0)
    for s in (-1,1):box(4.26*s,11.93,10.05,.28,7.03,2.04,UMBER)
    # Chord-based bow: three real open archways, coping and vase railings.
    arc=[(-4.4,11.04),(-1.625,12.6),(1.625,12.6),(4.4,11.04)]
    for p,q in zip(arc,arc[1:]):
        x,z=p
        xx,zz=q
        w=hypot(xx-x,zz-z)
        a=-atan2(zz-z,xx-x)
        frame((x+xx)/2,0,(z+zz)/2,a)
        arcade(0,13.21,0,1.22,.38,15.64,'b45e51',True)
        for s in (-1,1):
            box((w/2+1.22)*s/2,12.05,-.199,w/2-1.22,7.18,.398,'b45e51')
            box(s*1.29,13.12,-.13,.28,.16,.64,PARCH)
        box(0,15.71,-.18,w+.084,.22,.8,PARCH)
        balustrade(-w/2,.065,w/2,.065,15.83)
        frame()
    for x,z in arc:
        box(x,12.09,z,.27,7.18,.27,MUTE)
        box(x,16.18,z,.28,1.04,.28,PARCH)
        if not FAR:vase(x,16.67,z,.6)
    poly([(-4.4,15.62,6.26)]+[(x,15.62,z) for x,z in arc]+[(4.4,15.62,6.26)],'9e8791',STONE)
    poly([(-4.4,8.515,6.26)]+[(x,8.515,z) for x,z in arc]+[(4.4,8.515,6.26)],MUTE)
    for s in (-1,1):
        box(s*4.24,15.61,8.76,.41,.31,4.66,PARCH)
        balustrade(s*4.25,6.44,s*4.25,11.04,15.8)
    for s in (-1,1):
        x=s*5.48
        box(x,11.63,9.1,1.7,6.37,3.88,SNOW,BRICK)
        box(x,14.92,9.1,1.9,.3,4.07,PARCH)
        blind(x,9.06,11.04,1.0,4.95,UMBER)
        if not FAR:winged_guard(x,15.1,10.5,s)


def courses(x,z,w,d,y0=0):
    for y,h,over,c,m in (
        (.54,1.08,.21,'9a8995',STONE),(1.14,.18,.31,MUTE,CAST),
        (4.78,.20,.24,BAND,CAST),(4.96,.12,.29,PARCH,CAST),
        (8.92,.25,.22,BAND,CAST),(9.09,.105,.27,PARCH,CAST),
        (12.96,.19,.18,MUTE,CAST),(13.23,.27,.4,UMBER,CAST),
        (13.47,.22,.53,PARCH,CAST),(13.65,.17,.58,INK,CAST)):
        if FAR and y in (4.78,8.92,12.96,13.23): continue
        box(x,y+y0,z,w+over,h,d+over,c,m)


def buttress(x,z,h=13.3):
    box(x,h*.5,z,.53,h,.43,UMBER)
    if FAR:return
    box(x,h*.5,z+.17,.37,h,.18,MUTE,omit='B')
    for y,w,depth in ((.67,.81,.79),(1.4,.66,.63),(4.97,.71,.64),(9.07,.69,.62),(h-.19,.78,.8)):
        box(x,y,z,w,1.34 if y==.67 else .26,depth,PARCH if y>.9 else DARK,omit='B')


def chimney(x,z,h):
    box(x,h-2.5,z,1.36,5,1.07,SNOW,BRICK)
    for y,w,c in ((h-.63,1.53,MUTE),(h-.19,1.71,BAND),(h+.03,1.78,LIGHT)):
        box(x,y,z,w,.19,w*.8,c)
    if not FAR:
        for dx in (-.38,.38):
            collar(x+dx,z,h+.4,.195,.63,UMBER,n=8)
            collar(x+dx,z,h+.67,.25,.15,LIGHT,n=8)
            collar(x+dx,z,h+.749,.154,.019,INK,n=8)


def dormer(x,y,z):
    box(x,y,z-.66,1.34,1.59,1.46,UMBER)
    poly([(x-.69,y+.76,z+.087),(x+.69,y+.76,z+.087),(x,y+1.53,z+.087)],RED)
    hip(x,z-.75,y+.75,1.77,1.96,.94,.072,1.96,'a3a1b9',SLATE)
    if not FAR:
        for s in (-1,1):
            tube((x,y+1.68,z+.27),(x+s*.9,y+.78,z+.27),.084,PARCH,n=4)
        disk(x,y+.34,z+.106,.44,SNOW,ROSE,20)
        ring(x,y+.34,z+.17,.44,.07,.11,GILT,GOLD,16)
        box(x,y-.32,z,.98,.1,.42,PARCH)


def dome(x,z,r,y,n=10):
    lathe(x,z,[(y,r+.18),(y+.12*r,r+.21,INK,CAST),
        (y+.44*r,r*.93,'cabac6',SLATE),(y+.75*r,r*.69,'f5e5eb',SLATE),
        (y+.95*r,r*.31,SNOW,SLATE),(y+1.03*r,r*.21,BRONZE,GOLD),
        (y+1.49*r,r*.21,UMBER,CAST),(y+1.53*r,r*.26,PARCH,CAST),
        (y+1.91*r,.04,RED,CAST)],n,True,True)
    if not FAR:
        for k in range(n):
            a=TAU*(k-.5)/n
            def point(h,r1):return (x+r1*cos(a)/cos(pi/n),y+r*h,z+r1*sin(a)/cos(pi/n))
            pts=[point(.12,r+.21),point(.44,.93*r),point(.75,.69*r),point(.95,.31*r)]
            for u,v in zip(pts,pts[1:]):tube(u,v,.047,BRONZE,GOLD,4)
        finial(x,y+1.86*r,z,.55)


def turret(x,z,r,top):
    n=10
    lathe(x,z,[(0,r),(top,r,SNOW,BRICK)],n)
    for y,h,offset,c in ((.5,1.,.16,DARK),(1.08,.16,.23,MUTE),(4.93,.2,.17,PARCH),
                  (9.04,.19,.17,PARCH),(13.3,.16,.16,MUTE),(13.51,.24,.25,PARCH),
                  (top-.49,.4,.12,UMBER),(top-.2,.18,.17,PARCH),(top,.18,.23,INK)):
        if y<top+.1:collar(x,z,y,r+offset,h,c,n=n)
    for i in range(n):
        a=i*TAU/n
        if (x>0 and sin(a)<-.34 and cos(a)>.1) or (x<0 and sin(a)>.34 and cos(a)>.1):continue
        if z>0 and cos(a)<-.1:continue
        if z<0 and cos(a)>.1:continue
        frame(x,0,z,a)
        for y in [1.62,5.58,9.62,13.98]:
            if i%2 and y<10:continue
            if y+2.84<top:lancet(0,y,r,1.02,2.57,False)
        if not FAR:
            box(-r*np.tan(pi/n),top*.5,r,.141,top,.15,MUTE)
        frame()
    dome(x,z,r,top,n)


def corner(x,z):
    w=7.42; d=9.14
    box(x,9.28,z,w,18.56,d,SNOW,BRICK)
    courses(x,z,w,d)
    for y,h,pad,c in ((14.01,.18,.22,MUTE),(17.85,.27,.23,UMBER),(18.14,.27,.36,PARCH),
                       (18.37,.19,.52,BAND),(18.53,.19,.68,LIGHT)):
        box(x,y,z,w+pad,h,d+pad,c)
    for i in range(4):
        if i==3 and x>0 or i==1 and x<0:continue
        a=i*pi/2
        depth=(d if not i%2 else w)*.5
        half=(w if not i%2 else d)*.5
        frame(x,0,z,a)
        for s in (-1,1):
            if i!=2:
                for y in (1.64,5.55,9.62):lancet(s*1.54,y,depth,1.19,2.62)
                if i%2:
                    lancet(s*3.13,5.58,depth,1.03,2.54,False)
            if not FAR:
                # Bonded corner quoins, staggered blocks over dark corner strips.
                box(s*(half-.24),9.5,depth,.56,17.9,.34,UMBER)
                for j in range(21):
                    xx=.31 if j%2 else .22
                    box(s*(half-xx+.045),1.58+.78*j,depth+.116,2*xx+.17,.57,.18,MUTE,omit='B')
        for k in (-1,0,1):
            lancet(k*1.73,14.39,depth,1.14,2.64,False)
        if not FAR:
            for k in range(-4,5):
                box(k*.725,17.72,depth+.116,.21,.35,.33,MUTE,omit='B')
        frame()
    # Flared eaves with a slender upper pyramid.
    a,b=hip(x,z,18.62,w+.99,d+.99,1.10,w-.68,d-.68,SNOW,SLATE)
    c,e=hip(x,z,19.72,w-.68,d-.68,6.42,.24,.32,SNOW,SLATE)
    if not FAR:
        for p,q,t in zip(a,b,e):
            tube(p,q,.075,INK,n=5)
            tube(q,t,.079,BRONZE,GOLD,n=5)
        dormer(x,19.88,z+d*.5-.11)
    finial(x,26.13,z,1.29)


def wings():
    # Three inhabited storeys, cornices, mansard tile bands and a roof walk.
    box(0,6.78,.6,41.76,13.56,14.,SNOW,BRICK)
    courses(0,.6,41.76,14.)
    hip(0,.6,13.74,42.86,14.96,3.02,39.1,10.72)
    hip(0,.6,16.76,39.16,10.78,.74,37.88,9.77,'cbbacc')
    box(0,17.52,.6,37.95,.16,9.84,'807181',STONE)
    if not FAR:
        for sign in (-1,1):
            box(0,17.616,.6+sign*4.57,37.72,.031,.19,BAND)
            box(0,17.618,.6+sign*4.37,37.72,.034,.045,BRONZE,GOLD)
            for x in (6.3,12.2,17.6):
                box(sign*x,17.616,.6,.145,.033,8.85,INK)
                box(sign*(x+.108),17.617,.6,.041,.034,8.85,BRONZE,GOLD)
    for s in (-1,1):
        # Angled roof crest and snow guard.
        box(0,16.786,.6+s*5.37,39.14,.12,.16,BAND)
        if not FAR:
            balustrade(-17.93,.6+s*4.85,-6.2,.6+s*4.85,17.63,.96,True)
            balustrade(6.2,.6+s*4.85,17.93,.6+s*4.85,17.63,.96,True)
        corner(s*22.96,5.12)
        turret(s*22.18,-6.32,3.34,16.21)
        turret(s*13.12,7.27,2.31,17.29)
        chimney(s*8.49,-2.15,20.76)
        chimney(s*17.74,-3.09,19.57)
        for side in (-1,1):
            a=pi if side<0 else 0
            frame(0,0,0,a)
            depth=6.4 if side<0 else 7.6
            for x in ([8.44,17.21] if side>0 else [8.18,12.43,16.68]):
                for y in (1.62,5.57,9.64):lancet(s*x,y,depth,1.34,2.58)
                dormer(s*x,14.98,depth-.03)
            for x in ([6.11,10.51,15.8,19.04] if side>0 else [5.96,10.21,14.62,18.86]):
                buttress(s*x,depth)
            frame()
        frame(s*20.88,0,-1.8,s*pi/2)
        # Side gallery between the corner masses.
        box(0,6.7,.8,5.,13.4,2.1,SNOW,BRICK)
        courses(0,.8,5.,2.1)
        hip(0,.8,13.74,5.72,2.87,1.9,4.27,.22)
        for k in (-1,1):
            for y in (1.65,5.58,9.67):lancet(1.08*k,y,1.85,1.1,2.49,False)
        frame()


def west_front():
    """Lakeward rear projection: gabled chapel-like centre, not a blank back."""
    frame(0,0,0,pi)
    box(0,7.43,7.41,11.86,14.86,3.9,SNOW,BRICK)
    courses(0,7.41,11.86,3.9)
    for s in (-1,1):
        for i in (1,2):
            x=s*(1.94 if i==1 else 4.26)
            for y in (1.65,5.6): lancet(x,y,9.36,1.16,2.54)
        buttress(5.66*s,9.37,14.87)
        lancet(s*4.36,9.93,9.36,1.11,2.51)
        for k in range(3):
            box(5.65*s,14.9+k*.27,9.38,.79-k*.14,.27,.75-k*.14,PARCH)
        finial(5.65*s,15.52,9.38,.74)
    poly([(-5.93,14.86,9.36),(5.93,14.86,9.36),(0,20.81,9.36)],SNOW,BRICK)
    hip(0,7.33,14.73,12.86,4.91,6.42,.065,4.91)
    for s in (-1,1):
        tube((6.46*s,14.69,9.8),(0,21.2,9.8),.192,PARCH,n=5)
        tube((5.79*s,14.62,9.51),(0,20.46,9.51),.12,BAND,n=4)
    disk(0,13.14,9.89,2.68,SNOW,ROSE,40)
    ring(0,13.14,9.97,2.65,.28,.64,INK,n=40)
    if not FAR:
        ring(0,13.14,10,2.72,.095,.14,GILT,GOLD,40)
        ring(0,13.14,9.78,2.92,.22,.46,PARCH,n=40)
        ring(0,17.98,9.54,.48,.11,.27,PARCH,n=16)
        disk(0,17.98,9.52,.48,SNOW,ROSE,18)
        finial(0,21.,9.36,.81)
    frame()


def clock_face(z,y):
    # Two planar clocks share this local radius, without scaling relief depth.
    f=.83
    def disk(x,h,d,r,*args,**kwargs):
        globals()['disk'](x*f,y+(h-y)*f,d,r*f,*args,**kwargs)
    def ring(x,h,d,r,t,*args,**kwargs):
        globals()['ring'](x*f,y+(h-y)*f,d,r*f,t*f,*args,**kwargs)
    def poly(pts,c):
        globals()['poly']([(x*f,y+(h-y)*f,d) for x,h,d in pts],c)
    # Ivory and gold Roman dial, separate bevelled hands at 10:10.
    if not FAR:
        disk(0,y,z-.13,3.45,DARK,n=56)
        ring(0,y,z+.02,3.04,.44,1.55,BAND,n=56)
        ring(0,y,z+.074,3.12,.09,.055,GILT,GOLD,56)
        ring(0,y,z+.057,3.34,.128,.09,PARCH,CAST,56)
        for i in range(12):
            a=i*pi/6
            disk(3.236*sin(a),y+3.236*cos(a),z+.1,.062,GILT,GOLD,8)
    else:
        ring(0,y,z+.02,3.04,.44,1.55,BAND,n=20)
    disk(0,y,z+.026,3.067,SNOW,CLOCK,56 if not FAR else 24)
    for i,(angle,length) in enumerate(((-55,1.79),(60,2.62))):
        a=radians(angle)
        def p(u,v):return (v*sin(a)+u*cos(a),y+v*cos(a)-u*sin(a),z+.13+.054*i)
        g=.178-.047*i
        poly([p(-g*.55,-.59),p(g*.55,-.59),p(g*.64,length-.27),p(-g*.64,length-.27)],INK)
        poly([p(0,length-.71),p(g,length-.49),p(0,length),p(-g,length-.49)],INK)
        q=p(0,-.49)
        disk(*q,.17,INK,n=12)
    disk(0,y,z+.228,.24,INK,n=24)
    disk(0,y,z+.24,.17,GILT,GOLD,n=16)


def campanile():
    z=-.32
    r=4.73
    n=12
    lathe(0,z,[(17.47,r),(34.62,r,SNOW,BRICK)],n)
    for y,h,rad,c in ((17.88,.54,4.96,DARK),(18.16,.17,5.04,MUTE),
                     (23.38,.13,4.87,UMBER),(24.27,.22,4.91,PARCH),(24.49,.16,5.,BAND),
                     (33.32,.24,4.89,MUTE),(33.56,.16,4.97,BAND),(33.83,.34,5.08,PARCH),
                     (34.14,.31,5.14,DARK),(34.41,.29,5.3,INK)):
        if FAR and y in (17.88,23.38,24.27,33.32,33.56,34.14):continue
        collar(0,z,y,rad,h,c,n=n)
    for i in range(n):
        a=TAU*i/n
        frame(0,0,z,a)
        if i in [0,6]:clock_face(r+.14,28.92)
        elif i not in [1,5,7,11]:lancet(0,27.94,r,.79,2.11,False,1)
        if not FAR:
            if i%2==1:lancet(0,19.83,r,.72,2.2,False,1)
            else:blind(0,19.32,r,1.35,3.34,'8d3942')
            box(-r*np.tan(pi/n),21.12,r,.29,5.98,.29,MUTE)
            if i not in [0,1,6,7]:
                box(-r*np.tan(pi/n),28.91,r,.24,8.69,.21,UMBER)
                box(-r*np.tan(pi/n),28.91,r+.106,.096,8.5,.096,MUTE)
            for x in (-.83,0,.83):
                box(x,33.17,r+.102,.25,.42,.312,MUTE,omit='B')
        frame()
    profile=[(34.54,5.52),(35.49,4.54,SNOW,SLATE),(43.97,.16,SNOW,SLATE)]
    lathe(0,z,profile,n,True,True)
    if not FAR:
        for i in range(n):
            a=(i+.5)*TAU/n
            def point(y,r):return (r*cos(a)/cos(pi/n),y,z+r*sin(a)/cos(pi/n))
            p,q,t=[point(*p[:2]) for p in profile]
            tube(p,q,.063,INK,n=4)
            tube(q,t,.063,BRONZE,GOLD,n=4)
    finial(0,43.89,z,1.34)


def encode(path):
    primitives=[]
    def acc(view,typ,dtype,count,off=0,**kwargs):
        accessors.append(dict(bufferView=view,byteOffset=off,componentType=dtype,
                              type=typ,count=count,**kwargs))
        return len(accessors)-1
    triangles = verts = 0
    for mat,(v,i,_) in parts.items():
        vertices=np.array(v,dtype='float32')
        p=vertices[:,:3]
        lo,hi=p.min(axis=0),p.max(axis=0)
        assert np.isfinite(vertices).all()
        packed=np.zeros((len(v),36),dtype='uint8')
        packed[:,:32]=np.ascontiguousarray(vertices[:,:8],dtype='<f4').view('uint8').reshape(-1,32)
        packed[:,32:36]=vertices[:,8:]
        row=block(packed.tobytes(),34962)
        views[row]['byteStride']=36
        attrs=dict(POSITION=acc(row,'VEC3',5126,len(v),min=lo.tolist(),max=hi.tolist()),
                   NORMAL=acc(row,'VEC3',5126,len(v),12),
                   TEXCOORD_0=acc(row,'VEC2',5126,len(v),24),
                   COLOR_0=acc(row,'VEC4',5121,len(v),32,normalized=True))
        small=len(v)<65535
        idx=block(np.array(i,dtype='<u2' if small else '<u4').tobytes(),34963)
        prim=dict(attributes=attrs,indices=acc(idx,'SCALAR',5123 if small else 5125,len(i)),material=mat)
        primitives.append(prim)
        verts+=len(v)
        triangles+=len(i)//3
    doc=dict(asset={'version':'2.0','generator':'Gensokyo • Scarlet exterior baker'},
        scenes=[dict(nodes=[0])],scene=0,nodes=[dict(name='ScarletMansion',mesh=0)],
        meshes=[dict(name='ScarletExterior',primitives=primitives)],materials=materials,
        samplers=[dict(magFilter=9729,minFilter=9987,wrapS=10497,wrapT=10497)],
        images=images,textures=textures,accessors=accessors,bufferViews=views,buffers=[dict(byteLength=len(binary))])
    js=json.dumps(doc,separators=(',',':')).encode()
    js+=b' '*(-len(js)%4)
    buf=bytes(binary)+b'\0'*(-len(binary)%4)
    path.write_bytes(struct.pack('<4sIIII',b'glTF',2,28+len(js)+len(buf),len(js),0x4e4f534a)+js+
                     struct.pack('<I4s',len(buf),b'BIN\0')+buf)
    print(path.name, len(primitives),'surfaces,',triangles,'triangles,',verts,'vertices,',path.stat().st_size,'bytes')


if __name__=='__main__':
    for FAR in (False,True):
        if FAR:
            binary.clear(); textures.clear(); images.clear(); views.clear()
            accessors.clear(); parts.clear(); colors.clear(); tiling.clear()
            # Cheap far variant, solid tints (no texture fetch for walls or lights).
            for i,c in enumerate(('9b3939','822331','79666c','ffffff','ffffff','502030','ffffff','af3f4d','ffb45c')):
                m=materials[i]
                pbr=m['pbrMetallicRoughness']
                pbr.pop('baseColorTexture',None)
                m.pop('normalTexture',None)
                m.pop('emissiveTexture',None)
                if i!=CLOCK:
                    pbr['baseColorFactor']=[j/255 for j in rgb(c)]+[1.]
                    if 'emissiveFactor' in m:m['emissiveFactor']=[j*.22/255 for j in rgb(c)]
                else:
                    pbr['baseColorTexture']=image('Ivory clock far',dial().resize((128,128),Image.Resampling.LANCZOS))
                    m['emissiveTexture']=pbr['baseColorTexture']
        wings()
        west_front()
        entrance()
        campanile()
        encode(OUT / ('scarlet_mansion_far.glb' if FAR else 'scarlet_mansion.glb'))
