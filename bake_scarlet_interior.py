#!/usr/bin/env python3
"""Reconstituted Scarlet interior geometry, authored in metres. Godot 4.6."""
import json,struct,sys
from copy import deepcopy
from pathlib import Path
from collections import defaultdict
from itertools import count
from random import Random
from math import sin,cos,pi,atan2,hypot
import numpy as np
from PIL import Image,ImageDraw
import bake_scarlet_mansion as m
import scarlet_service_detail
import scarlet_bed_detail
OUT=Path(__file__).resolve().parent/'godot/architecture/scarlet_interior'
OUT.mkdir(parents=True,exist_ok=True)
m.FAR=False
R=Random(7202)
TAU=2*pi
CAST='7a5d66'
BRASS='b78250'
BONE='d2b8a7'
DARK='3b2435'
IVORY='e4c7ae'
S='ffffff'
COLL=[]
ZONES=[]
for buf in (m.binary,m.images,m.textures,m.materials,m.accessors,m.views,m.parts,m.colors,m.tiling):buf.clear()
def noise(n=512,seed=9120):
 r=np.random.default_rng(seed)
 result=np.zeros((n,n),dtype='float32')
 for k,a in [(8,1),(32,.45),(128,.3),(512,.18)]:
  p=np.pad(r.normal(size=(k,k)).astype('float32'),1,'wrap')
  q=n//k
  result+=a*np.asarray(Image.fromarray(p).resize((n+2*q,)*2,Image.Resampling.BICUBIC))[q:q+n,q:q+n]
 return result
f=noise()
v,u=np.mgrid[0:512,0:512]/512
V=v*6;U=(u*5+.5*(np.floor(V)%2))
seam=np.minimum(np.minimum(U%1,1-U%1),np.minimum(V%1,1-V%1))
height=np.clip((seam-.016)*18.,0,1)*.7+f*.028
norm=np.stack(((np.roll(height,1,1)-np.roll(height,-1,1))*.56,(np.roll(height,-1,0)-np.roll(height,1,0))*.56,np.ones_like(height)),2)
norm/=np.linalg.norm(norm,axis=-1,keepdims=True)
STONE=m.material('Honed violet ashlar',(.78+.045*f+.22*height)[:,:,None]*[136,116,129],.83,relief=(norm+1)*127.5)
m.tiling[STONE]=3.15
W=m.material('French walnut figure',(.84+.077*f+.10*np.sin(v*55+.9*np.sin(u*TAU)+f*.62)+.043*np.sin(v*183+f))[:,:,None]*[141,90,79],rough=.56)
m.tiling[W]=2.73
def weave(velvet=False):
 im=Image.new('RGB',(512,512),'#772841' if velvet else '#682e44')
 d=ImageDraw.Draw(im)
 fmt='#ae5968' if velvet else '#8b455b'
 for x in range(-128,730,256):
  for y in range(-128,710,256):
   x1=x+(128 if (y+128)%512 else 0)
   for i in range(8):
    a=i*TAU/8
    R=79 if velvet else 57
    def p(t,b=0):return (x1+t*cos(a+b),y+t*sin(a+b))
    d.polygon([p(3),p(R*.51,-.32),p(R),p(R*.51,.32)],fmt,'#bd735d' if velvet else '#996071',3)
   d.ellipse((x1-10,y-10,x1+10,y+10),'#ba7057' if velvet else '#9b5365')
 if velvet:
  # Woven selvedge, diagonal knotwork and repeating botanical filigree.
  for x in (8,503):
   side=1 if x<256 else -1
   for dx,w,col in ((0,8,'#4e2336'),(8,2,'#db9d65'),(13,4,'#8e4d49'),(39,2,'#d19261'),(44,3,'#4d283b')):
    d.line(((x+side*dx,0),(x+side*dx,511)),col,width=w)
   for y in range(-32,560,26):
    spine=[(x+side*(26+6*sin(a/8*pi)),y+a) for a in range(27)]
    d.line(spine,fill='#c4895f',width=2)
    for hy in (8,20):
     xx=x+side*(26+6*sin(hy/8*pi))
     d.polygon([(xx,y+hy),(xx+side*7,y+hy-5),(xx+side*11,y+hy-1),(xx+side*3,y+hy+3)],'#d59768')
  for cx,cy in [(256,128),(256,384),(120,256),(392,256),(120,0),(392,0),(120,512),(392,512)]:
   for i in range(8):
    a=i*TAU/8
    def p(r,t=0):return (cx+r*cos(a+t),cy+r*sin(a+t))
    d.polygon([p(9),p(28,-.18),p(50,-.15),p(58),p(50,.15),p(28,.18)],'#b36a58','#dfa676',2)
    d.line([p(12),p(24,.14),p(42,.28),p(49,.35)],fill='#a97058',width=2)
   for rr,w,col in ((39,1,'#cf8d6d'),(16,2,'#ad7258'),(9,2,'#d69c6d')):
    d.ellipse((cx-rr,cy-rr,cx+rr,cy+rr),outline=col,width=w)

 return np.asarray(im)+f[:,:,None]*3.3
WALL=m.material('Textured rose brocade',weave(),rough=.91)
m.tiling[WALL]=2.5
RUG=m.material('Scottish scarlet and gilt wool',weave(True),rough=.87)
GLASS=m.material('Ruby fanlight and tracery',m.window_light(0),rough=.40,glow=.16)
M=m.material('Engraved antiqued brass',rough=.43,metal=.51)
C=m.material('Painted relief, linen and bookcloth',rough=.82)
L=m.material('Warm opal flame',rough=.61,glow=.64)
O=m.material('Muted leaded skylight',rough=.49)
m.materials[O]['emissiveFactor']=[.125,.15,.20]
def box(x,y,z,w,h,d,c=S,mat=C,omit=''):
 m.box(x,y,z,w,h,d,c,mat,omit)
def rod(a,b,r,c=BRASS,mat=M,n=5,r2=None):
 m.tube(a,b,r,c,mat,n,r2)
def part(name):
 ZONES.append((name,dict(m.parts)));m.parts.clear();m.frame()
def xform(x,y,z):
 return (m.tx+m.cos_a*x+m.sin_a*z,m.ty+y,m.tz+m.cos_a*z-m.sin_a*x)
def solid(x,y,z,w,h,d,tag=None):
 COLL.append(('box',xform(x,y,z),(w,h,d),atan2(m.sin_a,m.cos_a),tag))
def slab(x0,x1,z0,z1,y,mat=STONE,c=S,walk=True):
 x,z=(x0+x1)/2,(z0+z1)/2;w,d=x1-x0,z1-z0
 box(x,y-.114,z,w,.228,d,c,mat)
 if walk:solid(x,y-.114,z,w,.228,d)
