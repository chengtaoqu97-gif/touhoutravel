#!/usr/bin/env python3
"""Scarlet Devil Mansion gardens, original geometry and procedural surfaces.
Plan: Strange and Bright Nature Deity, ch. 7 p. 13 (axial garden, four cut parterres,
fountain); Oriental Sacred Place, ch. 15 p. 11 (clipped hedge arch). Open external
estate entrance; front perimeter from ZUN’s 東方幻存神籤 p149. Lateral/rear joins and dimensions are inferred.
Centered on scarlet_mansion.glb, Y=0 grade, +Z exterior front. No gameplay.
"""
from math import sin, cos, pi, atan2, hypot, sqrt
from pathlib import Path
from random import Random
import numpy as np
from PIL import Image
import bake_scarlet_mansion as m

OUT=Path(__file__).resolve().parent/'godot/architecture/scarlet'
OUT.mkdir(exist_ok=True,parents=True)
FAR=False
R=Random()
TAU=2*pi
AXIS=32.6
LAWN,WALK,PLINTH,LEAF,BLOOM,IRON,WATER,BRICK=range(8)
SUN='ffffe4'
COAL='392f3d'
SALT='c5b19c'
TRIM='99664f'
ASH='544a53'
BRASS='aa8552'
PETAL=('b83b5e','dc4461','f9777a','f38d91','d84e73','f8b8a5')
IVORY=('fff4cb','d2aeb2','f6d6b6','ead8be')
BLUE=('8e799c','9c87b5','6c638c','a89aaa')
FOLIAGE=('325e43','3d6245','416b49','446e46','4c7551','597c4c')
LAWN_PALETTE=('4c6b4d','56764d','678258','657f51','597a4d','516c4b')
PROFILE=[(-38.,-12.2),(-35.2,-15.),(35.2,-15.),(38.,-12.2),
         (38.,47.2),(35.2,50.),(-35.2,50.),(-38.,47.2)]
FRONT=48.85
FENCE_HALF=36.85
GAP=3.6

