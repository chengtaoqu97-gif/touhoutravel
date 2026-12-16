"""Bedroom upholstered solids, quilt stitching and ceiling relief."""
from math import pi,sin,cos
def bedding(b,x,y,z,k,rich):
 m=b.m
 w=1.515;d=2.045*k
 top='af6f8b' if rich else 'e3d6d8'
 side='b597a2' if rich else 'e0ced5'
 def outline(w,d,r,n=8):
  for ax,az,start in [(1,1,0),(-1,1,pi/2),(-1,-1,pi),(1,-1,3*pi/2)]:
   for j in range(n+1):
    a=start+j*pi/(2*n)
    yield (ax*(w-r)+r*cos(a),az*(d-r)+r*sin(a))
 rings=[]
 for h,rr,pad in [(.543,.18,.041),(.59,.22,.005),(.758,.22,0),(.82,.22,.041)]:
  rings.append([(x+u,y+h,z+v) for u,v in outline(w-pad,d-pad,rr)])
 for j,(a,q) in enumerate(zip(rings,rings[1:])):
  for i in range(len(a)):
   n=(i+1)%len(a)
   m.poly([a[n],a[i],q[i],q[n]],top if j==2 else side,b.C)
 # Pieced quilt, sloped puff and inlaid cross-stitches on top.
 X,Z=13,19
 def pt(i,j):
  u=2*i/X-1;v=2*j/Z-1
  shrink=1.-.068*abs(v)**9
  return (x+u*(w-.044)*shrink,y+.823+.028*(1-u*u)*(1-v*v)+.014*sin((u+1)*pi*6.5)*sin((v+1)*pi*9.5),z+v*(d-.047))
 for i in range(X):
  for j in range(Z):
   m.poly([pt(i,j),pt(i,j+1),pt(i+1,j+1),pt(i+1,j)],top,b.WALL if rich else b.C,[(i/X,j/Z),(i/X,(j+1)/Z),((i+1)/X,(j+1)/Z),((i+1)/X,j/Z)])
 for i in range(X+1):
  for j in range(Z):
   p=pt(i,j);q=pt(i,j+1)
   b.rod((p[0],p[1]+.005,p[2]),(q[0],q[1]+.005,q[2]),.0055,'9a677b' if rich else 'bb9faa',b.C,4)
 for i in range(len(rings[2])):
  b.rod(rings[2][i],rings[2][(i+1)%len(rings[2])],.011,'b38488' if rich else 'bba6ad',b.C,5)

def cushion(b,x,y,z,s,rich):
 m=b.m
 n=28
 color='c9a5b5' if rich else 'e3d1d9'
 mat=b.C
 def P(i,h,scale):
  a=i*2*pi/n
  q=abs(cos(a))**.53;w=abs(sin(a))**.53
  return (x+(.53*q*(1 if cos(a)>0 else -1)+s*sin(a)*.025)*scale,y+h,z+.262*w*(1 if sin(a)>0 else -1)*scale)
 levels=[(-.058,.77),(.012,1.),(.084,.92),(.133,.68),(.160,0.)]
 for k in range(4):
  a,q=levels[k:k+2]
  for i in range(n):
   m.poly([P(i+1,*a),P(i,*a),P(i,*q),P(i+1,*q)],color,mat)
 for i in range(n): b.rod(P(i,*levels[1]),P(i+1,*levels[1]),.010,'ad7f91' if rich else 'bfa6b1',mat,5)

def ceiling(b,x0,x1,z0,z1,y,h,rich=True):
 m=b.m
 cx=(x0+x1)/2; cz=(z0+z1)/2; W=x1-x0; D=z1-z0
 tint='b59391' if rich else 'ab99a0'
 for i in range(1,5):
  z=z0+i*D/5
  b.box(cx,y+h-.085,z,W-.22,.24,.19,tint,b.W)
  for z1a in (-.106,.106):
   b.box(cx,y+h-.216,z+z1a,W-.32,.040,.049,'ba8c66' if rich else '94818c',b.M if rich else b.STONE)
 for s in (-1.,1.):
  x=cx+s*(W/2-.32)
  b.box(x,y+h-.126,cz,.31,.294,D-.29,'b29795',b.STONE)
  b.box(x-s*.137,y+h-.267,cz,.034,.070,D-.36,'bd9474' if rich else '887180',b.M)
 if rich:
  for x in (cx-W*.26,cx+W*.26):
   for j in range(5):
    z=z0+(j+.5)*D/5
    b.rings(x,z,y+h-.031,.243,.282,'bc9a79',b.M,True,20)
    for n in range(8):
     a=n*pi/4
     P=lambda r,t:(x+r*cos(a+t),y+h-.034,z+r*sin(a+t))
     m.poly([P(.04,0),P(.14,-.18),P(.229,0),P(.14,.18)],'bc9a79',b.M,reverse=True)
