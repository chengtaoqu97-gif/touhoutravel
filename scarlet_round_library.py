"""Voile's concentric shelves and two walkable galleries, built from original
mesh components. Scene cues: Oriental Sacred Place vol. 3, ch. 15, pp.2/12/13.
The manga pixels are not assets, and these dimensions are game design.
"""
from math import pi, cos, sin
import bake_scarlet_interior as b
R=34.7
N=96
TAU=2*pi
LEVEL=5.4
GOLD='d3a36c'
WOOD='8d6160'
DARK='4c323d'
ARCH='ad9aa7'
IN=28.0
A0,A1,B0,B1=(-15*TAU/N,-2*TAU/N,3*TAU/N,16*TAU/N)

def p(r,a,y): return r*cos(a),y,r*sin(a)
def arc(k): return k*TAU/N
def hull(pts): b.COLL.append(('convex',pts,None,0,None))
def coll(at,size,yaw): b.COLL.append(('box',at,size,yaw,None))

def wedge(a0,a1,ri,ro,y0,y1):
    return [p(ri,a0,y0),p(ri,a1,y1),p(ro,a1,y1),p(ro,a0,y0)]

def face(a0,a1,r,y0,y1,tint,mat,reverse=False):
    b.m.poly([p(r,a0,y0),p(r,a1,y0),p(r,a1,y1),p(r,a0,y1)],tint,mat,reverse=reverse)