def lid(x0,x1,z0,z1,y,mat=W,c="c4aeb2"):
 x,z=(x0+x1)/2,(z0+z1)/2;w,d=x1-x0,z1-z0
 box(x,y+.14,z,w,.28,d,c,mat);solid(x,y+.14,z,w,.28,d)
def panel(x,y,z,w,h,mat=W,c=S,g=BRASS):
 box(x,y,z,w,h,.063,c,mat,omit='B')
 for j in (-1,1):
  box(x+j*(w-.05)/2,y,z+.035,.034,h-.058,.039,g,C,omit='B')
  box(x,y+j*(h-.061)/2,z+.036,w-.048,.036,.042,g,C,omit='B')
def carpet(x,z,w,d,y,t=2.):
 a,b=x-w/2,x+w/2;e,f=z-d/2,z+d/2
 m.poly([(a,y,f),(b,y,f),(b,y,e),(a,y,e)],S,RUG,[(0,t),(1,t),(1,0),(0,0)])
def rings(x,z,y,ri,ro,c=BRASS,mat=M,down=False,n=48):
 for i in range(n):
  def p(k,r):
   a=k*TAU/n;return (x+r*cos(a),y,z+r*sin(a))
  if ri: m.poly([p(i,ri),p(i+1,ri),p(i+1,ro),p(i,ro)],c,mat,reverse=down)
  else:m.poly([p(i,0),p(i+1,ro),p(i,ro)],c,mat,reverse=down)
def rose(x,z,y,r):
 for a,b in ((.27,.29),(.82,.84),(.943,.969)):
  rings(x,z,y+.003,a*r,b*r)
 for i in range(12):
  a=i*TAU/12
  def p(q,d,h=0.):return (x+q*r*cos(a+d),y+h,z+q*r*sin(a+d))
  m.poly([p(.15,0),p(.47,.13),p(.85,0),p(.47,-.13)],BRASS if i%2 else 'a26960',M)
  m.poly([p(.29,0,.008),p(.52,.05,.008),p(.74,0,.008),p(.52,-.05,.008)],DARK,C)
 rings(x,z,y+.014,0,.175*r,'704953',C)
def lamp(x,y,z,k=1,a=0,c='ffe1b1'):
 m.frame(x,y,z,a)
 box(0.,0.,0.,.23*k,.46*k,.07*k,DARK,W)
 rod((0,-.13*k,.023),(0,-.17*k,.28*k),.033*k)
 rod((0,-.17*k,.28*k),(0,.072*k,.35*k),.037*k)
 for h,r in ((.065,.128),(.107,.080),(.267,.05)):
  m.collar(0.,.35*k,h*k,r*k,.045*k,BRASS,M,8)
 m.lathe(0,.35*k,[(.108*k,.044*k),(.28*k,.035*k,'e4ba97',C),(.325*k,.022*k,IVORY,C),(.395*k,.033*k,c,L),(.47*k,0,c,L)],8)
 m.frame()
def hanging(x,y,z,r,top,n=10):
 rod((x,y,z),(x,top,z),.034,'62555e',M)
 for i in range(9):
  yy=y+(top-y)*(i+.5)/9
  for j in range(8):
   p=lambda a:(x+.078*sin(a),yy+.106*cos(a),z+.031*sin(a)*(i%2))
   rod(p(j*TAU/8),p((j+1)*TAU/8),.021,BRASS,M,5)
 m.lathe(x,z,[(y-.566,.027),(y-.25,.194,BRASS,M),(y,.34,BONE,M),(y+.25,.14,BRASS,M)],12)
 rings(x,z,y+.093,.56*r,.68*r,'be966d')
 for j in range(n):
  a=j*TAU/n
  def p(q,h):return (x+r*q*cos(a),y+h,z+r*q*sin(a))
  lines=[p(.14,-.09),p(.36,-.28),p(.70,-.15),p(.89,.033),p(.97,.33)]
  # Subdivide the bronze S-profile with straight-safe, smooth swept segments.
  def cubic(k,t):
   p1,p2=lines[k:k+2]
   p0=lines[max(0,k-1)];p3=lines[min(len(lines)-1,k+2)]
   return tuple(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t*t*t) for a,b,c,d in zip(p0,p1,p2,p3))
  for k in range(4):
   for q in range(5):
    r0=.039+.010*sin(pi*(k+q/5)/4)
    rod(cubic(k,q/5),cubic(k,(q+1)/5),r0,'c69c6e',n=7)
  xx,yy,zz=lines[-1]
  m.lathe(xx,zz,[(yy-.070,.042),(yy-.010,.126,BRASS,M),(yy+.017,.138,'c4a180',M),(yy+.040,.12,BRASS,M),(yy+.058,.051,'d9bc9f',C),(yy+.239,.046,IVORY,C),(yy+.256,.04,'f7d0ac',C),(yy+.258,.012,'412834',C)],12)
  m.lathe(xx+.005,zz,[(yy+.255,.011),(yy+.268,.024,'d69e74',L),(yy+.291,.023,'ffecbd',L),(yy+.327,.014,'fff2d1',L),(yy+.363,0.,'ffe0a4',L)],10)
  for s in (-1,1):
   for q in range(9):
    def sc(k):
     t=k/8
     u=.47+.28*t
     ang=a+s*.125*sin(t*pi)
     return (x+r*u*cos(ang),y-.10+.154*sin(t*pi),z+r*u*sin(ang))
    if q<8: rod(sc(q),sc(q+1),.016,'bda180',M,5)

