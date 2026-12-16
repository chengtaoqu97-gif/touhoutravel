"""Craft furniture and period architectural trim; no dependencies outside the baker."""
from math import pi, sin, cos, sqrt, exp
def corridors(b):
 m=b.m
 for s in (-1,1):
  for z in (-6.3,-8.3,-10.35):
   x=s*14.9
   m.frame(x,0,z,-s*pi/2)
   b.panel(0,2.23,.01,1.15,1.82,b.WALL,'ad7b84','d3a36f')
   for i in range(24):
    p=lambda k,r:(r*cos(k*pi/12),2.34+r*sin(k*pi/12),.101)
    b.rod(p(i,.368),p(i+1,.368),.016,'a9795c',b.M,5)
   for i in range(8):
    a=i*pi/4
    p=lambda r,t:(r*cos(a+t),2.34+r*sin(a+t),.109)
    m.poly([p(.08,0),p(.19,.18),p(.35,0),p(.19,-.18)],'d1aa86' if i%2 else '784956',b.M)
   m.frame()
 for i,z in enumerate((-15.72,-18.67,-21.46,-23.62)):
  for s in (-1,1):
   y=s*(z+13)/-12*4.5
   b.ribs(s*12.8,y+2.03,z,1.67,1.12)
   for k in (-1,1):
    x=s*12.8+k*1.67
    for h,w,c in [(y+.16,.23,'7e5a68'),(y+.281,.21,'b08b87'),(y+1.13,.135,'a17b80'),(y+2,.235,'baa1a1')]:
     b.box(x,h,z,w,.135 if h!=y+1.13 else 1.71,.192,c,b.STONE)
def service(b):
 m=b.m;rod=b.rod;box=b.box
 # Suspended polished and patinated copper cookware and articulated handles.
 copper=m.material('Kitchen • hammered copper and blued rim',rough=.31,metal=.54)
 glass=m.material('Tea • hand-glazed porcelain',rough=.26)
 onyx=m.material('Tea • gilded tea service',rough=.31,metal=.46)
 for z,s in [(-24.11,1),(-18.11,-1)]:
  for q in (2.0, 2.28):
   rod((-9.12,q,z),(-3.02,q,z),.024,'69616d',b.M,7)
  for i in range(10):
   x=-8.9+i*.59
   rod((x,2.28,z),(x,1.90,z),.022,'795b55',b.M,7)
   m.frame(x,1.59,z+.014*s,0 if s>0 else pi)
   r=.149+.022*(i%4)
   for j in range(20):
    def pt(k,rr,h): return (rr*cos(k*2*pi/20),rr*sin(k*2*pi/20),h)
    P=[pt(j,.045,.072),pt(j+1,.045,.072),pt(j+1,r,.021),pt(j,r,.021)]
    m.poly(P,['b27c60','80605f','ab6d57'][(i+j)%3],copper,reverse=True)
    rod(pt(j,r,.022),pt(j+1,r,.022),.013,'bb8d6d',copper,5)
   rod((0,r*.75,0),(0,.51,.035),.031,'594650',b.M,7)
   m.frame()
 # Visible timber ceiling joints along hearth and dining room.
 from scarlet_bed_detail import ceiling
 ceiling(b,-10,-2.2,-25,-17.3,0.,4.30,False)
 ceiling(b,2.2,9.8,-35,-18.8,0.,4.12)
 # Produce board, pastries and high-backed upholstered chairs.
 box(-6.53,.974,-21.18,.57,.061,.42,'956753',b.W)
 for j in range(5):
  m.lathe(-6.73+j*.095,-21.16,[(1.005,.045),(1.07,.068,'a75b3f',b.C),(1.104,.053,'a95c45',b.C),(1.115,0.,'d1a165',b.C)],10)
 for z in (-30.44,-25.74):
  for j in range(5):
   a=j*2*pi/5
   x,q=6.12+1.61*cos(a),z+1.61*sin(a)
   if x<4.45: continue
   m.frame(x,0,q,-a-pi/2)
   box(0,.466,0,.49,.084,.45,'865847',b.W)
   m.lathe(0,0,[(.48,.21),(.514,.27,'ab526c',b.WALL),(.553,.235,'a86c7b',b.WALL),(.563,0,'a86c7b',b.WALL)],14)
   for sx in (-1,1):
    for sz in (-1,1):
     m.lathe(sx*.195,sz*.17,[(0,.032),(.07,.046,'8b5a56',b.W),(.36,.036,'a37366',b.W),(.478,.044,'885b56',b.W)],8)
    rod((sx*.215,.45,-.203),(sx*.221,1.09,-.242),.042,'9c634d',b.W,8)
    m.lathe(sx*.221,-.242,[(1.075,.045),(1.113,.054,'bc8a69',b.M),(1.160,.026,'a47558',b.M),(1.191,0.,'ad735e',b.M)],9)
   for i in (-1,0,1):
    rod((.12*i,.61,-.207),(.116*i,1.037,-.239),.027,'b47f66',b.W,8)
   box(0,1.02,-.232,.474,.065,.080,'bc8868',b.W)
   m.frame()
   b.solid(x,.55,q,.43,1.10,.37)
  for i in range(6):
   a=i*2*pi/6
   x,q=6.12+.36*cos(a),z+.36*sin(a)
   m.lathe(x,q,[(.986,.058),(.999,.088,'d3b8b3',glass),(1.012,.062,'c5a3a5',glass),(1.019,.045,'e0c0b6',glass)],17)
   m.lathe(x,q,[(1.016,.038),(1.039,.046,'e1c9be',glass),(1.106,.064,'d8bcb4',glass),(1.111,.061,'d1a15e',onyx),(1.108,.052,'dbbdb4',glass),(1.038,.030,'82574e',glass)],15)
  for v in (-1.,1.):
   rod((6.12,1.14,z+.10*v),(6.12,1.4,z+.28*v),.036,'daba91',onyx,9)
 # Linen drying rails and neatly stacked ceramic bowls on the safer far wall.
 for i in range(6):
  x=-9.15+i*.494
  for k in range(4-(i%2)):
   y=1.45+k*.077
   m.lathe(x,-24.66,[(y,.101),(y+.036,.147,['c5ae9f','ab9daa','a9a4b0'][i%3],glass),(y+.063,.178,'d6c0ab',glass),(y+.070,.169,'c39e6f',b.M),(y+.029,.095,'bcaa9e',glass)],17)
