#!/usr/bin/env python3
"""Independent Scarlet Mansion expansion. Run after bake_scarlet_interior.py.
All components originate here or reuse the game's own brass/stone/clock bakers.
Each room is one packed scene; its own GLB carries reusable architectural modules.
"""
from math import pi, sin, cos, atan2, ceil
from pathlib import Path
from random import Random
import numpy as np
from PIL import Image, ImageDraw
import bake_scarlet_interior as b
from bake_scarlet_interior import (box, rod, solid, part, slab, rings, panel, carpet, rose,
    m, C, M, L, W, WALL, STONE, BRASS, BONE, DARK, IVORY, S, TAU, COLL, ZONES, OUT)
GILT='dfac6c'
HONEY='e6c193'
DUSK='473e59'
BLUE='556591'
R=Random(351)
# A quiet, blue-black fossil limestone, with thin brass joints and a subtle
# calcite vein. Its quartered 2.4 m tiles set the metre scale of both rooms.
def stone_tiles():
    x,y=b.u*2,b.v*2
    f=b.f
    k=.062*np.sin(18*x-11*y+f)+.052*f
    k+=.13*np.exp(-26*np.abs(np.sin(9*x+6*y+.8*f)))
    border=np.minimum.reduce([x%1,1-x%1,y%1,1-y%1])
    k+=np.where((np.floor(x)+np.floor(y))%2,.74,1.)
    k*=np.clip(border*88,.38,1)
    out=k[:,:,None]*np.array([125,114,139])
    out[border<.0027]=[176,130,94]
    return out
FLOOR=m.material('Nocturne calcite',stone_tiles(),.44,.08)
m.tiling[FLOOR]=2.4
DIAL=m.material('Exterior Roman dial',m.dial(),.64,.05,.28)
GLINT=m.material('Rose medallion',m.dial(True),.40,.1,.30)
VIOLET=m.material('Moonstone glass',rough=.34)
m.materials[VIOLET]['emissiveFactor']=[.35,.44,.71]
GOLD=m.material('Amber crystal',rough=.33)
m.materials[GOLD]['emissiveFactor']=[.97,.51,.15]
# The bookcase atlas is used behind the near 3-D volume spines. It stays
# visible at distance, unlike massive thin intersecting subpixel geometry.
def bank():
    atlas=Image.new('RGB',(512,512),'#241822')
    ink=ImageDraw.Draw(atlas)
    for j in range(7):
        y=502-j*70
        for h,t in [(8,'#542d28'),(4,'#805044'),(1,'#cca270')]:
            ink.rectangle((0,y,511,y+h),t)
        q=7
        while q<495:
            w=R.randint(9,24)
            h=R.randint(40,60)
            ink.rectangle((q,y-h,q+w,y-1),'#'+R.choice(b.BOOKS))
            ink.line((q+1,y-h,q+1,y-2),'#b28467',1)
            for z in (y-h+6,y-h+9,y-7):
                ink.line((q+2,z,q+w-1,z),'#bf945c',1)
            if w>16:ink.rectangle((q+4,y-h+14,q+w-4,y-h+22),'#d7aa75')
            q+=w+R.randint(1,3)
    return atlas
BOOK=m.material('Gilt book backs',bank(),.87)
for mat in m.materials:
    if "emissiveTexture" in mat:mat["emissiveTexture"]=dict(mat["emissiveTexture"])
def quad(x,y,z,w,h,c,mat):
    m.poly([(x-w/2,y,z),(x+w/2,y,z),(x+w/2,y+h,z),(x-w/2,y+h,z)],
           c,mat,[(0,1),(1,1),(1,0),(0,0)])
def crown(x,y,z,w,h,d):
    for q,dim,c in ((0,.27,DARK),(.165,.11,GILT),(.29,.16,'9e7054')):
        box(x,y+q,z,w+q,h*dim,d+q,c,C)
