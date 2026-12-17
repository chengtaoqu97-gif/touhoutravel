#!/usr/bin/env python3
"""Original scalar material maps for Scarlet Mansion. No source artwork decoded.
Run with NumPy and Pillow. All measurements follow the existing .glb bakers;
this pass deliberately never re-exports an imported mesh or touches collision.
R,G,B in the light fields are ambient visibility, firelight and window light.
"""
import json
import math
import struct
from pathlib import Path
from random import Random

import numpy as np
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent/'godot/architecture/scarlet_interior/finishes'
OUT.mkdir(exist_ok=True)
TAU = math.tau


def store(name, *channels):
    values = np.stack(channels, -1) if len(channels)>1 else channels[0]
    data = np.uint8(np.rint(np.clip(values, 0., 1.) * 255.))
    Image.fromarray(data).save(OUT/(name+'.png'), optimize=True)


def quarry():
    """Periodic, domain-warped metamorphic stone. Channels are independent:
    mineral density, roughness / relief, and broken white quartz deposits."""
    size = 512
    v,u = np.mgrid[:size,:size]/size
    rng = np.random.default_rng(194105)
    def layer(x,y,n):
        a = rng.normal(size=(n,n))
        s,t = x*n,y*n
        ix,iy = np.floor(s).astype(int),np.floor(t).astype(int)
        s-=ix; t-=iy
        s*=s*(3-2*s); t*=t*(3-2*t)
        return ((1-s)*a[iy%n,ix%n] + s*a[iy%n,(ix+1)%n])*(1-t) + (
                 (1-s)*a[(iy+1)%n,ix%n] + s*a[(iy+1)%n,(ix+1)%n])*t
    def strata(x,y,decay):
        return sum((decay**i)*layer(x,y,4<<i) for i in range(8))
    a = strata(u,v,.54)
    b = strata(u,v,.49)
    c = strata(u+.083*a,v+.054*b,.59)
    d = strata(u-.058*c,v-.089*a,.60)
    fog = np.sin(TAU*(u-2*v)+a+.85*c)
    fine = rng.normal(size=u.shape)
    density = .52+.135*c+.058*d+.053*fog+.037*fine
    rough = .50+.122*d+.095*layer(u,v,89)+.092*layer(u,v,174)+.085*fine
    vein = TAU*(u+v)+1.57*a+.24*c+.09*d
    seam = np.exp(-abs(np.sin(vein))*19)*(.94+.29*a)
    seam += .56*np.exp(-abs(np.sin(vein*2+.24*d))*20)
    seam += .48*np.exp(-abs(np.sin(TAU*(3*u-v)+b+.4*c))*28)
    store("quarry",density,rough,seam)