def circle_floor(mat):
    b.rings(0,0,0,0,R,'baafbe',mat,False,N)
    hull([p(R,arc(j*2),y) for j in range(N//2) for y in (-.34,0.)])
    for j in range(N):
        a0,a1=arc(j),arc(j+1)
        face(a0,a1,R,0,17.14,'786a7d',b.STONE)
        hull([p(r,a,y) for r in (R,R+.34) for a in (a0-.001,a1+.001) for y in (0,17.14)])
        face(a0,a1,R-.23,16.0,17.1,WOOD,b.C)
        face(a0,a1,R-.26,16.13,16.21,GOLD,b.M)
        if j%4==0:
            a=(a0+a1)*.5
            x,_,z=p(R-1.57,a,0)
            b.m.frame(x,0,z,-pi/2-a)
            b.box(0,8.14,0,.23,16.28,.44,ARCH,b.STONE)
            b.box(0,15.98,.16,.42,.7,.45,WOOD,b.C)
            b.box(0,.65,.16,.59,1.26,.56,DARK,b.C)
            b.m.frame()

def gallery(height,landings):
    for j in range(N):
        a0,a1=arc(j),arc(j+1)
        landing=any(0 <= (((a0+a1)*.5-first)%TAU) < width for first,width in landings)
        ri=24.23 if landing else IN
        polys=wedge(a0,a1,ri,R-.055,height,height)
        bottom=[(x,y-.22,z) for x,y,z in polys]
        b.m.poly(polys,'9d7c75',b.W)
        b.m.poly(bottom,'665160',b.W,reverse=True)
        hull(polys+bottom)
        face(a0,a1,ri,height-.39,height-.013,DARK,b.C)
        face(a0,a1,ri-.017,height-.10,height-.045,GOLD,b.C)
        if landing: continue
        for y in (.29,.97):
            b.rod(p(ri,a0,height+y),p(ri,a1,height+y),.041 if y<.6 else .059,GOLD,b.M,5)
        for t in (.16,.64):
            a=a0+(a1-a0)*t
            b.rod(p(ri,a,height+.06),p(ri,a,height+.92),.026,WOOD,b.M,5)
        hull([p(r,a,y) for r in (ri-.065,ri+.065) for a in (a0-.001,a1+.001) for y in (height,height+1.02)])

def ramp(a0,a1,y0,y1):
    ri,ro=24.8,28.32
    for j in range(32):
        a,c=a0+(a1-a0)*j/32,a0+(a1-a0)*(j+1)/32
        z,q=y0+(y1-y0)*j/32,y0+(y1-y0)*(j+1)/32
        w=wedge(a,c,ri,ro,z,z)
        b.m.poly(w,'9b7583',b.STONE)
        b.m.poly([w[0],w[-1],(w[-1][0],z-.18,w[-1][2]),(w[0][0],z-.18,w[0][2])],DARK,b.C)
        b.rod(p(ri,a,z+.019),p(ro,a,z+.019),.019,GOLD,b.M,5)
        for r in (ri,ro):
            b.rod(p(r,a,z+.97),p(r,c,q+.97),.054,GOLD,b.M,5)
            if j%2==0:b.rod(p(r,a,z+.01),p(r,a,z+.94),.029,WOOD,b.M,5)
    for j in range(16):
        a,c=a0+(a1-a0)*j/16-.001,a0+(a1-a0)*(j+1)/16+.001
        z,q=y0+(y1-y0)*j/16,y0+(y1-y0)*(j+1)/16
        w=wedge(a,c,ri,ro,z,q)
        hull(w+[(x,y-.21,k) for x,y,k in w])
        for r in (ri,ro):
            hull([p(r+d,angle,y+dy) for d in (-.064,.064) for angle,y in ((a,z),(c,q)) for dy in (0,.97)])

def ceiling(glass):
    curve=[(R,17.1),(31.3,20.95),(27.2,23.82),(22.1,25.93),(16.4,27.22),(11.93,27.80),(9.36,27.98)]
    for j in range(N):
        a,c=arc(j),arc(j+1)
        for i,((r,y),(rr,yy)) in enumerate(zip(curve,curve[1:])):
            b.m.poly([p(r,a,y),p(r,c,y),p(rr,c,yy),p(rr,a,yy)],['a697a4','958292','a58f98','9e8994','988b9f','a796a9'][i],b.STONE)
            if j%6==0:
                b.rod(p(r,a,y-.11),p(rr,a,yy-.11),.175,WOOD,b.C,7)
                b.rod(p(r,a,y-.27),p(rr,a,yy-.27),.039,GOLD,b.M,5)
            if i%2==0:b.rod(p(r,a,y-.08),p(r,c,y-.08),.089,DARK,b.C,5)
        w=wedge(a,c,.42,9.32,27.91,27.91)
        b.m.poly(w,['d2dbe7','a9c1d9','b7cddd','cbd6e6','c0cee0','c8d2e5'][j//16],glass,reverse=True)
        if j%16==0:b.rod(p(.44,a,27.73),p(9.35,a,27.73),.084,DARK,b.M,7)
    for lo,hi in ((.01,.49),(3.10,3.25),(6.19,6.27),(9.15,9.61)):
        b.rings(0,0,27.73,lo,hi,DARK,b.M,True,N)
        b.rings(0,0,27.69,hi-.045,hi,GOLD,b.M,True,N)

def tall_arch(a,entrance=False):
    x,_,z=p(R-.45,a,0.)
    b.m.frame(x,0,z,-pi/2-a)
    if entrance:b.door(0,0,0,5.35,5.16,'iron')
    else:
        b.box(0,2.64,0,5.3,5.26,.38,'615052',b.W)
        for i in range(9):
            y=.47+i*.53
            b.box(0,y-.27,.24,5.03,.11,.40,WOOD,b.C)
            for j in range(11):
                b.box(-2.31+j*.453,y,.24,.361,.37,.30,b.BOOKS[(i+j*2)%len(b.BOOKS)],b.C)
    for s in (-1,1):
        b.box(s*3.56,6.88,.24,.46,13.76,.57,ARCH,b.STONE)
        b.box(s*3.56,.51,.44,.82,1.02,.71,DARK,b.C)
        b.box(s*3.56,11.16,.43,.74,.24,.63,GOLD,b.M)
    for j in range(29):
        a0,a1=j*pi/29,(j+1)*pi/29
        def f(t,r,z=.43):return cos(t)*r,10.23+4.53*sin(t),z
        b.m.poly([f(a0,2.94),f(a1,2.94),f(a1,3.70),f(a0,3.70)],ARCH if j%2 else 'a68790',b.STONE,reverse=True)
        b.rod(f(a0,3.45,.45),f(a1,3.45,.45),.048,GOLD,b.M,5)
    for j in range(11):
        h=5.4+j*.465
        b.box(0,h,.085,5.89,.40,.21,DARK,b.W)
        b.box(0,h+.21,.21,5.90,.061,.11,WOOD,b.C)
    b.m.frame()
    coll((x,2.59,z),(5.42,5.35,.53),-pi/2-a)

def books_at_desks():
    for side in (-1,1):
        x=16.63*side; z=-5.17
        b.table(x,0,z,2.43,1.12)
        b.book_open(x+.24,.979,z,.68,.48,.22*side)
        b.pot(x-.71,.982,z-.36,.105,.16,'8b617c')
        b.rod((x-.71,1.11,z-.36),(x-.55,1.44,z-.28),.017,'dfc4ad',b.C,5)
        for j in range(7):
            b.m.frame(x+.71,.983+j*.081,z+.11*cos(j),.13*sin(j))
            b.box(0,0,0,.53,.079,.36,b.BOOKS[j],b.C)
            b.box(0,0,.166,.47,.049,.061,'d7bd9c',b.C)
            b.m.frame()
        b.solid(x,.59,z,2.43,1.12,1.12)

def build(floor,glass):
    circle_floor(floor)
    b.rings(0,0,.007,0,15.58,'a16072',b.RUG,False,N)
    for lo,hi,c in ((14.10,14.26,'be7480'),(14.77,14.82,GOLD),(15.18,15.32,DARK),(15.33,15.41,GOLD),(17.05,17.13,GOLD),(19.23,19.27,GOLD),(23.1,23.17,GOLD)):
        b.rings(0,0,.012,lo,hi,c,b.C,False,N)
    for j in range(12):
        a=arc(j*8)
        b.m.poly([p(3.19,a,.018),p(7.55,a+.06,.018),p(12.18,a,.018),p(7.55,a-.06,.018)],'c2866f' if j%2 else 'ac645c',b.C)
        x,_,z=p(14.46,a,.024)
        b.rose(x,z,.024,.38)
    books_at_desks()
    ceiling(glass)
    gallery(LEVEL,[(A1,arc(3)),(B0-arc(3),arc(3))]);gallery(2*LEVEL,[(B1,arc(3))])
    ramp(A0,A1,0,LEVEL);ramp(B0,B1,LEVEL,2*LEVEL)
    tall_arch(pi/2,True);tall_arch(-pi/2)
    stacks=[]; sconces=[]; lights=[]; chandeliers=[]
    for l in range(3):
        y=l*LEVEL
        for j in range(60):
            a=j*TAU/60
            if abs(cos(a))<.114:continue
            x,_,z=p(33.61,a,y)
            yaw=-pi/2-a
            stacks.append((x,y,z,yaw))
            coll((x,y+2.27,z),(3.53,4.55,.93),yaw)
            if j%6==0:
                sconces.append((*p(32.37,a,y+2.65),yaw))
                lights.append(p(31.44,a,y+3.01))
    for j in range(8):
        axis=(j+.5)*TAU/8
        for q in (-.16,0,.16):
            a=axis+q
            x,_,z=p(21.53,a,0.)
            yaw=-pi/2-a
            # Put the backs against each other instead of overlaying the
            # case interiors; the shelf atlases on both sides stay visible.
            stacks.extend([(*p(21.21,a,0),yaw),(*p(21.85,a,0),yaw+pi)])
            coll((x,2.28,z),(3.6,4.57,1.57),yaw)
        chandeliers.append((*p(17.67,axis,12.29),axis))
        x,_,z=p(17.67,axis,0)
        b.rod((x,15.73,z),(x,26.63,z),.042,GOLD,b.M,6)
        lights.append(p(17.0,axis,5.33))
    lights.append((0,6.59,0))
    b.part('LibraryShell')
    marks={'PlayerSpawn':(0,.055,31.6),'ExitPoint':(0,0,33.56),'ReaderSeat':(0,0,0),
           'StairAStart':p(26.48,A0-.036,.04),'StairAEnd':p(26.48,A1+.045,LEVEL+.04),
           'StairBStart':p(26.48,B0-.046,LEVEL+.04),'StairBEnd':p(26.48,B1+.045,2*LEVEL+.04)}
    vals=lambda pts:', '.join(f'{i:.7g}' for q in pts for i in q)
    meta={'library_radius':str(R),'library_floor_area':f'{pi*R**2:.4f}',
          'stack_layout':'PackedVector4Array('+vals(stacks)+')',
          'sconce_layout':'PackedVector4Array('+vals(sconces)+')',
          'lustre_layout':'PackedVector4Array('+vals(chandeliers)+')',
          'light_layout':'PackedVector3Array('+vals(lights)+')',
          'stair_layout':'PackedFloat32Array('+', '.join(map(str,[A0,A1,B0,B1,26.48,LEVEL]))+')'}
    print(f'Round library radius {R:.2f}, area {pi*R**2:.2f}, {len(stacks)} bookcase faces')
    return marks,meta