def volume_case():
    # +Z front, width 3.45 m, one bay between the gallery rails.
    box(0,2.258,-.12,3.42,4.5,.51,'65414e',C)
    quad(0,.086,.157,3.26,4.29,'e8dde1',BOOK)
    for s in (-1,1):
        box(s*1.68,2.3,0,.11,4.59,.82,'774945',C)
        box(s*1.68,2.3,.413,.024,4.59,.032,GILT,C,'B')
    for i in range(8):
        y=.163+i*.586
        box(0,y,.265,3.25,.069,.27,'915f51',C,'BLR')
        box(0,y+.007,.408,3.27,.019,.019,HONEY,C,'BLRUT')
    box(0,.072,0,3.53,.135,.87,DARK,C)
    box(0,4.44,0,3.56,.223,.915,'653b38',C)
    box(0,4.525,0,3.58,.04,.952,GILT,C)
    part('Stacks')
    # Embossed physical fore-edge, binding, gilt lines, index tabs near player.
    for j in range(7):
        y=.197+j*.586; x=-1.60
        while x<1.52:
            w=min(1.6-x,R.uniform(.09,.224)); h=R.uniform(.36,.508)
            z=R.uniform(.322,.378); tint=R.choice(b.BOOKS)
            box(x+w/2,y+h/2,z-.105,w-.006,h,.21,tint,C,'UB')
            box(x+w/2,y+h*.85,z+.006,w*.91,.014,.02,'c19a68',C,'BLRUT')
            if R.random()>.33:
                box(x+w/2,y+h*.39,z+.006,w*.76,.052,.02,GILT,C,'BLRUT')
                box(x+w/2,y+h*.21,z+.006,w*.91,.012,.02,'b4865c',C,'BLRUT')
            x+=w+.012
    part('Bindings')
def pier():
    m.lathe(0,0,[(0,.62),(.25,.62,'563245',C),(.46,.53,HONEY,C),(.82,.40,'8d6e75',C),
        (1.03,.37,GILT,C),(4.72,.335,'aa8e8b',C),(4.83,.44,GILT,C),(5.22,.48,DARK,C),
        (10.12,.34,'9e8183',C),(10.27,.48,GILT,C),(10.54,.48,DARK,C),
        (14.21,.36,'bb9992',C),(14.67,.64,GILT,C),(15.02,.71,'926a6f',C)],12)
    for j in range(8):
        a=j*pi/4
        rod((.36*cos(a),1.06,.36*sin(a)),(.342*cos(a),4.71,.342*sin(a)),.029,'e2bd8f',C,4)
    part('Pillars')
    # 7 m long side galleries have balusters with real negative space.
    for y,w,h,c in [(-.22,.53,.30,DARK),(-.09,.54,.054,GILT),(.08,.22,.16,'684646'),(.98,.14,.07,GILT),(1.08,.19,.13,'966455')]:
        box(0,y,0,7,h,w,c,C,'LR')
    for j in range(17):
        x=(j-8)*.403
        m.lathe(x,0,[(.14,.051),(.44,.057,'a77a69',C),(.56,.095,GILT,C),(.68,.065,'bc8866',C),(.99,.037,'986653',C)],5,False)
    part('Rail')
def chandelier():
    # Ring of tapered candles under a cage of curved bronze, crystal droplets.
    for r,h,c in [(2.09,0,'754748'),(2.14,.14,GILT),(1.38,.42,HONEY),(.52,1.62,'916160')]:
        m.lathe(0,0,[(h,r),(h+.111,r,c,C)],32,False)
        rings(0,0,h,r-.11,r+.07,c,C,True,32)
    for i in range(14):
        a=i*TAU/14
        def at(r,y):return (r*cos(a),y,r*sin(a))
        for (u,v) in [((.12,3.95),(.42,2.48)),((.42,2.48),(1.38,.42)),((1.38,.42),(2.12,.073)),
                      ((2.12,.07),(2.43,.24)),((2.43,.24),(2.47,.59)),((2.12,.0),(1.63,-.45)),((1.63,-.45),(.06,-.98))]:
            rod(at(*u),at(*v),.04,GILT,C,5)
        for r,h in ((2.47,.59),(1.38,.36)):
            x,_,z=at(r,h)
            m.lathe(x,z,[(h-.08,.07),(h,.17,GILT,C),(h+.06,.09,GILT,C),(h+.46,.065,IVORY,C),(h+.58,.089,'ffe6b2',GOLD),(h+.78,0,'ffe0a3',GOLD)],6)
        x,_,z=at(1.63,-.45)
        m.lathe(x,z,[(-1.18,.001),(-.75,.156,'98afd2',VIOLET),(-.42,.011,'d2d6e7',VIOLET)],5)
    m.lathe(0,0,[(-1.63,.008),(-.93,.264,GILT,C),(-.34,.122,'71464a',C),
                 (.44,.44,'be9258',C),(3.85,.115,GILT,C),(4.13,.33,GILT,C),(4.32,.1,BRASS,C)],12)
    part('Lustre')