def damask():
    """Single-channel loom plan, woven sprays, palmettes, quatrefoils and hems.
    It carries the highlight/shadow of the stitching; pile colours are in-engine."""
    sc = 2
    n = 1024
    paper = Image.new("L",(n*sc,n*sc),48)
    pen = ImageDraw.Draw(paper)
    def pts(path):
        return [(round(x*sc),round(y*sc)) for x,y in path]
    def stroke(q,c,w=1):
        pen.line(pts(q), fill=c, width=round(w*sc), joint="curve")
    def bead(x,y,r,c):
        pen.ellipse(pts([(x-r,y-r),(x+r,y+r)]),fill=c)
    def thread(q,base=96,edge=174):
        pen.polygon(pts(q),fill=base,outline=46,width=3)
        stroke(q+[q[0]],edge,1.8)
    def flower(x,y,r,p):
        for i in range(p):
            a=TAU*i/p
            bend = lambda d,t=0:(x+d*r*math.cos(a+t*TAU/p),y+d*r*math.sin(a+t*TAU/p))
            thread([bend(.17),bend(.51,-.33),bend(.74,-.29),bend(1),bend(.74,.29),bend(.51,.33)],109,223)
            thread([bend(.28),bend(.57,-.13),bend(.80),bend(.57,.13)],158,174)
        for t,c in [(.22,217),(.18,54),(.13,182),(.08,220)]:
            bead(x,y,r*t,c)
    def curl(x,y,angle,r,turn,col=190):
        a = angle
        def point(t):
            phi = a + turn*TAU*1.29*t
            return x+r*(1-t)*math.cos(phi),y+r*(1-t)*math.sin(phi)
        q = [point(i/120) for i in range(121)]
        stroke(q,106,6)
        stroke(q,col,2.2)
        bead(x,y,r*.095,206)
        for i in range(5,75,9):
            (x0,y0),(x1,y1) = q[i],q[i+8]
            dx,dy = x1-x0,y1-y0
            side=turn*(-1 if i%2 else 1)
            def leaf(t,lateral):
                return x0+dx*t+side*dy*lateral,y0+dy*t-side*dx*lateral
            thread([leaf(0,0),leaf(.2,.27),leaf(.56,.37),leaf(1.09,.51),leaf(.80,.12),leaf(.35,.06)],108,col-23)
    for k in range(-1,3):
        cy = 512*k
        for side in (-1,1):
            for direction in (-1,1):
                def at(t):
                    dx=274*math.sin(t*math.pi*.5)**1.77
                    return 512+side*(274-dx+12*math.sin(4*math.pi*t)),cy+direction*t*248
                q=[at(j/128) for j in range(129)]
                stroke(q,100,7)
                stroke(q,199,2)
                for j in range(3,128,6):
                    x,y=q[j];bead(x+side*8,y+direction*8,2,209)
                curl(512+side*152,cy+direction*75,math.atan2(direction,side),68,side*direction,161)
                curl(512+side*273,cy+direction*165,math.atan2(direction,-side),91,-side*direction,141)
                for t in range(3):
                    a=(t+.5)*math.pi/6
                    flower(512+side*137*math.cos(a),cy+direction*127*math.sin(a),13,5)
            flower(512+side*314,cy,42,6)
            flower(512+side*159,cy+256,34,8)
        flower(512,cy,105,12)
        flower(512,cy+256,39,8)
    for side in (-1,1):
        def border(i):
            return i if side<0 else n-i
        for i,w,c in ((0,31,17),(11,2,153),(19,4,207),(34,1,173),(87,91,27),
                      (43,5,161),(49,1,199),(128,3,164),(136,6,94),(144,2,211),(155,2,128)):
            stroke([(border(i),0),(border(i),n)],c,w)
        for j in range(-1,9):
            cy=j*128
            for a in (1,-1):
                q=[(border(87+29*a*math.sin(TAU*i/128)),cy+i) for i in range(129)]
                stroke(q,125,4);stroke(q,222,1.5)
            for r in range(2):
                flower(border(87),cy+32+64*r,22,6)
            for h in range(16):
                bead(border(34),cy+h*8,2,196)
                bead(border(151),cy+h*8,1.6,118)
    loom=np.asarray(paper.resize((n,n),Image.Resampling.LANCZOS),dtype=float)/255.
    ridges = np.roll(loom,1,axis=1)-np.roll(loom,-1,axis=0)
    store('loom',loom+.28*ridges)


def binding_rectangles():
    """Map each real 3-D binding face and its exact height, not a fixed grid.
    Only reads the project's original shelf vertex positions; no pixel inputs."""
    data=(OUT.parent/'library.glb').read_bytes()
    size=struct.unpack_from('<I',data,12)[0]
    doc=json.loads(data[20:20+size])
    book=next(m for m in doc["meshes"] if m["name"]=="Bindings")
    key=book["primitives"][0]["attributes"]["POSITION"]
    a=doc["accessors"][key]
    v=doc["bufferViews"][a["bufferView"]]
    assert a["componentType"]==5126 and v['byteStride']==36
    xyzn=np.ndarray((a["count"],6),dtype='<f4',buffer=data,
        offset=28+size+v["byteOffset"]+a.get("byteOffset",0),strides=(v["byteStride"],4))
    faces=xyzn[xyzn[:,5]>.99].reshape(-1,4,6)
    for q in faces:
        lo,hi=q.min(0),q.max(0)
        if hi[1]-lo[1]>.32: # ignore covered spines' physical binding bands
            yield ((lo[0]+1.63)/3.26,1.-(hi[1]-.086)/4.29,(hi[0]+1.63)/3.26,1.-(lo[1]-.086)/4.29)