def wall(a,b,y,h,doors=(),kind='red'):
 dx,dz=b[0]-a[0],b[1]-a[1];d=hypot(dx,dz)
 m.frame(a[0],y,a[1],-atan2(dz,dx))
 t=STONE if kind!='red' else WALL
 tint='d4bdc6' if kind=='cream' else S
 left=0.
 for at,w,c in sorted(tuple(x) for x in doors)+[(d,0,h)]:
  q=at-w/2-left
  if q>.001:
   x=left+q/2;box(x,h/2,-.155,q,h,.31,tint,t);solid(x,h/2,-.155,q,h,.31)
   n=max(1,round(q/1.9))
   if kind=='red':
    for i in range(n):
     p=left+(i+.5)*q/n
     panel(p,.984,.018,q/n*.908,1.55,W,'b08486')
     if h>4.35:panel(p,2.66,.012,q/n*.858,1.43,WALL,S,'9d5b68')
   for yy,hh,pct,col,mm in ((.147,.27,.15,DARK,W),(h-.18,.19,.134,BONE,STONE)):
    box(x,yy,pct*.5-.01,q,hh,pct,col,mm,omit='B')
   if kind=='red':
    box(x,1.891,.058,q,.142,.145,DARK,W,omit='B')
    box(x,1.995,.073,q,.045,.116,BRASS,M,omit='B')
  if w:
   r=w*.5;top=c+r
   if h>top+.015:
    box(at,(top+h)*.5,-.155,w,h-top,.31,tint,t)
    solid(at,(top+h)*.5,-.155,w,h-top,.31)
   for i in range(18):
    a0,b0=i*pi/18,(i+1)*pi/18
    u,v=at+r*cos(a0),c+r*sin(a0);x,z=at+r*cos(b0),c+r*sin(b0)
    m.poly([(x,z,0),(u,v,0),(u,top,0),(x,top,0)],tint,t)
    m.poly([(x,z,-.31),(u,v,-.31),(u,v,0),(x,z,0)],BONE,STONE)
   m.ring(at,c,.043,r-.011,.139,.132,BONE,STONE,18,end=pi)
   m.ring(at,c,.084,r+.102,.028,.097,BRASS,M,18,end=pi)
   for s in (-1,1):
    box(at+s*(r+.069),c*.5,.084,.137,c,.298,BONE,STONE)
    box(at+s*(r+.076),.142,.112,.265,.283,.352,CAST,STONE)
   box(at,top+.043,.115,.201,.267,.132,BRASS,M)
  left=at+w/2
 m.frame()
def room(x0,x1,z0,z1,y,h,doors={},kind='red',t=STONE):
 slab(x0,x1,z0,z1,y,t);lid(x0,x1,z0,z1,y+h)
 sides=[((x0,z0),(x1,z0)),((x1,z0),(x1,z1)),((x1,z1),(x0,z1)),((x0,z1),(x0,z0))]
 for i,(a,b) in enumerate(sides):
  if doors.get(i)!=None or i not in doors:wall(a,b,y,h,doors.get(i,()),kind)
def fan(x,y,z,a,w=1.3,h=2.62):
 m.frame(x,y,z,a)
 r=w/2;cy=h-r
 P=[(-r,0),(r,0)]+[(r*cos(i*pi/16),cy+r*sin(i*pi/16)) for i in range(17)]
 m.poly([(x,y,.08) for x,y in P],S,GLASS,[((x+r)/w,1-y/h) for x,y in P])
 for s in (-1,1):box(s*(r+.048),cy/2,.097,.107,cy,.141,BONE,STONE)
 m.ring(0,cy,.134,r-.015,.117,.132,CAST,STONE,16,end=pi)
 m.ring(0,cy,.163,r-.011,.039,.070,BRASS,M,16,end=pi)
 box(0,-.05,.123,w+.28,.105,.21,BONE,STONE)
 m.frame()
def door(x,y,z,w,h,mode='wood'):
 d=.22;mm=M if mode=='iron' else W
 box(x,y+h/2,z,w,h,d,DARK,mm)
 for s in (-1,1):
  xx=x+s*w*.253;ww=w*.46
  box(xx,y+h/2,z+.083,ww,h-.046,.126,'805052',mm)
  for level,hh in ((.211,.337),(.645,.419),(.91,.096)):
   panel(xx,y+h*level,z+.153,ww*.86,h*hh,mm,'ad7f79')
  box(x+s*.15,y+h*.42,z+.214,.13,.49,.09,BRASS,M)
  m.ring(x+s*.148,y+h*.415,z+.273,.085,.025,.086,'c39d77',M,n=16)
  for at in (.17,.69,.928):
   box(x+s*(w*.5-.16),y+h*at,z+.206,.28,.09,.089,'5e4b52',M)
   m.disk(x+s*(w*.5-.09),y+h*at,z+.255,.019,BRASS,M,8)
def stairs(x,z0,z1,a,b,w,red=False):
 n=24
 for i in range(n):
  y=a+(b-a)*(i+.5)/n;z=z0+(z1-z0)*(i+.5)/n;q=(z1-z0)/n
  box(x,y-.10,z,w,.20,abs(q)+.004,S,W if red else STONE,omit='U')
  box(x,y-.035,z+(q*.50 if b<a else -q*.50),w+.031,.073,.054,BONE,STONE if not red else W)
  if red:carpet(x,z,w*.62,abs(q)*.97,y+.019,.26)
 points=[(x+s*w/2,y,z) for z,y in ((z0,a),(z1,b)) for s in (-1,1)]
 COLL.append(('convex',points+[(x,y-.44,z) for x,y,z in points],None,0.,None))
 for s in (-1,1):
  u=x+s*(w/2-.108)
  rod((u,a+1.05,z0),(u,b+1.05,z1),.057,'a06a56',W,7)
  for j in range(0,25,3):
   f=j/n;v=a+(b-a)*f;z=z0+(z1-z0)*f
   rod((u,v+.07,z),(u,v+1.03,z),.039,BRASS,M)
def rail(a,b,y):
 d=hypot(b[1]-a[1],b[0]-a[0]);m.frame(a[0],y,a[1],-atan2(b[1]-a[1],b[0]-a[0]))
 for h,s,t,c,ma in ((.09,.18,.164,DARK,W),(1.10,.097,.146,'9f7569',W),(1.027,.032,.154,BRASS,M)):
  box(d/2,h,0,d,s,t,c,ma)
 n=max(1,round(d/.39))
 for j in range(n):
  x=d*(j+.5)/n
  m.lathe(x,0,[(.16,.039),(.39,.05,'73504c',W),(.52,.063,BRASS,M),(.67,.047,'99716b',W),(1.07,.04,DARK,W)],6,False)
 for x in (.075,d-.071):
  box(x,.583,0,.182,1.17,.163,DARK,W)
  m.lathe(x,0,[(1.10,.099),(1.173,.114,BRASS,M),(1.263,.072,'a1766d',W),(1.331,.0,BRASS,M)],8)
 solid(d/2,.56,0,d,1.12,.164)
 m.frame()
def table(x,y,z,w,d):
 box(x,y+.893,z,w,.139,d,'a1756f',W)
 box(x,y+.803,z,w-.035,.055,d-.026,DARK,W)
 for s in (-1,1):
  for t in (-1,1):
   xx=x+s*(w*.5-.116);zz=z+t*(d*.5-.10)
   m.lathe(xx,zz,[(y,.077),(y+.153,.095,DARK,W),(y+.207,.057,BRASS,M),(y+.774,.062,'9c6f63',W),(y+.84,.103,DARK,W)],7)
 solid(x,y+.47,z,w,.94,d)
def pot(x,y,z,r,h,c='ba8d86'):
 m.lathe(x,z,[(y,.6*r),(y+.19*h,.81*r,c,C),(y+.46*h,r,c,C),(y+.7*h,.73*r,c,C),(y+.948*h,.43*r,BRASS,M),(y+h,.45*r,c,C)],9)