def ceiling_span():
    # One pointed transverse arch. Follows a 30 m span and mirrored corbels.
    for s in (-1,1):
        def p(i,h=0):
            t=i/14
            return (s*15*(1-t),14.62+5.79*(t**.59)+h,0.)
        for i in range(14):
            rod(p(i),p(i+1),.235,'916363',C,8)
            rod(p(i,-.219),p(i+1,-.219),.056,GILT,C,6)
        for j in range(4):
            box(s*(15-j*.104),14.6+j*.198,0,1.34,.19,1.36-j*.16,[DARK,GILT,'795563',BONE][j],C)
    m.lathe(0,0,[(19.42,.028),(19.7,.221,GILT,C),(20.45,.39,'b7815a',C)],8)
    part('VaultRibs')
def row_lamp():
    box(0,0,-.03,.3,.88,.2,'412434',C)
    for s in [-1,1]:
        rod((0,-.21,.08),(.29*s,-.23,.42),.043,BRASS,C,6)
        rod((.29*s,-.23,.42),(.29*s,.1,.50),.039,GILT,C,6)
        m.lathe(.29*s,.50,[(.1,.052),(.17,.16,GILT,C),(.21,.092,'c39d79',C),(.52,.065,IVORY,C),(.64,.085,IVORY,GOLD),(.795,0.,'ffd899',GOLD)],7)
    part('Sconce')
def arrival(length):
    m.frame(0,0,length-.22,pi)
    b.door(0,0,0,5.,4.76,'iron')
    m.disk(0,4.76,-.093,2.54,DARK,C,48)
    for r in (1.32,2.03,2.47):m.ring(0,4.76,.018,r,.073,.17,GILT,M,36,end=pi)
    for s in (-1,1):
        box(s*2.68,2.38,0,.28,4.76,.41,IVORY,STONE)
    for i in range(13):
        a=i*pi/12
        rod((0,4.76,.064),(2.47*cos(a),4.76+2.47*sin(a),.065),.035,GILT,M,6)
    m.frame()
    solid(0,2.47,length-.25,5.7,5,.55)
def shell(w,h,is_lib):
    slab(-w,w,-h,h,0,FLOOR)
    arrival(h)
    for s in (-1,1):
        box(s*(w+.17),10.27,0,.34,20.54,h*2,'ab99ae' if is_lib else S,STONE if is_lib else WALL)
        solid(s*(w+.17),10.27,0,.34,20.54,h*2)
        box(0,10.27,s*(h+.17),2*w,20.54,.34,'ab99ae' if is_lib else S,STONE if is_lib else WALL)
        solid(0,10.27,s*(h+.17),2*w,20.54,.34)
        for y,th,c in ((.26,.52,'673a45'),(.54,.059,GILT),(4.88,.23,'a87364'),(15.91,.28,BRASS),(19.94,.72,'785052')):
            box(s*(w-.14),y,0,.32,th,2*h,c,C)
            box(0,y,s*(h-.14),2*w,th,.32,c,C)
    # Vault passes through 21 m at the ridge. Physical coffer lattice, no decals.
    box(0,20.81,0,2*w,.52,2*h,'a194a9' if is_lib else 'f0bfaa',W)
    solid(0,20.81,0,2*w,.52,2*h)
    for x in range(-int(w),int(w)+1,3):
        box(x,20.43,0,.28,.32,2*h,'754456',C)
        box(x,20.25,0,.068,.037,2*h,GILT,C)
    for z in range(-int(h)+1,int(h),4):
        box(0,20.42,z,2*w,.31,.27,'805151',C)
        box(0,20.25,z,2*w,.037,.065,GILT,C)
    for s in (-1,1):
        for z in (-30,30):
            carpet(s*11.,z,2.1,26,.02,10.)
        carpet(0,s*(h/2+7.5),5.1,h-15,.021,(h-15)/5.)
        for d in (7.9,8.1,13.12,13.32):
            box(s*d,.016,0,.059,.027,h*2,GILT,M)
    for j in range(14):
        a=j*pi/7
        x,z=12.38*cos(a),12.38*sin(a)
        rose(x,z,.029,.51)
    rose(0,0,.032,6.34)
    for rad in (6.6,6.84,11.64,12.99,13.17):
        rings(0,0,.041,rad,rad+.065,GILT,M,False,96)
    for s in (-1,1):
        for z in (-42.,-35.,-28.,-21.,-14.,-7.,0.,7.,14.,21.,28.,35.,42.):
            if not is_lib and s==1 and z==0: continue # right portrait viewing axis
            solid(s*15,7.51,z,1.07,15.02,1.07)