def books():
    """Matched far atlas and close physical geometry: moulded leather, gilt
    fluting, gradient bevels, tiny labels, blind-stamped diamonds and studs."""
    colors=((90,44,49),(47,72,75),(57,41,55),(82,47,36),(97,54,37),
            (92,44,36),(40,49,67),(128,82,46),(67,76,55),(112,56,47),(65,59,61))
    size=512
    sheet=Image.new("RGB",(size,size),(24,14,20))
    rand=Random(1910)
    pen=ImageDraw.Draw(sheet)
    for rect in binding_rectangles():
        x,y,right,floor=(round(float(q)*size) for q in rect)
        w=right-x
        h=floor-y
        leather=rand.choice(colors)
        for j in range(w):
            t=j/w
            f=.48+.75*math.sin(math.pi*t)**.55+.31*math.exp(-((t-.31)/.12)**2)
            pen.line([(x+j,y),(x+j,floor)],tuple(int(q*f) for q in leather))
        gold=rand.choice(('#d5b378','#b89a62','#b0855a'))
        for z in (y+2,y+5,floor-2,floor-5):
            pen.line(((x+1,z),(x+w-2,z)),gold)
            pen.line(((x+1,z+1),(x+w-2,z+1)),'#38202a')
        pen.rectangle((x+2,y+10,x+w-3,y+18),'#482b29',gold)
        pen.line(((x+4,y+14),(x+w-5,y+14)),gold)
        m=x+w//2
        d=y+round(h*.50)
        if w>13:
            pen.polygon([(m,d-4),(m-3,d),(m,d+4),(m+3,d)],outline=gold)
            pen.point((m,d),gold)
        else:
            pen.line(((m,d-3),(m,d+3)),gold)
    sheet.save(OUT/'bindings.png', optimize=True)


class LightField:
    def __init__(self,x1,z1,x2,z2,nx,nz):
        z,x=np.mgrid[:nz,:nx]
        self.x,self.z=x1+(x+.5)*(x2-x1)/nx,z1+(z+.5)*(z2-z1)/nz
        self.mask=np.ones_like(x,dtype=float)
        self.gold=np.zeros_like(self.x)
        self.silver=np.zeros_like(self.x)
    def save(self,name):
        store(name,self.mask,self.gold,self.silver)
    def pool(self,x,z,sx,sz,scale):
        self.gold += scale*np.exp(-((self.x-x)/sx)**2-((self.z-z)/sz)**2)
    def shade(self,d,r,k):
        self.mask *= 1.-k*np.exp(-(np.maximum(0,d)/r)**2)
    def solid(self,x,z,sx,sz,r=.48,k=.7,a=0):
        dx,dz=self.x-x,self.z-z
        d=np.maximum(abs(dx*math.cos(a)-dz*math.sin(a))-sx,abs(dx*math.sin(a)+dz*math.cos(a))-sz)
        self.shade(d,r,k)
    def window(self,x,z,width,reach,slant):
        """Oblique transmission through lancets with stone mullions; softer at arch."""
        t=(self.x-x)/reach
        f=(self.z-z-slant*t)/(width*.5)
        silhouette = np.maximum(abs(f)-1.,np.maximum(-t, t-1+.28*f*f))
        grid=np.minimum(abs(np.sin(TAU*f)),abs(np.sin(TAU*2*t)))
        glass=np.clip(.4-silhouette*19.,0,1) * (.29+.71*np.clip((grid-.085)*5,0,1))
        self.silver+=glass*(.50+.45*np.clip(t,0,1))
        self.silver+=.24*np.exp(-f*f*.85-((t-.56)/.5)**2)