def procedural(name,color,pitch,kind):
    n=256
    l=np.random.default_rng(111+kind)
    u,v=np.meshgrid(np.arange(n)/n,np.arange(n)/n)
    flake=l.normal(size=(n,n))
    def noise(o):
        image=l.normal(size=(o,o)).astype('float32')
        pad=np.pad(image,1,'wrap')
        return np.asarray(Image.fromarray(pad).resize((n+2*n//o,)*2,Image.Resampling.BICUBIC))[n//o:n//o+n,n//o:n//o+n]
    h=.95+.068*noise(8)+.028*noise(64)+flake*.027
    if kind==0:
        h=.94+.022*noise(8)+.017*noise(64)+flake*.024
        h+=.033*noise(16)
        h+=.057*((u*24+(v*100)%1*.3)%1<.28)*(l.random((n,n))>.6)
    elif kind==1:
        spots=l.random((n,n))
        h+=np.clip(spots-.91,0,.07)*1.6
        h+=np.clip(.12-spots,0,.09)*-1.6
    elif kind in (2,4):
        rows=6 if kind==2 else 12
        cols=6
        v=v*rows
        u=u*cols+(v.astype(int)%2)*.5
        d=np.minimum(.42*np.minimum(u%1,1-u%1),np.minimum(v%1,1-v%1))
        masonry=np.clip((d-.017)/.04,0,1)
        variance=l.normal(size=(rows,cols))[v.astype(int)%rows,u.astype(int)%cols]
        h+=.061*variance-(1-masonry)*.29
    else:
        # Fine leaf flakes on low-poly clipped surfaces.
        for j in range(512):
            x,y=l.random(2)
            a=.28+.68*l.random()
            U=(u-x+.5)%1-.5
            V=(v-y+.5)%1-.5
            ellipse=((U-V*a)*1.9)**2+(V*1.25)**2
            h+=np.exp(-ellipse*(8000+6000*l.random()))*.104
    img=np.round(np.clip(h[:,:,None]*np.array(color),0,255))
    p=m.material(name,img,rough=.91)
    m.tiling[p]=pitch
    return p

def palette():
    # Separate baker; re-use the house's battle-tested glTF encoder but not any assets.
    for x in (m.binary,m.images,m.textures,m.materials,m.accessors,m.views,m.parts,m.colors,m.tiling):
        x.clear()
    for n,c,r,k in [('Lawn', [105,137,92],5.4,0),('Pale gravel',[192,177,156],3.7,1),('Moulded red limestone',[151,129,131],2.6,2),
                     ('Clipped hedge',[83,113,68],2.05,3)]:
        if FAR:
            m.material(n)
        else:
            procedural(n,c,r,k)
    m.material('Petals and pavers',rough=.79)
    m.material('Patinated bronze and iron',rough=.46,metal=.56)
    m.material('Still fountain water',rough=.25,metal=.16)
    if FAR:
        m.material('Gate brick')
    else:
        procedural('Gate brick',[152,65,61],3.84,4)

def floor(points,y,c,mat):
    # bakes indexed convex polygons. Path coordinates listed x/z ccw face upwards.
    x,z=points[0];i,j=points[1];a,b=points[2]
    m.poly([(x,y,z) for x,z in points],c,mat,reverse=((i-x)*(b-z)-(j-z)*(a-x))>0)

def circle(x,z,r,y,c,mat,n=48):
    floor([(x+r*sin(a*TAU/n),z+r*cos(a*TAU/n)) for a in range(n)],y,c,mat)

def strip(x,z,Z,w,y,c,mat):
    floor([(x-w*.5,z),(x+w*.5,z),(x+w*.5,Z),(x-w*.5,Z)],y,c,mat)

def ringtop(x,z,y,r,outer,c,mat,n=48):
    for i in range(n):
        def p(j,k):
            a=j*TAU/n
            return (x+k*sin(a),z+k*cos(a))
        floor([p(i,r),p(i,outer),p(i+1,outer),p(i+1,r)],y,c,mat)

def line(x,z,u,v,y,r,c,mat=BLOOM,n=4):
    m.tube((x,y,z),(u,y,v),r,c,mat,n)

def stone_border(x,z,u,v,spacing=.37,upper=.10):
    if FAR: return
    length=hypot(u-x,v-z)
    if length<.01:return
    n=max(round(length/spacing),1)
    angle=-atan2(v-z,u-x)
    for j in range(n):
        t=(j+.5)/n
        m.frame(x+(u-x)*t,0,z+(v-z)*t,angle)
        m.box(0,upper*.56,0,length*.96/n,upper,.18,R.choice(('a99b8a','ab9f92','bdb199','a39788')),BLOOM,omit='U')
    m.frame()

def deck():
    floor(PROFILE,(.028 if FAR else .012),SUN if not FAR else '58764e',LAWN)
    # Front cross-way leaves uninterrupted ground at the original mansion threshold.
    strip(0,-11.3,19.,13.3,(.08 if FAR else .026),SUN if not FAR else SALT,WALK)
    strip(0,18.42,21.26,67.4,(.08 if FAR else .035),SUN if not FAR else SALT,WALK)
    strip(0,18.42,50.,5.8,(.084 if FAR else .045),SUN if not FAR else SALT,WALK)
    for side in (-1,1):
        strip(side*32.5,-11.3,19.99,2.62,(.085 if FAR else .038),SUN if not FAR else SALT,WALK)
    circle(0,AXIS,7.6,(.087 if FAR else .054),SUN if not FAR else SALT,WALK,48)
    if not FAR:
        for s in (-1,1):
            stone_border(s*2.96,21.34,s*2.96,AXIS-7.02,.5)
            stone_border(s*2.96,AXIS+7.02,s*2.96,50.,.5)
            stone_border(3.05*s,21.34,33.88*s,21.34,.46)
            stone_border(s*32.5-1.37,-10.9,s*32.5-1.37,18.42,.48,.07)
            stone_border(s*32.5+1.37,-10.9,s*32.5+1.37,18.42,.48,.07)
        for s in (-1,1):
            lo,hi= ((-1.171,1.171) if s==-1 else (1.966,4.31))
            for i in range(21):
                a=lo+(hi-lo)*(i+.5)/21.
                m.frame(7.6*cos(a),0,AXIS+7.6*sin(a),-a-pi/2)
                m.box(0,.067,0,.81,.114,.22,R.choice(('ac9f92','bbaf9d','a19789')),BLOOM,omit='U')
            m.frame()
        for zz in (18.65,19.2,20.7,41.,47.5,48.1):
            for dx in (-2.58,-2.3,-1.99,1.99,2.3,2.58):
                m.box(dx,.051,zz,.25,.015,.14,R.choice(('ab9a8a','b3a290','c5b198')),BLOOM,omit='UBFRLT')
        for x in (-4.5,4.5):
            for z in (19.58,20.34):
                m.box(x,.04,z,.61,.023,.58,'ab9988',BLOOM,omit='U')


def fountain():
    n=36 if FAR else 72
    m.lathe(0,AXIS,[(.06,4.08),(.142,4.08,'978885',BLOOM),
                   (.181,3.94,'a89a8e',BLOOM),(.234,3.85,'8e7d7b',PLINTH),
                   (.438,3.85,'b6a3a1',PLINTH),(.503,3.95,'bca69d',BLOOM),
                   (.602,3.95,'b8a59f',BLOOM),(.628,3.89,'ddcab1',BLOOM),
                   (.628,3.59,'cbc1aa',BLOOM),(.565,3.53,'abada3',BLOOM),
                   (.30,3.53,'636476',BLOOM)],n,False,False)
    circle(0,AXIS,3.54,.48,'577f7f',WATER,n)
    if not FAR:
        # Water tiles carry a shallow-to-deep jade gradient, sculpted concentric ripples.
        for r0,r1,tone in ((3.19,3.52,'6b9090'),(2.65,3.2,'638889'),
                            (1.06,2.67,'567e81'),(.46,1.08,'57898c')):
            ringtop(0,AXIS,.484+r0*.00042,r0,r1,tone,WATER,n)
        for i in range(6):
            r=.56+i*.489
            for j in range(3 if i<2 else 5):
                a=R.random()*TAU
                b=a+R.uniform(.08,.5)
                shift=R.uniform(.3,2.65)
                for k in range(12):
                    u=a+(b-a)*k/12
                    v=a+(b-a)*(k+1)/12
                    w=.043*sin((k+.5)*pi/12)
                    P=lambda a,x: (r*cos(a)+x*cos(a)+.08*sin(3*a+shift),AXIS+r*sin(a)+x*sin(a))
                    floor([P(u,-w),P(u,w),P(v,w),P(v,-w)],.488+i*.001,'80b0a7',WATER)
        # Rim joints and bronze scarlet rose drainage accents; no mirror surface dependency.
        for j in range(44):
            a=j*TAU/44
            pts=[(r*sin(a+da),AXIS+r*cos(a+da)) for r,da in
                 ((3.585,-.002),(3.929,-.002),(3.928,.001),(3.585,.001))]
            floor(pts,.6286,'8d7e74',BLOOM)
        for j in range(16):
            a=j*TAU/16
            m.frame(3.87*sin(a),0,AXIS+3.87*cos(a),a)
            m.box(0,.393,.012,.13,.063,.072,BRASS,IRON,omit='B')
            m.frame()
    # Shallow two-stage bowl, internal sculptural support with ruby rose deco.
    m.lathe(0,AXIS,[(.45,1.16),(.57,1.18,'aa9187',BLOOM),(.65,1.01,'d4bca9',BLOOM),
                    (.75,.88,'bfa69a',BLOOM),(.83,.71,'aa998b',BLOOM),
                    (1.26,.30,'b59a89',BLOOM),(1.43,.386,'c8aa96',BLOOM),
                    (1.54,.48,SALT,BLOOM),(1.66,1.19,'b69a91',BLOOM),
                    (1.742,1.20,'d1c0a2',BLOOM),(1.753,.99,'9d8f81',BLOOM),
                    (1.62,.845,'887e7f',BLOOM)],16 if FAR else 24,False)
    circle(0,AXIS,1.1,1.711,'6c9195',WATER,32)
    m.lathe(0,AXIS,[(1.65,.21),(1.89,.174,'967d71',BLOOM),(2.044,.26,BRASS,IRON),
        (2.213,.217,'b9996c',IRON),(2.299,.109,BRASS,IRON),(2.32,.062,'dac493',IRON)],10)
    if not FAR:
        for num in range(8):
            a=TAU*num/8.
            # Frozen glints, separate from bowl geometry, cast no thick glass streams.
            def pos(t,a=a):
                r=.155+t*.76
                y=2.25+.91*t-1.42*t*t
                return (r*cos(a),y,AXIS+r*sin(a))
            for j in range(7):
                p,q=pos(j/7),pos((j+1)/7)
                m.tube(p,q,.012,'a0c9c1' if j%3 else 'cae3d5',WATER,4)
            x,z=1.13*cos(a),AXIS+1.13*sin(a)
            circle(x,z,.052,1.715,'b0d6c9',WATER,8)
        for j in range(12):
            a=j*TAU/12
            def xyz(r,y,s=0):return (r*sin(a+s),y,AXIS+r*cos(a+s))
            m.tube(xyz(.514,.973,-.13),xyz(.523,.984,.15),.027,BRASS,IRON,5)
            m.tube(xyz(.603,.907),xyz(.492,1.02),.036,'a98351',IRON,5,.01)

def foliage_box(x,z,u,v,h,w,thick=True):
    """Trimmed hedge with deliberately crisp horizontal top and organic bevels."""
    if hypot(u-x,v-z)<.05:return
    l=hypot(u-x,v-z)
    angle=-atan2(v-z,u-x)
    # Tapered polygon. Join every two metres to keep subtle volume variation.
    seg=1 if FAR else max(1,round(l/1.65))
    w*=.5
    def section(t,i):
        wave=(-1)**i*.048 if not FAR else 0.
        t+=wave*.4
        return [(t,.035,-w*.78),(t,.12,-w*.97),(t,h*.74+wave,-w),
               (t,h*.94+wave*.51,-w*.74),(t,h+wave*.4,-w*.50),
               (t,h+wave*.4,w*.50),(t,h*.94+wave*.51,w*.74),
               (t,h*.74+wave,w),(t,.12,w*.97),(t,.035,w*.78)]
    m.frame((x+u)/2,0,(z+v)/2,angle)
    Q=section(-l*.5,0)
    byshade=('d2c8b9','d1cbb6','e2dccc','f1e7cc','fcf4d6','f1e7cc','e5dfc5','ded9c3','c6c0b0')
    for i in range(seg):
        P=Q
        Q=section(l*((i+1)/seg-.5),i+1)
        for j,num in enumerate(byshade):
            C=num if not FAR else ('547347' if j in (3,4,5) else '39593d')
            m.poly([P[j+1],Q[j+1],Q[j],P[j]],C,LEAF)
    for t,rev in ((section(-l/2,0),True),(Q,False)):
        m.poly(t,'d3cdba' if not FAR else '48653e',LEAF,reverse=rev)
    m.frame()

def topiary(x,z,h,r,shape='cone'):
    m.lathe(x,z,[(0,.14),(.49,.14,'a8887a',BLOOM),(.57,.24,'baa497',BLOOM),
                    (.66,.24,'a68678',BLOOM)],8,True)
    if FAR:
        if shape=='cone':
            m.lathe(x,z,[(.58,0.),(.73,r*.94,'486d48',LEAF),
                         (h*.53,r,'567c52',LEAF),(h,.075,'6e8961',LEAF)],7)
        else:
            m.lathe(x,z,[(.6,r*.58),(h*.6,r,'4d6c45',LEAF),(h,.02,'5d7d55',LEAF)],8)
    else:
        if shape=='cone':
            pairs=[(.58,.11),(.65,.50),(.79,1.0),(1.05,.981),(h*.56,.696),(h*.77,.446),(h*.91,.235),(h,.05)]
        else:
            pairs=[(.66,.32),(.77,.62),(.88,.82),(h*.62,1.),(h*.78,.965),(h*.93,.66),(h,.08)]
        m.lathe(x,z,[(y,k*r,'f1ebd7' if i%2 else 'e2dbbe',LEAF) for i,(y,k) in enumerate(pairs)],10)
        # Highlights toned toward leaves, not exposed golden metal.
        for j in range(20 if shape=='cone' else 12):
            a=R.random()*TAU
            y=R.uniform(.91,h*.95)
            ri=max(k*r+(b*r-k*r)*(y-e)/max(.001,f-e) for (e,k),(f,b) in zip(pairs,pairs[1:]) if e<=y<=f)
            P=(x+ri*sin(a),y,z+ri*cos(a))
            leaf(P,a,R.uniform(.09,.18),.12,R.choice(FOLIAGE),.018)


def pillar(x,z,h=3.23,large=False):
    w=1.18 if large else .81
    m.box(x,.171,z,w+.100,.342,w+.100,'7d5755',BLOOM,omit='U')
    m.box(x,h*.5+.111,z,w,h-.229,w,SUN if not FAR else '973f40',BRICK,omit='U')
    m.box(x,h-.023,z,w+.236,.161,w+.245,'cebaac',BLOOM,omit='U')
    m.box(x,h-.117,z,w+.142,.075,w+.146,'b0978f',BLOOM,omit='U')
    if not FAR:
        m.box(x,h-.216,z,w+.06,.058,w+.06,'885953',BLOOM,omit='U')


def fence_panel(p,q):
    x,z=p
    u,v=q
    length=hypot(u-x,v-z)
    if length<.1:return
    m.frame((x+u)/2,0,(z+v)/2,-atan2(v-z,u-x))
    m.box(0,1.499,0,length+.03,2.991,.506,SUN if not FAR else '8d4947',BRICK,omit='U')
    m.box(0,.133,0,length+.035,.268,.577,'765253',BLOOM,omit='U')
    m.box(0,3.031,0,length+.05,.106,.638,'b6a297',BLOOM,omit='U')
    if not FAR:
        m.box(0,2.95,0,length+.04,.076,.563,'544044',BLOOM,omit='U')
        # Distributed capstone joints, kept flush with the sill.
        n=max(round(length/1.28),1)
        for j in range(1,n):
            m.box(length*(j/n-.5),3.085,0,.029,.004,.64,'877073',BLOOM,omit='UBFRLT')
    m.frame()


def fence_edge(p,q,edge):
    x,z=p;u,v=q
    length=hypot(u-x,v-z)
    # Square posts separated by long continuous walls. Nothing triangular/palisaded.
    num=max(1,round(length/12.4))
    for i in range(num):
        t=i/num;h=(i+1)/num
        u0=x+(u-x)*t;v0=z+(v-z)*t
        u1=x+(u-x)*h;v1=z+(v-z)*h
        fence_panel((u0,v0),(u1,v1))
        if i!=0 or edge in (0,1,2,3,4,5,6):
            pillar(u0,v0)


def gate_leaf(x,z,side):
    # Shape from the original front panel: dense jet black rods, short
    # pointed tips, rising softly toward the middle. Stays open in this preview.
    m.frame(x,0,z,side*pi/2)
    W=3.50
    def top(u):return 2.57+.51*(.5-.5*cos(pi*u/W))**1.26
    m.box(side*W/2,.18,0,W,.084,.12,'282433',IRON)
    m.box(side*W/2,.48,0,W,.061,.068,COAL,IRON)
    m.box(0,1.43,0,.133,2.78,.165,'2b2733',IRON)
    m.box(side*W,1.59,0,.138,3.12,.145,'282433',IRON)
    n=10 if FAR else 22
    for i in range(n+1):
        u=W*i/n
        y=top(u)
        if i<n:
            q=W*(i+1)/n
            m.tube((side*u,y,0),(side*q,top(q),0),.058,'27222b',IRON,4)
            if not FAR:m.tube((side*u,y-.18,0),(side*q,top(q)-.18,0),.022,'302937',IRON,4)
        if i and i<n:
            m.box(side*u,(y+.4)/2,0,.054,y-.16,.064,COAL,IRON,omit='UT')
            if not FAR:
                m.tube((side*u,y+.124,0),(side*u,y+.219,0),.040,'322b34',IRON,4,.002)
    if not FAR:
        m.box(side*(W-.119),1.587,.04,.16,.262,.094,ASH,IRON)
        m.box(side*(W-.158),1.57,.09,.103,.043,.049,BRASS,IRON)
    m.frame()


def enclosure():
    # Solid brick boundary and wrought gates sit outside the clipped edge hedge.
    # The front opening sits at X=±3.6, gate leaves are held inward.
    corners=[(-3.98,49.31),(-34.86,49.31),(-37.40,46.96),(-37.40,-11.96),
             (-34.99,-14.45),(34.99,-14.45),(37.40,-11.96),(37.40,46.96),
             (34.86,49.31),(3.98,49.31)]
    for i,(p,q) in enumerate(zip(corners,corners[1:])):
        if i==0 or i==8:
            fence_edge(p,q,10)
            if i==8:pillar(*p)
        else:
            fence_edge(p,q,i-1 if i<8 else i)
    for side in (-1,1):
        pillar(4.36*side,49.17,3.27,True)
        gate_leaf(3.939*side,49.16,side)
        hedge_end=35.54*side
        # Thickened green jambs support the bow and merge into the front hedge.
        foliage_box(3.63*side,44.85,4.48*side,44.85,2.245,.899)
        foliage_box(4.32*side,44.85,hedge_end,44.85,2.12,.96)
        foliage_box(hedge_end,46.8,hedge_end,-12.54,2.34,1.23)
    foliage_box(-35.38,-12.54,35.38,-12.54,2.20,1.42)
    # A lighter, setback green arch; not an extension of the depicted iron gate.
    # Inner radius leaves the full 7.2 m aisle clear.
    frame_z=44.85
    n=12 if FAR else 30
    for i in range(n):
        a,b=pi*i/n,pi*(i+1)/n
        for c in (-1,1):
            def p(a,r): return (r*cos(a),2.12+.512*r*sin(a),frame_z+c*.418)
            m.poly([p(a,3.63),p(a,4.24),p(b,4.24),p(b,3.63)],
                  ('55704b' if FAR else 'ede5c6'),LEAF,reverse=c<0)
        for r,lift in ((3.63,.38),(4.24,.42)):
            def p(a,z): return (r*cos(a),2.12+.512*r*sin(a),frame_z+z)
            m.poly([p(a,-lift),p(b,-lift),p(b,lift),p(a,lift)],'496842' if FAR else 'e2d8bd',LEAF,reverse=r>4)
        if not FAR:
            for u in range(4):
                aa=R.uniform(a,b)
                s=R.choice((-1,1))
                rx=R.uniform(3.75,4.21)
                leaf((rx*cos(aa),2.12+.512*rx*sin(aa),frame_z+.423*s),
                     R.uniform(0.,TAU),R.uniform(.10,.23),.11,R.choice(FOLIAGE),.027)


def upward_triangle(p,q,r,c):
    cross=(q[2]-p[2])*(r[0]-p[0])-(q[0]-p[0])*(r[2]-p[2])
    m.poly([p,q,r],c,BLOOM,reverse=cross<0)


def leaf(P,a,l,w,c,rise=.16):
    x,y,z=P
    def p(k,h,v):
        return (x+k*l*cos(a)+v*w*sin(a),y+h,z+k*l*sin(a)-v*w*cos(a))
    stem=p(0,-rise*.16,0)
    point=p(1,rise,0)
    center=p(.56,rise*1.05,0)
    lo=p(.38,rise*.58,-.58)
    hi=p(.49,rise*.62,.59)
    upward_triangle(stem,lo,center,c)
    upward_triangle(lo,point,center,c)
    upward_triangle(stem,center,hi,c)
    upward_triangle(center,point,hi,c)

def blossom(x,y,z,r,c,b='b83b5a',n=6):
    a=R.random()*TAU
    P=lambda gold,s,q,h: (x+s*r*sin(a+gold*TAU/n+q),y+h*r,z+s*r*cos(a+gold*TAU/n+q))
    if FAR:
        circle(x,z,r,y,c,BLOOM,6)
        return
    for k in range(n):
        root=P(k,.1,0,-.37)
        lo,mid,hi=P(k,.75,-.42,.07),P(k,.96,0,.33),P(k,.824,.47,.15)
        upward_triangle(root,lo,mid,c)
        upward_triangle(root,mid,hi,c)
        core=P(k,.03,0,-.06)
        if k%2==0:
            upward_triangle(core,P(k+.5,.32,-.47,.18),P(k+.5,.55,.04,.42),b)
            upward_triangle(core,P(k+.5,.55,.04,.42),P(k+.5,.35,.43,.18),b)

def flower(x,z,h,r,tones=PETAL,stem=True):
    y0=R.uniform(.048,.124)
    a=R.random()*TAU
    lean=a
    y=y0+h
    u=x+.126*cos(a)
    v=z+.126*sin(a)
    if not FAR:
        if stem:m.tube((x,y0,z),(u,y,v),.015 if h>.4 else .009,R.choice(FOLIAGE),BLOOM,3)
        for j in range(2):
            a=lean+(-1 if j==0 else 1)*R.uniform(.45,1.01)
            leaf(((x+u)*.5,y0+h*(.39+j*.2),(z+v)*.5),a,R.uniform(.10,.24),.085,R.choice(FOLIAGE),.071)
    blossom(u,y,v,r,R.choice(tones),R.choice(tones),5 if r<.16 else 6)

def floral_mound(x,z,r,tones=PETAL,n=19,ring_at_center=None):
    """Clusters rather than replicated lone roses on otherwise barren beds."""
    rx=R.uniform(.91,1.08)*r
    mesh=(.08,.71*rx),(.105,rx),(.251,rx*.74),(.35,rx*.12)
    m.lathe(x,z,[(y,w,'57734a' if FAR else 'ddcdaa',LEAF) for y,w in mesh],7 if FAR else 10)
    if ring_at_center: ringtop(x,z,.041,r*.88,r*1.12,'a48e82',BLOOM,16)
    for i in range(n if not FAR else max(2,n//7)):
        a=R.random()*TAU
        rr=r*R.uniform(.11,.96)
        v=R.uniform(.24,.44)+.16*(1-rr/r)
        if FAR:v+=.064
        flower(x+rr*sin(a),z+rr*cos(a),v,R.uniform(.122,.205)*(1.7 if FAR else 1.),tones,not FAR)

def parterre():
    lengths=[1.53,2.78,4.25,5.67,6.79,7.47,7.95,9.09,10.66]
    inner=lambda z:max(3.66,sqrt(max(0,8.64**2-z**2)))+(.79 if z<2 else 0.)
    outer=lambda z:24.67-.73*((z-6.13)/4.48)**4
    tones=('9f2847','c7364f','e14963','e36267','d94b5c','fb847d','c04562')
    courtyard_petals=((2.04,9.38),(1.94,12.47),(2.20,16.62),(2.23,20.56),(4.88,8.04),(4.44,10.46),
                      (4.70,13.42),(4.82,20.54),(4.8,22.46),(7.38,6.97),(7.42,8.91),
                      (7.60,12.46),(7.1,16.1),(7.8,20.2),(9.46,4.89),(9.3,7.18),
                      (9.43,10.45),(9.12,15.78),(9.21,18.86))
    for sx in (-1,1):
        for sz in (-1,1):
            def p(x,d):return (x*sx,AXIS+d*sz)
            for d,b in zip(lengths,lengths[1:]):
                poly=[p(inner(d),d),p(outer(d),d),p(outer(b),b),p(inner(b),b)]
                floor(poly,(.075 if FAR else .026),'6c5948',BLOOM)
                if not FAR:
                    stone_border(*p(inner(d),d),*p(inner(b),b),.49,.081)
                    stone_border(*p(outer(d),d),*p(outer(b),b),.57,.074)
            a,b=lengths[0],lengths[-1]
            # Straight top and bottom clipped bands visibly terminate where the curved bed is cut.
            foliage_box(*p(inner(a)+.42,a+.18),*p(outer(a)-.27,a+.18),.72,.78)
            foliage_box(*p(inner(b)+.47,b-.13),*p(outer(b)-.27,b-.13),.79,.89)
            foliage_box(*p(outer(a)-.20,a+.14),*p(outer(b)-.18,b-.14),.86,.91)
            topiary(*p(16.92,5.18),2.81,.88)
            for d,u in courtyard_petals:
                if FAR and int(u+d)%2==0:continue
                if int(u)%11==9 or int(u)%10==0:palette=BLUE if int(u+d)%4==0 else PETAL
                else:palette=tones
                floral_mound(*p(u+R.uniform(-.37,.37),d+R.uniform(-.22,.22)),
                    R.uniform(.81,1.58),palette,9 if int(u)%3 else 13)
            # Near fountain, the soil arcs are traced with freshly trimmed red blossoms.
            if not FAR:
                for d in lengths[2:-1]:
                    for j in range(5):
                        u=inner(d)+.6+R.uniform(0.,.9)
                        flower(*p(u,d+R.uniform(-.42,.45)),R.uniform(.34,.65),R.uniform(.105,.18),tones)
        # Slim raised beds between outer gate, greensward and arm of axial path.
        for x1,x2 in ((5.27,8.63),):
            lo,hi=(x1*sx,x2*sx)
            z0,z1=45.68,47.79
            floor([(lo,z0),(hi,z0),(hi,z1),(lo,z1)],(.075 if FAR else .028),'735748',BLOOM)
            for u,v,a,b in ((lo,z0,lo,z1),(hi,z0,hi,z1),(lo,z0,hi,z0),(lo,z1,hi,z1)):
                stone_border(u,v,a,b,.42,.12)
            for k in range(5):
                floral_mound(sx*(5.76+.54*k),46.63+R.uniform(-.24,.24),.48,tones,8)
        # Roses alongside the actual stairs echo the foreground in the mansion panel.
        for dz,s in ((16.41,.94),(17.96,1.04),(19.22,.92)):
            floral_mound(sx*(6.14+(.28 if dz>18 else 0)),dz,s,tones,13)
        # A loose line of cypresses separates the outer garden path from the closed sides.
        for dz in (-9.7,1.55,7.2,13.4):
            topiary(sx*34.86,dz,2.63+.37*R.random(),.77+.17*R.random())
        if not FAR:
            for d in range(6):
                floral_mound(sx*(31.9+R.uniform(-.28,.45)),22.28+d*3.9,.63,PETAL,7)
            for u in (27.3,31.64):
                topiary(sx*u,42.97,1.68,.63,'ball')


if __name__=='__main__':
    for FAR in (False,True):
        R.seed(935137)
        m.frame()
        m.FAR=FAR
        palette()
        deck()
        enclosure()
        parterre()
        fountain()
        # Main paths stay directly beside the prior mansion GLBs for simple local integration.
        name='scarlet_grounds_far.glb' if FAR else 'scarlet_grounds.glb'
        m.encode(OUT/name)