def drape(w,h):
    # Two bunched pleated curtains with bell hems and braided cords.
    for s in [-1,1]:
        def p(k,j):
            t,jt=k/18,j/12
            dip=(jt-.351)**2
            return (s*(w*.50-.21+(.75-t)*(w*.19+w*.89*dip)),h*jt+.057*cos(t*11*pi),
                    .42+.144*cos(t*11*pi)+.28*jt+.27*dip)
        for j in range(12):
            for k in range(18):
                a,b0,c,d=p(k,j),p(k+1,j),p(k+1,j+1),p(k,j+1)
                m.poly([a,b0,c,d],'9e213c' if k%3!=0 else '751832',C,reverse=s==1)
                if j in (0,4):rod((a[0],a[1],a[2]+.02),(b0[0],b0[1],b0[2]+.02),.041,GILT,C,5)
        x=s*(w*.50-.28)
        rod((x,h*.352,.69),(x-.34*s,h*.286,.89),.043,GILT,C,5)
        rod((x-.34*s,h*.286,.89),(x-.34*s,h*.246,.89),.052,GILT,C,5,.161)
    for j in range(32):
        def p(j,top=False):
            t=j/32
            return ((t-.5)*w*1.5,h+(.42 if top else -.27-.76*abs(sin((t+.25)*2*pi))),.97+.055*cos(j*pi/2))
        m.poly([p(j),p(j+1),p(j+1,True),p(j,True)],'831833',C)
        rod(p(j),p(j+1),.043,GILT,C,5)
def aisle_window():
    b.fan(0,2.66,0,0,4.71,12.6)
    m.frame(0,2.45,0)
    drape(5.86,13.02)
    for j in range(3):
        box(0,-1.25,(j-1)*.039,5.8-j*.2,1.69-j*.184,.17,[DARK,GILT,'662d3f'][j],C)
    part('Arcade')
def deep_frame(w,h):
    for s in (-1,1):
        for q,depth,r,c in ((0,.2,.48,'7f4131'),(-.12,.39,.11,GILT),(.08,.392,.075,HONEY),(.26,.26,.11,BRASS)):
            box(s*(w/2+q),0,depth,r,h+.49,.22,c,C)
            box(0,s*(h/2+q),depth,w+.56,r,.22,c,C)
        for t in (-1,1):
            x=s*w/2;y=t*h/2
            m.disk(x,y,.554,.382,GILT,C,12)
            m.ring(x,y,.619,.16,.14,.11,'845135',C,12)
            m.disk(x,y,.681,.156,HONEY,C,10)