def foyer():
    m=LightField(-28,-42,20,6,512,512)
    for x0,z0,x1,z1 in [(-7.5,-15,7.5,5),(-2.2,-25,2.2,-15),(-10,-25,-2.2,-17.3),
                        (2.2,-35,9.8,-18.8),(-16,-34,-10,-25),(9,-28,16,-25),
                        (7.8,-39,17.8,-28),(-25.38,-32.81,-16,-24.65),(-15.5,-13,-7.5,-5),(7.5,-13,15.5,-5)]:
        edge=np.minimum(np.minimum(m.x-x0,x1-m.x),np.minimum(m.z-z0,z1-m.z))
        # Width of door portals is excluded from floor occlusion below.
        edge=(np.exp(-np.maximum(edge,0.)/.51)*(edge>=0))
        holes=((abs(m.x)<2.25)&(abs(m.z+15)<1.1))|((abs(m.z+9)<2.)&(abs(abs(m.x)-7.5)<1.2))
        holes|=((abs(abs(m.x)-12.8)<1.78)&((abs(m.z+13)<1.)|(abs(m.z+25)<1.)|(abs(m.z+28)<1.)))
        holes|=((abs(m.x+2.2)<1.1)&(abs(m.z+21)<1.46))|((abs(m.x-2.2)<1.1)&(abs(m.z+22.45)<1.4))
        m.mask*=1.-.59*edge*(~holes)
    for sign in [-1,1]:
        for z in (-14.18,-6.25,-.72,4.11):
            m.solid(sign*7.19,z,.27,.27)
        for z in (-12.16,-3.13,2.89):
            m.pool(sign*6.77,z,1.75,2.08,1.)
        for z in (-15.2,-19.51,-23.36):
            m.pool(sign*12.8-1.4,z,1.72,1.88,.75)
        m.solid(sign*2.62,-14.76,.37,.34,.34,.64)
        m.pool(sign*12.8,-11.8,2.7,2.2,.68)
    # Three lances across the vestibule from the left coloured glass.
    for z in (-13.09,-4.34,1.64): m.window(-6.9,z,2.81,9.8,-3.18)
    for z in (-10.9,-.9): m.pool(0,z,3.26,4.,.91)
    for z in (-16.52,-19.77,-22.91,-24.77): m.pool(1.73,z,2.25,1.55,.89)
    for z in (-30.44,-25.74):
        m.shade(np.hypot(m.x-6.12,m.z-z)-.99,.51,.41)
        m.shade(np.hypot(m.x-6.12,m.z-z)-.36,.29,.63)
        m.pool(6.13,z,2.4,2.8,.79)
        for j in range(5):
            a=j*TAU/5
            x,q=6.12+1.61*math.cos(a),z+1.61*math.sin(a)
            m.solid(x,q,.233,.213,.22,.61,-a-math.pi/2)
            m.solid(x-.12,q+.07,.24,.19,.48,.25,-a-math.pi/2)
    for z in (-33.28,-29.1,-25.4,-19.86):
        m.pool(9.2,z,2.7,1.72,.89)
    m.silver+=.73*np.exp(-((m.x-5.97)/1.64)**2-((m.z+34.76)/3.13)**2)
    for x,z in ((13.07,-35.61),(-21.98,-29.19)):
        m.solid(x,z,1.54,2.08,.49,.73)
        m.pool(x,z+3.,3.48,2.87,.69)
        m.solid(x-2.37,z-1.11,.48,.45,.34,.62)
    m.solid(16.27,-32.81,.47,.79,.34,.74)
    m.pool(8.10,-35.51,2.10,2.31,1.)
    m.pool(17.51,-37.53,2.32,2.73,1.)
    m.window(8.1,-35.8,2.,6.,3.15)
    m.solid(-6.53,-21.13,.64,1.21,.42,.74)
    m.pool(-6.8,-21.,4.,2.29,.88)
    m.pool(12.71,-26.51,3.83,2.5,.78)
    m.silver += .81*np.exp(-((m.x+13)/2.83)**2-((m.z+33.6)/4.7)**2)
    m.save("vestibule")


