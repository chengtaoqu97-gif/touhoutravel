"""Reproducible details for the game's true-geometry foyer, in local metres.
No external textures; no changes to walkable floor or door clearances.
"""
import math
import numpy as np
from PIL import Image,ImageDraw
pi=math.pi
tau=math.tau
sin=math.sin
cos=math.cos

def enrich(b):
 m=b.m; box=b.box; rod=b.rod
 gilt='d5a66f'; shadow='6e4352'; ivory='d7b8ae'; lip='a47372'
 walnut='7f4045'; iron='6a5767'
 # Original damask velvet, with real articulated pleats and gold piping. A
 # quiet deep crimson body, so it reads as fabric rather than bright signage.
 n=512; v,u=np.mgrid[0:n,0:n]/n
 fine=.4*np.sin(u*1591)*np.sin(v*1425)
 flicker=b.f*.63+fine
 im=Image.new('RGB',(n,n),'#682034');d=ImageDraw.Draw(im)
 for i in range(-1,5):
  for j in range(-1,5):
   x=128*i+64*(j%2);y=128*j
   for s in (-1,1):
    for q in (-1,1):
     d.polygon([(x,y),(x+s*12,y+q*19),(x+s*6,y+q*48),(x+s*23,y+q*27),(x+s*36,y+q*24),(x+s*15,y+q*7)],'#81324b', '#873852',1)
   d.ellipse((x-9,y-9,x+9,y+9),'#8c3d52','#9a4957',1)
 velvet=m.material('Foyer • woven crimson silk damask',np.asarray(im)+flicker[:,:,None]*4.0,rough=.88)
 # Soft flowing veins and non-repeating slab tint; matte enough not to feel
 # like a mirror. Surface grain is seen at walking camera height.
 warp=u*.73+v*.41+.08*np.sin(v*6*pi)+.046*np.sin((u-v)*13*pi)+b.f*.008
 vein=np.exp(-((np.sin(warp*43.)+.21)/.071)**2)*.19
 sub=np.exp(-((np.sin(warp*43.)-.05)/.18)**2)*.075
 ombre=.88+b.f*.04+vein-sub
 pearl=m.material('Foyer • honed Botticino and rose calcite',ombre[:,:,None]*[209,189,184],rough=.46)
 m.tiling[pearl]=2.18
 # Real tesserae on both sides of the runner, held below the studded trim.
 for i in range(12):
  for j in range(8):
   for s in (-1,1):
    x=s*(2.25+j*.59);z=4.07-i*1.628
    if abs(x)>6.65: continue
    col=['efdace','e2cfc6','e7d7d6','efd6cf'][(i*3+j*5+i*j)%4]
    box(x,.004,z,.583,.017,1.619,col,pearl)
 for s in (-1,1):
  for x,w,c,material in [(2.18,.044,gilt,b.M),(2.23,.036,'493346',b.C),(6.87,.16,ivory,pearl),(6.99,.055,gilt,b.M)]:
   box(x*s,.020,-4.98,w,.015,18.29,c,material)
  for z in (-13.20,-4.14,1.68):
   # Drape short of the floor so the lower walnut wainscot still emerges.
   xwall=s*7.05
   top=6.70; zspan=1.39
   rod((xwall,top,z-zspan-.22),(xwall,top,z+zspan+.22),.035,gilt,b.M,9)
   for u0 in (-zspan-.22,zspan+.22):
    xx=xwall;zz=z+u0
    m.lathe(xx,zz,[(top-.061,.029),(top-.035,.083,gilt,b.M),(top,.102,gilt,b.M),(top+.04,.074,gilt,b.M),(top+.086,.011,gilt,b.M)],11)
   for t in (-1,1):
    nx,ny=24,20
    def fold(i,j):
     u=i/nx;v=j/ny
     ease=(1-cos(pi*min(1.,v/.78)))*.5
     wav=sin(u*tau*5.4+v*1.7)
     zs=z+t*(.42+(.86-.51*ease)*u+.39*ease-.14*v*v)
     xx=xwall-s*(.17+wav*(.066+.055*v)+.09*sin(v*pi))
     yy=top-v*(4.25+.09*cos(u*pi))+.026*sin(u*9*pi)*v**4
     return (xx,yy,zs)
    for i in range(nx):
     for j in range(ny):
      P=[fold(i,j),fold(i+1,j),fold(i+1,j+1),fold(i,j+1)]
      uv=[(i/nx,j/ny),((i+1)/nx,j/ny),((i+1)/nx,(j+1)/ny),(i/nx,(j+1)/ny)]
      tone=int(255*(.86+.14*sin((i+.5)/nx*pi)**2))
      col=f'{tone:02x}'*3
      m.poly(P,col,velvet,uv,reverse=(s*t>0))
    for i in range(nx):
     rod(fold(i,ny),fold(i+1,ny),.016,gilt,b.M,5)
    for j in range(ny): rod(fold(0,j),fold(0,j+1),.009,'b27e59',b.M,5)
    # Braided tieback + free-hanging tassel.
    p=fold(2,15);q=fold(nx-1,15)
    for i in range(16):
     def braid(a,j):
      k=j/16.;W=(.025*sin(tau*k*6+a),.032*cos(tau*k*6+a))
      return (xwall-s*(.28+.18*sin(pi*k))+W[0],p[1]-.14*sin(pi*k)+W[1],p[2]+(q[2]-p[2])*k)
     for a in (0,pi): rod(braid(a,i),braid(a,i+1),.014,gilt,b.M,5)
    xx=xwall-s*.28
    m.lathe(xx,p[2],[(p[1]-.56,.031),(p[1]-.49,.066,gilt,b.M),(p[1]-.27,.052,gilt,b.M),(p[1]-.21,.029,'8e5b4d',b.M),(p[1]-.15,.029,gilt,b.M)],12)
 # Ceiling fields, layers of wood trim and gilded bosses, not just flat planes.
 for z in (-12.4,-5.15,1.48):
  for x in (-4.65,0,4.65):
   w,d=3.6,3.21
   box(x,8.006,z,w,.16,d,shadow,b.W)
   for s in (-1,1):
    for h,pad,k,col,mat in [(7.895,0,.13,shadow,b.W),(7.844,.13,.050,gilt,b.M),(7.821,.19,.092,lip,b.W)]:
     box(x+s*(w*.5-pad),h,z,k,.066,d-2*pad,col,mat)
     box(x,h,z+s*(d*.5-pad),w-2*pad,.066,k,col,mat)
   b.rings(x,z,7.912,.38,.42,gilt,b.M,down=True)
   for i in range(12):
    a=i*tau/12
    p=lambda r,t=0: (x+r*cos(a+t),7.91,z+r*sin(a+t))
    m.poly([p(.12),p(.27,.10),p(.38),p(.27,-.10)],gilt if i%2 else '886056',b.M,reverse=True)
 # Fluted front portal pilasters and hand-carved archivolt; same clear opening.
 for s in (-1,1):
  x=s*2.62;z=-14.76
  for yy,hh,w,d,col,mat in [(.105,.21,.64,.46,shadow,b.STONE),(.267,.114,.60,.44,ivory,pearl),(.357,.053,.53,.43,gilt,b.M),(3.54,.11,.54,.45,ivory,pearl),(3.66,.14,.71,.54,lip,pearl),(3.77,.07,.73,.57,gilt,b.M)]:
   box(x,yy,z,w,hh,d,col,mat)
  box(x,1.95,z,.48,3.15,.39,ivory,pearl)
  for i in range(7):
   dx=(i-3)*.061
   rod((x+dx,.404,z+.201),(x+dx,3.47,z+.201),.024,('c6a3a3' if i%2 else 'b89699'),pearl,7)
 for i in range(23):
  a=(i+.50)*pi/23
  p=lambda rad: (rad*cos(a),3.749+rad*sin(a),-14.525)
  rod(p(2.28),p(2.44),.025,gilt,b.M,7)
 # Mantled crest and rose-shaped inlays occupy the bay over the open arch.
 cy=6.71;z=-14.62
 crest=[(0,cy-.48,z),(-.47,cy-.09,z),(-.53,cy+.47,z),(.53,cy+.47,z),(.47,cy-.09,z)]
 m.poly(crest[::-1], '712a4b', velvet)
 for i in range(len(crest)):rod(crest[i],crest[(i+1)%len(crest)],.028,gilt,b.M,7)
 for s in (-1,1):
  points=[(s*.45,cy+.08,z),(s*.84,cy+.42,z),(s*1.24,cy+.31,z),(s*1.61,cy+.54,z),(s*1.47,cy+.11,z),(s*.97,cy-.18,z),(s*.57,cy-.27,z)]
  m.poly(points if s<0 else points[::-1], '724854',b.C)
  for i in range(len(points)):rod(points[i],points[(i+1)%len(points)],.016,gilt,b.M,5)
  for i in range(2,6):rod((s*.54,cy+.03,z+.012),points[i],.014,'bd9370',b.M,5)
 for r in (.19,.28):
  for i in range(24):
   P=lambda a:(r*cos(a),cy+.04+r*sin(a),z+.043)
   rod(P(i*tau/24),P((i+1)*tau/24),.015,gilt,b.M,6)
 for i in range(10):
  a=i*tau/10
  p=lambda r,t=0:(r*cos(a+t),cy+.04+r*sin(a+t),z+.066)
  m.poly([p(.045),p(.13,-.21),p(.187),p(.13,.21)],gilt,b.M)