def banquet():
    shell(23,47,False)
    # Front wall. Same Roman dial art as the original exterior, not baked hands.
    for j in range(-3,4):
        x=j*6.25
        box(x,9.14,-46.61,5.83,17.8,.44,'854358',WALL)
        for side in (-1,1):
            box(x+side*2.84,9.08,-46.32,.128,17.74,.34,GILT,C)
        if abs(j)>=2:
            b.fan(x,2.76,-46.07,0,4.08,12.59)
    m.frame(0,10.82,-45.33)
    m.disk(0,0,0,6.65,DARK,C,80)
    m.disk(0,0,.185,6.016,S,DIAL,96)
    for r,w,d,c in ((5.91,.12,.28,GILT),(6.04,.51,.215,'9e6257'),(6.16,.094,.32,GILT),
                     (6.51,.31,.33,IVORY),(6.75,.19,.11,BRASS)):
        m.ring(0,0,d,r,w,d+.44,c,C,96)
    for i in range(60):
        a=i*TAU/60
        m.disk(6.38*cos(a),6.38*sin(a),.34,.107 if i%5==0 else .035,GILT,C,8)
    m.disk(0,0,.72,.407,DARK,C,24)
    m.disk(0,0,.78,.246,GILT,C,18)
    m.frame()
    # The right-hand image slot accepts a 4:5 portrait; reserve it with a
    # family textile, never a guessed portrait or copied art from the web.
    m.frame(22.75,9.8,0,-pi/2)
    box(0,0,.021,10.52,13.15,.08,'993052',WALL)
    deep_frame(10.4,13.0)
    m.ring(0,0,.183,3.62,.16,.06,GILT,M,64)
    m.disk(0,0,.133,3.68,S,GLINT,64)
    for i in range(8):
        a=(i+.5)*pi/4
        m.disk(4.2*cos(a),4.2*sin(a),.162,.142,HONEY,C,8)
    for s in [-1,1]:
        for i in range(-3,4):
            m.disk(i*1.19,s*5.39,.143,.13,GILT,C,6)
    part('ReservedTapestry')
    m.frame(22.75,3.2,0,-pi/2)
    # Keep this frame and drapery when the replacement painting arrives.
    drape(13.84,13.44)
    m.frame(0,1.33,-45.82)
    b.door(0,-1.33,.0,5.73,4.24)
    m.frame()
    solid(0,2.28,-46.06,6.11,4.49,1.57)
    for s in (-1,1):
        solid(s*22.54,8.41,0,1.61,16.81,94)
        for z in (-35,-21,-7,7,21,35):
            # Paired tables keep the dance floor and central approach open.
            solid(s*10.,.59,z,5.3,1.18,11.89)
            rod((s*10.,12.6,z),(s*10.,20.5,z),.046,GILT,M,6)
            if abs(z)>12:rod((0,16.7,z),(0,20.52,z),.058,GILT,M,6)
    # Lacquered parquet dais and anthem of light around the far portal.
    carpet(0,-43.19,11.43,4.42,.059,1.41)
    for x in (-14.18,-8.09,8.09,14.18):
        m.lathe(x,-44.12,[(0.,.72),(.33,.73,'855158',C),(.65,.38,GILT,M),
            (14.45,.383,IVORY,STONE),(14.84,.664,GILT,C),(15.21,.684,'98585f',C)],12)
        solid(x,7.49,-44.12,1.21,14.98,1.21)
    part('FeastShell')
def dining():
    # 2 m sections, 12 per row. Distinct linen, taper silhouettes, place
    # settings, garnished compotiers, chair legs and oval fabric backs.
    box(0,.904,0,2.64,.157,1.997,'965561',C)
    box(0,.986,0,2.69,.045,1.993,'e8ccb8',C)
    box(0,1.018,0,.872,.018,1.995,'9d3549',C)
    for s in (-1,1):
        box(s*1.32,.791,0,.066,.418,1.99,'cead99',C)
        box(s*1.32,.611,0,.074,.041,1.99,GILT,C)
        for t in (-1,1):
            x,z=1.07*s,.791*t
            m.lathe(x,z,[(0,.081),(.25,.09,'673849',C),(.33,.104,GILT,C),(.728,.063,'804752',C),(.97,.121,DARK,C)],6)
        x=s*1.91
        box(x,.443,0,.712,.16,.788,'663241',C)
        box(x,.538,0,.672,.109,.729,'af364a',C)
        for side in [-1,1]:
            for t in [-1,1]:
                box(x+.31*side,.24,.349*t,.079,.48,.079,'854547',C)
            box(x+.341*s,.861,.35*side,.073,.878,.08,'77403b',C)
        box(x+.34*s,1.04,0,.074,.60,.689,'7c4644',C)
        box(x+.34*s,1.04,0,.103,.503,.58,'9f283b',C)
        box(x+.341*s,1.366,0,.11,.059,.827,GILT,C)
        for t in [-1,1]:
            x=s*.91;z=.45*t
            m.lathe(x,z,[(1.01,.113),(1.023,.232,'f2dbc3',C),(1.046,.246,GILT,C),(1.053,.197,IVORY,C)],12)
            box(x,1.072,z,.17,.045,.224,'9a2135',C)
            box(x,1.1,z,.046,.015,.23,GILT,C)
            for g in [-1,1]:
                box(x,1.022,z+.303*g,.335,.023,.034,HONEY,C)
            m.lathe(x*.676,z+.22,[(1.013,.06),(1.043,.019,GILT,C),(1.154,.018,GILT,C),
                (1.24,.087,'ad3847',C),(1.324,.073,'ae384b',C),(1.337,.076,GILT,C)],8)
    m.lathe(0,0,[(1.042,.166),(1.144,.051,GILT,C),(1.56,.048,BRASS,C),(1.625,.127,GILT,C),
        (1.91,.055,IVORY,C),(2.01,.069,'ffe7ac',GOLD),(2.168,.001,'fff0b1',GOLD)],8)
    for s in (-1,1):
        rod((0,1.196,0),(0,1.219,s*.315),.024,GILT,C,5)
        m.lathe(0,s*.315,[(1.21,.036),(1.409,.044,GILT,C),(1.464,.098,GILT,C),
            (1.712,.039,IVORY,C),(1.809,.054,'ffd391',GOLD),(1.905,.001,'fff5ad',GOLD)],7)
    part('PlaceSetting')