def ribs(x,y,z,w,h):
 for j in range(22):
  def p(a):return (x+w*cos(a),y+h*sin(a),z)
  p0,q=p(j*pi/22),p((j+1)*pi/22)
  rod(p0,q,.121,'98666c',W,7)
  rod((p0[0],p0[1]-.08,p0[2]-.064),(q[0],q[1]-.08,q[2]-.064),.026,BRASS,M,5)
def hall():
 room(-7.5,7.5,-15.,5.,0.,8.15,{0:[(7.5,4.4,3.74)],1:[(6.,4.,3.15)],3:[(14.,4.,3.15)]})
 m.frame(0,0,5,pi);door(0,0,.17,3.98,5.08);m.frame()
 carpet(0,-4.95,4.08,17.64,.024,5.65);rose(0,-4.42,.044,1.46)
 for s in (-1,1):
  for z in (-13.09,-4.34,1.64):fan(s*7.439,3.61,z,-s*pi/2,1.24,2.86)
  for z in (-14.18,-6.25,-.72,4.11):
   x=s*7.19
   m.lathe(x,z,[(0,.42),(.18,.42,CAST,STONE),(.32,.27,BONE,STONE),(.41,.24,BRASS,M),(6.11,.23,BONE,STONE),(6.42,.26,DARK,W),(6.63,.46,BONE,STONE)],10)
   solid(x,3.3,z,.59,6.6,.59)
  for z in (-12.16,-3.13,2.89):lamp(s*7.15,2.82,z,1.10,-s*pi/2)
 for z in (-14.46,-8.19,-1.21,4.24):ribs(0,6.42,z,7.18,1.54)
 for z in (-10.9,-.9):hanging(0,4.41,z,1.45,7.94,10)
 try:
  import scarlet_foyer_detail
 except ModuleNotFoundError as err:
  if err.name!='scarlet_foyer_detail':raise
 else:scarlet_foyer_detail.enrich(sys.modules[__name__])
 part('ScarletVestibule')

def wings():
 for s in (-1,1):
  a,b=sorted((s*7.5,s*15.5)); x=s*12.8; Y=4.5*s
  room(a,b,-13,-5,0,4.8,{0:[(x-a,3.6,2.69)],1 if s<0 else 3:None})
  carpet(s*11.47,-9.35,4.8,2.9,.025,1.2)
  for t in (-1,1):lamp(x+t*1.37,2.63,-12.62,.84)
  stairs(x,-13,-25,0,Y,3.6,s>0)
  lo=min(0.,Y);top=max(0.,Y)+3.85
  wall((x-1.8,-13),(x-1.8,-25),lo,top-lo,(), 'stone')
  wall((x+1.8,-25),(x+1.8,-13),lo,top-lo,(), 'red' if s>0 else 'stone')
  lid(x-1.92,x+1.92,-25,-13,top)
  for i,z in enumerate((-15.2,-19.51,-23.36)):
   y=(z+13)/-12*Y
   lamp(x-1.61,y+2.43,z,.81,pi/2)
 room(-16,-10,-34,-25,-4.5,4.62,{0:[(3.,4.6,2.25)],2:[(2.8,3.6,2.65)]},'stone')
 m.frame(-15.92,-4.50,-28.4,pi/2)
 door(0,0,.104,2.34,3.15);m.ring(0,2.27,.103,1.06,.158,.18,CAST,STONE,16,end=pi)
 m.frame()
 for z in (-31.5,-26.8):lamp(-10.32,-2.13,z,1.,-pi/2)
 room(9,16,-28,-25,4.5,3.85,{0:[(3.8,2.72,2.12)],2:[(3.2,3.6,2.03)]},t=W)
 lamp(9.22,6.75,-26.5,.83,pi/2);lamp(15.78,6.75,-26.5,.83,-pi/2)
 carpet(12.8,-26.48,2.3,2.81,4.523,1.1)
 scarlet_service_detail.corridors(sys.modules[__name__])
 # The mist now masks a solid iron threshold, not a pass-through wall.
 m.frame(-13,-4.5,-34)
 door(0,0,0,4.6,2.28,'iron')
 m.disk(0,2.25,0.,2.30,DARK,M,36)
 for r in (.66,1.42,2.12):m.ring(0,2.25,.074,r,.043,.066,BRASS,M,24,end=pi)
 for i in range(7):
  a=i*pi/6
  rod((0,2.25,.067),(2.26*cos(a),2.25+2.26*sin(a),.067),.029,BRASS,M,6)
 solid(0,2.29,0,4.64,4.65,.34)
 m.frame()
 part('ConnectingStairsAndLandings')
def book_open(x,y,z,w=.63,d=.45,a=0):
 m.frame(x,y,z,a)
 box(0,.033,0,w,.059,d,'633846',W)
 for s in (-1,1):
  m.poly([(0,.082,-d*.46),(0,.082,d*.46),(s*w*.46,.151,d*.46),(s*w*.46,.151,-d*.46)],'f0dcad',C,reverse=s==-1)
  for i in range(9):
   q=(i-4)*d*.087;rod((s*w*.083,.098,q),(s*w*.40,.146,q),.0045,'ac8278',C,4)
 m.frame()