def library():
    m=LightField(-36,-36,36,36,512,512)
    r=np.hypot(m.x,m.z)
    theta=np.arctan2(m.z,m.x)
    m.shade(33.2-r,1.32,.79)
    # Central reading chair under the oculus, deep shade beneath stacks.
    m.shade(r-.19,.71,.56)
    m.shade(abs(r-28.35),3.3,.28)
    m.shade(abs(r-31.47)-1.26,3.,.26)
    for j in range(8):
        t=(j+.5)*TAU/8
        for a in (t-.16,t,t+.16):
            m.solid(21.53*math.cos(a),21.53*math.sin(a),.80,1.71,.90,.64,-a)
        m.pool(17.67*math.cos(t),17.67*math.sin(t),3.79,3.79,.97)
    for j in range(0,60,6):
        t=j*TAU/60
        m.pool(32.2*math.cos(t),32.2*math.sin(t),3.39,3.39,.99)
    for s in [-1,1]:
        m.solid(16.63*s,-5.17,1.2,.55,.54,.81)
        m.pool(16.63*s,-5.17,2.,2.,.55)
    # The six spokes, three circular leading rings, and cool indirect penumbra.
    beam=np.clip((12.5-r)/.63,0.,1.)
    ribs=np.minimum(abs(np.sin(theta*3))*r*.33,abs(np.sin(r*.775))*1.18)
    m.silver += .79*beam*(.06+.94*np.clip((ribs-.085)*2.5,0,1))+.21*np.exp(-(r/13.5)**2)
    m.silver += .34*np.exp(-((r-24.4)/5.92)**2)
    m.save("oculus")


def feast():
    m=LightField(-24,-48,24,48,384,768)
    x,z=abs(m.x),m.z
    m.shade(np.minimum(23-x,47-abs(z)),.86,.72)
    # Symmetry of the tables and chairs permits one field across all 72 settings.
    aisle=abs(x-10.)
    along=abs(z%14.-7.)
    local=abs((z+1.)%2.-1.)
    m.shade(np.maximum(aisle-1.18,along-5.88),.68,.76)
    m.shade(np.maximum(abs(aisle-1.91)-.34,np.maximum(local-.39,along-5.38)),.36,.74)
    m.shade(np.maximum(abs(aisle-1.91)-.29,np.maximum(local-.31,along-5.38)),.72,.48)
    # Short projected chair shadows under side-light. Soften at the far end.
    m.shade(np.maximum(abs(aisle-2.17)-.34,np.maximum(local-.43,along-5.45)),.60,.63)
    for j in range(-6,7):
        for side in [-1,1]:
            if j or side<0:
                m.solid(side*15,j*7,.46,.46,1.22,.89)
                m.pool(side*14.2,j*7,1.72,1.85,.82)
    for j in range(-35,36,14):
        m.pool(0,j,4.76,5.11,.75 if abs(j)>10 else .34)
        m.gold+=.9*np.exp(-(aisle/3.1)**2-((z-j)/5.1)**2)
    for j in range(12):
        m.window(-21.,-38.5+j*7,5.38,23.5,-6.55)
    m.pool(0,-43.,9.,4.,1.)
    m.silver+=.26*np.exp(-(x/5.)**2-(z/10.)**2)
    m.save("banquet")


if __name__=='__main__':
    quarry(); damask(); books()
    foyer(); library(); feast()