def scene(id,markers,metadata=None):
    shapes={}; sub=[]; nodes=[]
    for i,(kind,at,data,yaw,label) in enumerate(COLL):
        name=shapes.get(data)
        if not name:
            name=f'Collider_{i}'
            if data:shapes[data]=name
            sub+=([f'[sub_resource type="BoxShape3D" id="{name}"]',f'size = {b.vec(data)}',''] if kind=='box'
                else [f'[sub_resource type="ConvexPolygonShape3D" id="{name}"]','points = PackedVector3Array('+', '.join(f'{x:.7g}' for p in at for x in p)+')',''])
        nodes += [f'[node name="Shape_{i}" type="CollisionShape3D" parent="Solids"]',f'shape = SubResource("{name}")']
        if data:
            nodes.append('position = '+b.vec(at))
            if yaw: nodes.append(f'rotation = Vector3(0, {yaw:.7g}, 0)')
        nodes.append('')
    prefix='res://architecture/scarlet_interior/'
    head=[f'[gd_scene load_steps={len(sub)//3+4} format=3]','',
          f'[ext_resource type="PackedScene" path="{prefix+id}.glb" id="1_art"]',
          '[ext_resource type="Script" path="res://scripts/interior/scarlet_annex.gd" id="2_logic"]',
          '[ext_resource type="Script" path="res://scripts/interior/scarlet_materials.gd" id="3_materials"]','']
    root=[f'[node name="{id.capitalize()}" type="Node3D"]','script = ExtResource("2_logic")','',
          '[node name="Kit" parent="." instance=ExtResource("1_art")]','script = ExtResource("3_materials")','',
          '[node name="Solids" type="StaticBody3D" parent="."]','collision_mask = 0','']
    if metadata: root[2:2]=[f'metadata/{k} = {v}' for k,v in metadata.items()]
    for name,pos in markers.items():
        nodes.extend([f'[node name="{name}" type="Marker3D" parent="."]',f'position = {b.vec(pos)}',''])
    (OUT/(id+'.tscn')).write_text('\n'.join(head+sub+root+nodes))
    print(id,len(COLL),'shapes')
    b.encode(OUT/(id+'.glb'),ZONES)
    COLL.clear();ZONES.clear()
if __name__=='__main__':
    import sys
    from scarlet_round_library import build
    markers, meta = build(FLOOR,VIOLET)
    volume_case(); chandelier(); row_lamp()
    scene('library',markers,meta)
    if '--library-only' not in sys.argv:
        banquet();dining();pier();chandelier();ceiling_span();row_lamp();aisle_window()
        scene('feast',{'PlayerSpawn':(0,.05,44.5),'ExitPoint':(0,0,46.3),'Clock':(0,10.82,-45.33),'Portrait':(22.75,9.8,0)})