def service():
 room(-2.2,2.2,-25,-15,0,5.37,{1:[(2.55,2.74,2.18)],2:None,3:[(6.,2.63,2.22)]})
 carpet(0,-20.45,2.61,8.87,.024,3.6)
 for z in (-16.52,-19.77,-22.91,-24.77):
  ribs(0.,3.98,z,2.08,1.18);lamp(1.98,2.62,z,.77,-pi/2)
 room(-10,-2.2,-25,-17.3,0,4.30,{1:None},'cream')
 table(-6.53,0,-21.13,1.32,2.54)
 for i in range(3):pot(-6.53,.97,-21.83+i*.66,.123,.28)
 lamp(-9.72,2.62,-21.,.96,pi/2)
 for zz,s in ((-24.56,1.),(-17.74,-1.)):
  box(-6.18,.68,zz,5.7,1.36,.72,'c5a5a1',W);solid(-6.18,.68,zz,5.7,1.36,.72)
  box(-6.18,1.38,zz,5.89,.13,.84,BONE,STONE)
  box(-6.18,2.63,zz,5.81,.088,.67,DARK,W)
  for i in range(10):
   x=-8.64+i*.549;m.frame(x,0,zz+s*.362,0. if s==1. else pi)
   panel(0,.67,0,.488,.83,W,S)
   box(0,.88,.087,.091,.047,.052,BRASS,M)
   m.frame()
  for y in (1.45,2.68):
   for i in range(8):pot(-8.59+i*.67,y,zz,R.uniform(.115,.203),R.uniform(.30,.42),R.choice(('a78783','bba095','855e59')))
 room(2.2,9.8,-35,-18.8,0,4.12,{3:[(3.62,2.74,2.18)]})
 fan(5.98,1.38,-34.88,0,1.70,2.48)
 carpet(5.97,-30.57,4.21,7.28,.023,2.42)
 for zz in (-33.28,-29.1,-25.4,-19.86):lamp(9.53,2.64,zz,.83,-pi/2)
 for z in (-30.44,-25.74):
  m.lathe(6.12,z,[(0,.39),(.124,.407,DARK,W),(.31,.18,BRASS,M),(.77,.19,DARK,W),(.84,1.14,'996475',W),(.98,1.176,'ba839a',WALL)],24)
  m.lathe(6.12,z,[(.53,1.04),(.67,1.17,'914567',WALL),(.95,1.165,'ac6d84',WALL),(.99,1.147,'b59399',WALL)],24)
  solid(6.12,.48,z,2.29,.96,2.29)
  pot(6.12,.982,z,.16,.33,'cab8b2')
  for j in range(5):
   a=j*TAU/5
   x,q=6.12+.72*cos(a),z+.72*sin(a)
   m.collar(x,q,.998,.148,.023,IVORY,C,12);pot(x,1.017,q,.080,.10,IVORY)
 hanging(5.95,2.79,-30.6,.77,4.08,6)
 scarlet_service_detail.service(sys.modules[__name__])
 m.frame(0,0,-24.76)
 door(0,0,0,3.02,3.49)
 for s in (-1,1):
  box(s*1.61,1.74,.051,.21,3.48,.28,BONE,STONE)
  lamp(s*1.71,2.55,-24.49,.88)
  m.frame(0,0,-24.76)
 m.disk(0.,3.43,.061,1.43,DARK,W,36)
 m.ring(0.,3.43,.135,1.39,.096,.14,BRASS,M,28,end=pi)
 for i in range(9):
  a=(i+.5)*pi/9
  rod((0,3.43,.098),(1.37*cos(a),3.43+1.37*sin(a),.098),.025,BRASS,M,6)
 solid(0,1.78,.038,3.27,3.56,.34)
 m.frame()
 part('GalleryKitchenAndTeaParlour')
BOOKS=('793f52','57384b','526579','5c795e','917348','9e574a','655a76','4b716c',
 '887679','9a7568','566064','713e54','386972','9a8480','634e4d')
def shelves(x,y,z,w,h,d,a=0.,rows=5):
 m.frame(x,y,z,a)
 box(0,h*.49,-d*.431,w,h,.132,DARK,W)
 for s in (-1,1):
  box(s*(w-.109)*.5,h*.491,0,.127,h,d,DARK,W)
  box(s*(w-.127)*.5,h*.48,d*.502,.059,h*.91,.076,'a16f66',W)
  box(s*(w-.127)*.5,h*.09,d*.55,.078,.226,.069,BRASS,M)
 for j in range(rows+1):
  yy=.153+j*(h-.332)/rows
  box(0,yy,0,w,.087,d,'8c6261',W)
  box(0,yy+.013,d*.519,w,.022,.05,'b38d5c',M)
  if j==rows:continue
  q=-w*.453;k=0
  while q<w*.453:
   bb=R.uniform(.113,.265);hh=R.uniform(.331,.538)
   if q+bb>w*.453:break
   at=q+bb*.5;zz=d*.5-R.uniform(.057,.154)
   box(at,yy+.048+hh*.5,zz-.132,bb,hh,.264,R.choice(BOOKS),C,omit='UB')
   if k%2:
    for h1 in (.16,.79):box(at,yy+.048+hh*h1,zz+.005,bb*.84,.022,.012,'c49b6b',M,omit='B')
   if k%7==0:box(at,yy+.06+hh*.46,zz+.008,bb*.62,.083,.018,'ceaa83',C,omit='B')
   q+=bb+R.uniform(.009,.049);k+=1
 box(0,h-.038,0,w+.17,.127,d+.15,DARK,W)
 box(0,h+.035,d*.012,w+.203,.064,d+.213,'946450',W)
 # Tiny period brass shelf labels with recessed cream index tabs.
 for xx in (-w*.35,w*.35):
  box(xx,.163,d*.558,.213,.082,.044,BRASS,M)
  box(xx,.167,d*.583,.147,.041,.012,'b7a185',C,omit='B')
 solid(0,h*.5,0,w,h,d)
 m.frame()
