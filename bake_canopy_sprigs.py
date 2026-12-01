from PIL import Image, ImageDraw
from math import cos, sin, pi, radians, hypot
from pathlib import Path
from random import Random

# RGB carries luminance and the leaf's painted folds. Lighting tint is applied by Godot.
TILE = 384
OVERSAMPLE = 2
atlas = Image.new("RGBA", (TILE * 2, TILE * 2))

def position(p):
    return (round(p[0] * TILE * OVERSAMPLE), round(p[1] * TILE * OVERSAMPLE))

def mix(a, b, t):
    return (a[0] + (b[0] - a[0])*t, a[1] + (b[1] - a[1])*t)

for kind in range(4):
    rng = Random(709 + 1601 * kind)
    image = Image.new("RGBA", (TILE * OVERSAMPLE, TILE * OVERSAMPLE))
    draw = ImageDraw.Draw(image)

    def line(points, tone, width):
        draw.line([position(p) for p in points], fill=tone, width=max(1, round(width * TILE * OVERSAMPLE)))

    def paint(tone):
        t = max(0, min(255, round(tone)))
        return (t, min(255, round(t*1.02)), round(t*.94), 255)

    def leaf(base, tip, size, value, shape):
        dx, dy = tip[0]-base[0], tip[1]-base[1]
        length = hypot(dx, dy)
        u = (dx/length, dy/length)
        v = (-u[1], u[0])
        fold = rng.uniform(-.23, .22)
        ridge = (base[0]+dx*.47 + v[0]*size*fold, base[1]+dy*.47+v[1]*size*fold)
        left, right = [base], [base]
        for i in range(1, 18):
            k = i / 18
            width = sin(pi * k**(.87 if shape == 2 else 1.12)) ** (.72 if shape == 1 else 1.2)
            if shape == 1:
                width *= .82 + .18*cos(k*30+.17)
            elif shape == 3:
                width *= 1 + (.16 if i%2 == 0 else -.14)
            jitter = rng.uniform(.93,1.09)
            middle = mix(base, tip, k)
            left.append((middle[0]+v[0]*width*size*jitter, middle[1]+v[1]*width*size*jitter))
            right.append((middle[0]-v[0]*width*size, middle[1]-v[1]*width*size))
        left.append(tip)
        right.append(tip)
        draw.polygon([position(p) for p in left + right[::-1]], fill=paint(value*.66))
        for edge, ink in ((left,value*1.02),(right,value*.85)):
            # Keep angular facets in a few large painted groups, even at reduced resolution.
            for i in range(1,len(edge)-1):
                mid = mix(edge[i], ridge, .075)
                color = paint(ink*(.92 + .12 * sin(i*.51 + fold * 10)) + rng.uniform(-4,4))
                draw.polygon([position(p) for p in (edge[i-1],mid,edge[i+1],ridge)], fill=color)
        line([mix(base,ridge,.09),ridge,mix(ridge,tip,.88)], paint(value*1.06), length*.012)
        for at in (.34,.51,.67):
            index = int(at*18)
            for edge in (left,right):
                line([mix(base,tip,at), mix(mix(base,tip,at),edge[min(index+2,17)],.66)],
                     paint(value*.92), length*.007)

    def branch(start, angle, span, count, leaf_len, shape, color):
        heading = (cos(radians(angle)), sin(radians(angle)))
        normal = (-heading[1], heading[0])
        bend = rng.uniform(-.12,.12) * span
        def along(t):
            return tuple(start[i] + heading[i]*span*t + normal[i]*sin(pi*t)*bend for i in range(2))
        for i in range(14):
            line([along(i/14),along((i+1)/14)], paint(color*.59), (.009-i*.00045))
        for i in range(count):
            t = (i + .29) / (count + .45)
            for sign in (-1,1):
                leaf_base = along(t + rng.uniform(-.025,.026))
                angle_offset = radians(sign*(38 + rng.uniform(0,31)))
                u = (cos(angle_offset)*heading[0]-sin(angle_offset)*heading[1],
                     sin(angle_offset)*heading[0]+cos(angle_offset)*heading[1])
                length = leaf_len * rng.uniform(.73,1.22) * (1.16 - t*.43)
                tip = tuple(leaf_base[j]+u[j]*length for j in range(2))
                leaf(leaf_base,tip,length*((.38,.40,.25,.31)[shape]),color*rng.uniform(.84,1.13),shape)
        end = along(.88)
        leaf(end, tuple(end[j]+heading[j]*leaf_len*.84 for j in range(2)),leaf_len*.24,color*1.08,shape)

    if kind == 0:
        branch((.52,.9), -96, .74, 6, .174, kind, 218)
        branch((.48,.68), -150, .39, 4, .163, kind, 212)
        branch((.51,.60), -42, .43, 4, .148, kind, 229)
    elif kind == 1:
        branch((.49,.90), -89, .54, 4, .265, kind, 224)
        branch((.48,.72), -144, .40, 3, .209, kind, 204)
        branch((.53,.63), -38, .34, 3, .233, kind, 218)
    elif kind == 2:
        branch((.23,.90), -62, .73, 8, .137, kind, 221)
        branch((.39,.65), -97, .44, 5, .128, kind, 219)
        branch((.46,.54), -30, .43, 5, .122, kind, 232)
        branch((.28,.75), -145, .28, 4, .12, kind, 198)
    else:
        branch((.57,.90), -101, .63, 6, .180, kind, 219)
        branch((.49,.69), -155, .40, 4, .116, kind, 212)
        branch((.51,.55), -30, .39, 4, .158, kind, 232)
        branch((.38,.69), -107, .41, 3, .14, kind, 207)
    atlas.paste(image.resize((TILE,TILE),Image.Resampling.LANCZOS), ((kind%2)*TILE,(kind//2)*TILE))
atlas.save(Path(__file__).resolve().parent / "godot" / "canopy_sprigs.png", optimize=True)