def library():
 y=-4.5;x=-13.;z=-47.5
 slab(-27,1.,-61,-34.,y)
 oct=[(-24.5,-61),(-1.5,-61),(1,-58.88),(1,-36.12),(-1.5,-34),(-24.5,-34),(-27,-36.12),(-27,-58.88)]
 for q,(a,b) in enumerate(zip(oct,oct[1:]+oct[:1])):wall(a,b,y,15.06,[(11.5,4.6,3.04)] if q==4 else (),'stone')
 for s in (-1,1):
  m.frame(-13+s*2.24,y,-34.27,-s*pi/2);door(s*1.02,.039,0.,2.02,3.04,'iron')
  solid(s*1.02,1.57,0.,2.02,3.15,.259);m.frame()
 # Two elevated galleries preserve previously delivered traversal layout.
 for yy in (0.,4.5):
  left=-36.21 if yy==0. else -50.0
  right=-51. if yy==0. else -37.09
  inn=-4.02 if yy==0. else -3.23
  slab(-26.67,-22.40,-56.72,left,yy,W,'bc989e');slab(-26.67,.67,-60.6,-56.72,yy,W,'bc989e');slab(inn,.67,-56.72,right,yy,W,'bc989e')
  for a,b in (((-22.42,left),(-22.42,-56.72)),((-22.42,-56.72),(inn,-56.72)),((inn,-56.72),(inn,right))):rail(a,b,yy)
  rail((-22.42,left),((-26.54 if yy==0 else -23.71),left),yy)
  rail(((-.88 if yy==0 else inn),right),(.55,right),yy)
 stairs(-2.45,-39,-51,y,0,3.14);stairs(-25.13,-38,-50,0,4.5,2.83,True)
 for xx,z0,z1,a,b in ((-4.02,-39,-51,y,0),(-.88,-39,-51,y,0),(-26.55,-38,-50,0,4.5),(-23.72,-38,-50,0,4.5)):
  p=[(xx+s*.052,h,z) for z,h in ((z0,a),(z1,b)) for s in (-1,1)]
  COLL.append(('convex',p+[(x0,y0+1.04,z0) for x0,y0,z0 in p],None,0,None))
 for yy in (-4.5,0.,4.5):
  for side in (-1,1):
   cx=-26.44 if side<0 else .455
   for zz in (-57.32,-54.22,-51.12,-48.02,-44.92,-41.82,-38.72):
    if (yy==0 and (side>0 and zz>-51 or side<0 and zz>=-51.2)) or (yy==4.5 and side<0 and zz>-50):continue
    shelves(cx,yy,zz,2.94,3.73,.80,-side*pi/2)
  for xx in (-22.2,-18.31,-14.42,-10.53,-6.64,-2.76):shelves(xx,yy,-60.35,3.46,3.76,.84)
 for xx in (-19.83,-6.03):
  for zz in (-53.16,-47.49,-41.82):
   shelves(xx,y,zz,3.92,3.63,.78,pi/2);shelves(xx-.56,y,zz,3.92,3.63,.78,-pi/2)
 # Overhead fluted vault joins exact wall edges and genuinely glazed center.
 outer=[]
 for a,b in zip(oct,oct[1:]+oct[:1]):
  for i in range(8):
   t=i/8;outer.append((a[0]*(1-t)+b[0]*t,9.89,a[1]*(1-t)+b[1]*t))
 def inner(p):
  a=atan2(p[2]-z,p[0]-x)
  return (x+4.042*cos(a),10.62,z+4.042*sin(a))
 for i,(a,b) in enumerate(zip(outer,outer[1:]+outer[:1])):
  c,d=inner(b),inner(a)
  m.poly([a,b,c],('a99baa' if i%2 else 'b3a1af'),STONE)
  m.poly([a,c,d],('a99baa' if i%2 else 'b3a1af'),STONE)
  if i%4==0:
   rod(a,d,.118,'8e6669',W,7);rod((a[0],a[1]-.09,a[2]),(d[0],d[1]-.09,d[2]),.031,BRASS,M,5)
 for i in range(64):
  def P(k):return (x+4.044*cos(k*TAU/64),10.62,z+4.044*sin(k*TAU/64))
  m.poly([(x,10.62,z),P(i),P(i+1)],('8d96b6','8e8cac','b3a2b3','a69aab')[(i//8)%4],O)
 for r in (.702,1.564,1.872,2.795,3.795,3.99):
  rings(x,z,10.558,r-.059,r+.059,DARK,M,True,60)
  rings(x,z,10.548,r-.012,r+.012,BRASS,M,True,60)
 for i in range(6):
  a=i*TAU/6;rod((x,10.525,z),(x+4.05*cos(a),10.525,z+4.05*sin(a)),.063,DARK,W,7)
 solid(x,10.85,z,28.,.39,27.)
 for zz in (-43.85,-53.55):
  hanging(x,3.86,zz,1.69,10.50,12)
  zt=zz-2.20; table(x,y,zt,2.46,1.23);book_open(x+.1,y+.975,zt)
  for j in range(6):box(x-.788,y+.997+j*.068,zt+.043*sin(j),.392,.064,.351,BOOKS[j],C)
  m.lathe(x+.852,zt-.19,[(y+.966,.102),(y+1.03,.15,BRASS,M),(y+1.58,.037,BRASS,M),(y+1.66,.28,'a97566',M),(y+1.83,.141,'e7c3a4',L)],14)
 carpet(x,-38.80,3.42,7.13,y+.022,3.);rose(x,z,y+.039,3.95)
 for s in (-1,1):
  xx=-26.72 if s<0 else .72
  for zz in (-57.8,-52.9,-48.1,-43.1,-38.18):
   m.frame(xx,8.13,zz,-s*pi/2)
   m.ring(0,1.03,.105,.552,.087,.113,CAST,STONE,12,end=pi)
   m.ring(0,1.03,.138,.632,.019,.114,BRASS,M,12,end=pi)
   for t in (-1,1):box(t*.588,.52,.132,.081,1.11,.136,BONE,STONE)
   box(0,.016,.155,1.27,.093,.283,BONE,STONE);m.frame()
  for zz in (-36.83,-44.22,-51.72,-57.91):lamp(xx-s*.35,-1.88,zz,.84,-s*pi/2)
 part('VoileGreatLibrary')


def coffin(x,y,z,a,rich):
 m.frame(x,y,z,a)
 pts=[(-.39,-1.075),(.39,-1.075),(.602,-.49),(.418,1.13),(-.418,1.13),(-.602,-.49)] if rich else [(-.279,-1.),(.279,-1),(.465,-.459),(.307,1.058),(-.307,1.058),(-.465,-.459)]
 col='9a6763' if rich else '473343'
 for (h,j,lo,hi,c) in [(0,.279,.89,1.,col),(.279,.342,1.,1.041,DARK),(.342,.421,1.039,.985,col)]:
  for i,(x,z) in enumerate(pts):
   u,v=pts[(i+1)%6]
   m.poly([(x*lo,h,z*lo),(u*lo,h,v*lo),(u*hi,j,v*hi),(x*hi,j,z*hi)],c,W,reverse=True)
 m.poly([(x*.985,.421,z*.985) for x,z in pts],col,W,reverse=True)
 for i,(x,z) in enumerate(pts):
  u,v=pts[(i+1)%6]
  rod((x*.972,.429,z*.972),(u*.972,.429,v*.972),.018,BRASS if rich else '826f70',M,5)
 if rich:rose(0.,0.,.436,.35)
 m.frame()
def curtain(x,y,z,sx,sz,ivory=False):
 # Volumetric bevelled pleats with varying folds; tied back above solid tassels.
 n=23;w=.88 if ivory else .69
 top=y+2.98
 def pt(f,drop,k):
  zx=z+sz*w*f
  xoff=x+sx*(.104+.061*cos(f*TAU*5.68)+.058*sin(pi*drop)) if not k else x+sx*(.019+.021*cos(f*TAU*5.68))
  v=(2.36-1.19*f+ .162*sin(f*pi))*drop
  return (xoff,top-v,zx+.038*sin(f*TAU)*drop)
 for j in range(n):
  a,b=j/n,(j+1)/n
  col=R.choice(('e4d4ce','dfc7cb','d8c2c7','c0aeb7')) if ivory else R.choice(('9d4d70','923858','a44f75','a54467','b16585'))
  for k in range(4):
   v,u=k/4,(k+1)/4
   A,B,C1,D=[pt(*q,False) for q in ((a,v),(b,v),(b,u),(a,u))]
   m.poly([A,B,C1],col,C);m.poly([A,C1,D],col,C)
   m.poly([C1,B,A],col,C);m.poly([D,C1,A],col,C)
  E,F=pt(a,1.,False),pt(b,1.,False)
  rod(E,F,.016,'c6ac9d' if ivory else BRASS,M,5)
  if j%3==0:
   rod(E,(E[0],E[1]-.078,E[2]),.017,'bba394' if ivory else BRASS,M,5)
def bedroom(rich):
 if rich:
  x0,x1,z0,z1,y=7.8,17.8,-39.,-28.,4.5
  x,z=13.07,-35.61
  room(x0,x1,z0,z1,y,4.18,{2:[(5.,2.72,2.12)]},t=W)
  fan(17.62,5.84,-36.75,-pi/2,1.37,2.52)
  fan(7.93,5.84,-35.8,pi/2,1.38,2.52)
 else:
  x0,x1,z0,z1,y=-25.38,-16.04,-32.81,-24.65,-4.5
  x,z=-21.98,-29.19
  room(x0,x1,z0,z1,y,4.26,kind='stone')
 scarlet_bed_detail.ceiling(sys.modules[__name__],x0,x1,z0,z1,y,4.18 if rich else 4.26,rich)
 carpet(x+.25,z+1.12,5.14,6.15,y+.026,2.14)
 k=1.0 if rich else .868
 slab(x-1.55,x+1.55,z-2.11*k,z+2.11*k,y+.535,W,'b18889',False)
 scarlet_bed_detail.bedding(sys.modules[__name__],x,y,z,k,rich)
 solid(x,y+.43,z,3.11,.86,4.23*k)
 for s in (-1,1):
  scarlet_bed_detail.cushion(sys.modules[__name__],x+s*.65,y+.924,z-1.438*k,s,rich)
  for d in (-1,1):
   xx=x+s*1.548;zz=z+d*2.111*k
   m.lathe(xx,zz,[(y,.158),(y+.32,.173,DARK,W),(y+.40,.094,BRASS,M),(y+2.66,.091,'90606b',W),(y+2.87,.133,BRASS,M),(y+3.111,.199,DARK,W),(y+3.297,.099,BRASS,M)],9)
   solid(xx,y+1.54,zz,.28,3.08,.28)
   curtain(xx,y,zz,-s,-d,not rich)
 for s in (-1,1):
  zz=z+s*2.13*k;xx=x+s*1.61
  panel(x,y+3.077,zz,3.252,.242,WALL,'b48395' if rich else 'cdbaca',BRASS)
  rod((x-1.64,y+3.001,zz),(x+1.64,y+3.001,zz),.043,BRASS,M,7)
  rod((xx,y+3.041,z-2.13*k),(xx,y+3.041,z+2.13*k),.053,BRASS,M,7)
  for i in range(24):
   X=x+3.19*(i/23-.5);d=y+2.946-.074*sin(i*1.141)
   rod((X,d+.09,zz),(X,d-.066,zz),.013,'cfab87' if rich else 'bea79c',M,5)
 box(x,y+3.133,z,3.274,.235,4.43*k,'a88091' if rich else 'c4b6bd',WALL)
 coffin(x+.158,y+.874,z+.17,.35 if rich else -.079,rich)
 xx=x-2.37
 table(xx,y,z-1.11,1.044,.986)
 pot(xx,y+.967,z-1.16,.149,.35,'ac827a')
 book_open(xx+.20,y+.973,z-.93,.27,.219,.105)
 lamp(x0+.3,y+2.18,z+.1,1.,pi/2);lamp(x1-.29,y+2.22,z-1.92,1.,-pi/2)
 if rich:
  x,z=16.27,-32.81
  box(x,y+.423,z,.95,.848,1.58,DARK,W);solid(x,y+.423,z,.95,.848,1.58)
  m.frame(x-.471,y,z,-pi/2)
  panel(0.,.445,.035,1.47,.59,W,'ac8a93')
  box(0.,.496,.099,.28,.04,.073,BRASS,M)
  m.frame()
  part('ScarletNightChamber')
 else:
  m.frame(-16.24,y,-28.4,-pi/2);door(0,0,.038,2.34,3.15);m.frame()
  part('FlandreSealedChamber')
def lock():
 m.frame(12.8,4.5,-28.,0.)
 door(0,0,.067,2.714,2.72)
 m.disk(0,2.37,.133,1.21,'814252',W,n=36)
 m.ring(0,2.37,.173,.94,.127,.09,BRASS,M,32,end=pi)
 solid(0,1.76,0.,2.714,3.516,.201,'RemiliaDoor')
 m.frame();part('RemiliaDoorMesh')

def encode(path,zones):
 oldB,oldV=len(m.binary),len(m.views)
 m.accessors.clear()
 def ac(view,typ,dt,c,o=0,**kw):
  m.accessors.append(dict(bufferView=view,componentType=dt,count=c,type=typ,byteOffset=o,**kw))
  return len(m.accessors)-1
 meshes=[]
 total=0
 for name,parts in zones:
  prim=[];tri=0
  for material,(v,i,_) in parts.items():
   A=np.array(v,dtype=np.float32);P=A[:,:3]
   assert np.isfinite(A).all()
   K=np.zeros((len(A),36),dtype=np.uint8)
   K[:,:32]=np.ascontiguousarray(A[:,:8],dtype='<f4').view('u1').reshape(-1,32)
   K[:,32:]=A[:,8:]
   view=m.block(K.tobytes(),34962);m.views[view]['byteStride']=36
   attr=dict(POSITION=ac(view,'VEC3',5126,len(v),min=P.min(axis=0).tolist(),max=P.max(axis=0).tolist()),
     NORMAL=ac(view,'VEC3',5126,len(v),12),TEXCOORD_0=ac(view,'VEC2',5126,len(v),24),
     COLOR_0=ac(view,'VEC4',5121,len(v),32,normalized=True))
   sel=np.asarray(i).reshape(-1,3)
   B=P[sel]; area=(np.cross(B[:,1]-B[:,0],B[:,2]-B[:,0])**2).sum(1)
   positive=sel[area>1.e-15].ravel()
   short=len(v)<65535;idx=m.block(positive.astype('<u2' if short else '<u4').tobytes(),34963)
   prim.append(dict(attributes=attr,indices=ac(idx,'SCALAR',5123 if short else 5125,len(positive)),material=material))
   tri+=len(positive)//3
  total+=tri
  meshes.append(dict(name=name,primitives=prim))
  print(name,tri,len(prim))
 doc=dict(asset={'version':'2.0','generator':'Touhou Travel • Scarlet Mansion interior baker'},
          scenes=[dict(nodes=list(range(len(meshes))))],scene=0,
          nodes=[dict(name=q['name'],mesh=i) for i,q in enumerate(meshes)],
          meshes=meshes,materials=m.materials,images=m.images,textures=m.textures,
          samplers=[dict(magFilter=9729,minFilter=9987,wrapS=10497,wrapT=10497)],
          accessors=m.accessors,bufferViews=m.views,buffers=[dict(byteLength=len(m.binary))])
 # Do not duplicate the mansion's texture atlas in the independent lock mesh.
 doc=deepcopy(doc)
 active_materials=sorted({p['material'] for q in doc['meshes'] for p in q['primitives']})
 mi={old:new for new,old in enumerate(active_materials)}
 doc['materials']=[doc['materials'][i] for i in active_materials]
 for q in doc['meshes']:
  for p in q['primitives']: p['material']=mi[p['material']]
 refs=[]
 for q in doc['materials']:
  refs.extend(q[key] for key in ('normalTexture','emissiveTexture','occlusionTexture') if key in q)
  refs.extend(v for key,v in q['pbrMetallicRoughness'].items() if key.endswith('Texture'))
 active_tex=sorted({r['index'] for r in refs})
 ti={old:new for new,old in enumerate(active_tex)}
 doc['textures']=[doc['textures'][i] for i in active_tex]
 active_img=sorted({q['source'] for q in doc['textures']})
 ii={old:new for new,old in enumerate(active_img)}
 doc['images']=[doc['images'][i] for i in active_img]
 for q in doc['textures']: q['source']=ii[q['source']]
 for r in refs: r['index']=ti[r['index']]
 refs=[*doc['accessors'],*doc['images']]
 active_views=sorted({r['bufferView'] for r in refs})
 vi={old:new for new,old in enumerate(active_views)}
 doc['bufferViews']=[doc['bufferViews'][i] for i in active_views]
 payload=bytearray()
 for q in doc['bufferViews']:
  payload.extend(b'\0'*(-len(payload)%4))
  offset=q.get('byteOffset',0)
  q['byteOffset']=len(payload)
  payload.extend(m.binary[offset:offset+q['byteLength']])
 for r in refs: r['bufferView']=vi[r['bufferView']]
 doc['buffers'][0]['byteLength']=len(payload)
 chunk=json.dumps(doc,separators=(',',':')).encode();chunk+=b' '*(-len(chunk)%4)
 binary=bytes(payload)+b'\0'*(-len(payload)%4)
 path.write_bytes(struct.pack('<4sIIII',b'glTF',2,28+len(chunk)+len(binary),len(chunk),0x4e4f534a)+chunk+
                  struct.pack('<I4s',len(binary),b'BIN\0')+binary)
 print(path.name,path.stat().st_size,total)
 del m.binary[oldB:];del m.views[oldV:];m.accessors.clear()
def vec(p):return 'Vector3('+', '.join(f'{x:.8g}' for x in p)+')'
def scene():
 sub,nodes=[],[]
 shapes={}
 def fmt(p):return ', '.join(f'{x:.8g}' for x in p)
 for i,(kind,at,data,yaw,label) in enumerate(COLL):
  name=shapes.get(data)
  if not name:
   name=f'Collider_{i}'
   if data:shapes[data]=name
   sub+=([f'[sub_resource type="BoxShape3D" id="{name}"]',f'size = {vec(data)}',''] if kind=='box'
      else [f'[sub_resource type="ConvexPolygonShape3D" id="{name}"]',f'points = PackedVector3Array({fmt([v for p in at for v in p])})',''])
  nodes += [f'[node name="Shape_{i}" type="CollisionShape3D" parent="{label or "InteriorStatics"}"]',f'shape = SubResource("{name}")']
  if data:
   nodes.append(f'position = {vec(at)}')
   if yaw:nodes.append(f'rotation = Vector3(0, {yaw:.8g}, 0)')
  nodes+=['']
 head=[f'[gd_scene load_steps={len(sub)//3+4} format=3]','']
 prefix='res://architecture/scarlet_interior/'
 for id,n in (('1_art','scarlet_interior'),('2_door','remilia_door')):
  head.append(f'[ext_resource type="PackedScene" path="{prefix+n}.glb" id="{id}"]')
 head.append('[ext_resource type="Script" path="res://scripts/interior/scarlet_materials.gd" id="3_materials"]')
 root=['[node name="ScarletInteriorSet" type="Node3D"]','',
       '[node name="Architecture" parent="." instance=ExtResource("1_art")]','script = ExtResource("3_materials")','']
 for q in ('InteriorStatics','RemiliaDoor'):
  root.extend([f'[node name="{q}" type="StaticBody3D" parent="."]','collision_layer = 1','collision_mask = 0',''])
 root+=['[node name="DoorMesh" parent="RemiliaDoor" instance=ExtResource("2_door")]','']
 markers=[
 ('PlayerSpawn',(0,0,2.4),(0,0,-1)),('ExitPoint',(0,0,4.15),(0,0,6)),
 ('FeastPoint',(0,0,-24.),(0,0,-25.)),('LibraryPoint',(-13,-4.5,-33.1),(-13,-4.5,-36)),('FlandrePoint',(-14.85,-4.5,-28.4),(-16,-4.5,-28.4)),
 ('RemiliaPoint',(12.8,4.5,-27.25),(12.8,4.5,-29)),('TeaPoint',(3.25,0,-22.45),(6,0,-23)),('KitchenPoint',(-3.25,0,-21),(-6,0,-21)),
 ('HallCamera',(0,1.59,3.6),(0,3.2,-10.8)),('LibraryCamera',(-13,-2.75,-35.36),(-13,1.37,-49.3)),
 ('LibraryGalleryCamera',(-25.,5.84,-52.2),(-12.,.5,-50.1)),('RemiliaCamera',(12.8,6.15,-28.8),(13.4,6.34,-35.9)),
 ('TeaCamera',(4.1,1.58,-22.65),(6.,1.65,-30.7)),('KitchenCamera',(-3.32,1.58,-20.59),(-7.4,2.02,-21.84)),
 ('FlandreCamera',(-17.53,-2.92,-26.31),(-22.2,-3.36,-29.79))]
 for name,p,q in markers:
  u,v,w=(b-a for a,b in zip(p,q))
  r=atan2(v,hypot(u,w)),atan2(-u,-w),0.
  nodes.extend([f'[node name="{name}" type="Marker3D" parent="."]',f'position = {vec(p)}',f'rotation = {vec(r)}',''])
 (OUT/'scarlet_interior.tscn').write_text('\n'.join(head+['']+sub+root+nodes).rstrip()+'\n')
 print(len(COLL),'static shapes;',len(markers),'markers')
if __name__=='__main__':
 hall();wings();service()
 # Advance the old baker's deterministic RNG without keeping the retired room.
 n=len(COLL);library();del COLL[n:];ZONES.pop()
 bedroom(True);bedroom(False);lock()
 encode(OUT/'scarlet_interior.glb',ZONES[:-1])
 encode(OUT/'remilia_door.glb',ZONES[-1:])
 scene()
