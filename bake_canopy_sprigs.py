"""Draw a mip-safe atlas of four summer boughs, in neutral light for tinting by species."""
from math import sin, cos, pi
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw

TILE = 512
N = TILE * 3
atlas = Image.new('RGBA', (TILE * 2, TILE * 2))


def xy(z):
    return round(z.real * N), round(z.imag * N)


def ink(g):
    return tuple(min(255, round(g * k)) for k in (1.025, 1.012, .9))


def unit(a):
    return complex(cos(a), sin(a))


def leaf(p, d, width, shade, kind):
    # Curved midrib, two folded planes, sparse secondary veins and a glint.
    arc = rng.uniform(-.28, .28)
    flip = rng.choice([-1, 1])
    def at(t, w=0):
        return p + d * complex(t, arc * t * (1-t) + w * width)
    def edge(t, side):
        s = sin(pi * t) ** (.92 if kind == 2 else .77)
        if kind == 1:
            s *= 1 + .39 * sin(6*pi*t)**9
        return at(t, s * (1.21 - .52*t) * side)
    for side in [-1, 1]:
        brightness = shade * (1 + .086 * side * flip)
        points = [edge(i/24, side) for i in range(25)]
        points.extend(at(i/8) for i in range(7,0,-1))
        draw.polygon(list(map(xy, points)), ink(brightness))
        # Broader translucent patches behind the primary veins. Paint them
        # inside the leaf polygon so card overdraw and mip coverage stay fixed.
        rim = (0.44, 0.52, 0.61, 0.68)[kind]
        for t in (.22, .42, .62):
            a = at(t, .17 * side)
            b = edge(t + .14, side)
            v = b - a
            crest = v * complex(0, (.090 if side == flip else .061) * side)
            draw.polygon(list(map(xy, (a, a+v*.54+crest, a+v*rim, a+v*.50-crest))),
                         ink(brightness*(1.10 if side == flip else .91)))
            draw.line([xy(a), xy(a+v*.77)], ink(brightness*1.045), 2)
        if side == flip:
            draw.line([xy(edge(i/24, side)) for i in range(9,21)], ink(brightness*1.125), 3)
    draw.line([xy(at(i/12)) for i in range(10)], ink(shade*1.145), 3)


def fan(root, angle, length, pairs, size, kind, light):
    axis = unit(angle)*length
    curve = rng.uniform(-.25,.25)
    def on(t):
        return root + axis*complex(t,t*(1-t)*curve)
    for i in range(10):
        draw.line([xy(on(i/10)),xy(on((i+1)/10))], ink(113 + i*6), 12-i)
    for i in range(pairs):
        t = (i + .36) / pairs
        for sign in [-1,1]:
            s = size * rng.uniform(.88,1.14)*(1.12-.26*t)
            heading = angle + sign * rng.uniform(.63,1.37) * (1.10-.18*t)
            p = on(t+rng.uniform(-.022,.022))
            leaf(p, unit(heading)*s, (.267,.31,.228,.26)[kind], light*rng.uniform(.80,1.04)+t*17, kind)
    leaf(on(.91), unit(angle+.13)*size*.9, .27, light*1.08, kind)


for tile in range(4):
    rng = Random(9050 + tile)
    plate = Image.new("RGBA", (N,N))
    draw = ImageDraw.Draw(plate)
    # Slanted, asymmetric forks. Assemble fully before fitting into a tile,
    # so no leaf is cut at an atlas boundary.
    root = .5+.91j
    bend = (tile-1.5)*.065
    tip = root + unit(-pi/2+bend)*.68
    draw.line([xy(root),xy(tip)], ink(117), 14)
    for i in range(3):
        stem = root + (tip-root)*(.16+i*.211)
        for sign in [-1,1]:
            a = -pi/2 + sign*(1.25-i*.21+rng.uniform(-.13,.1))+bend
            fan(stem, a, .334-i*.035, 4 if tile==2 else 3, .119 if tile!=2 else .126, tile, 177+i*13)
    fan(root+(tip-root)*.09,-pi/2+bend,.60,6,.149,tile,212)
    box = plate.getbbox()
    block = plate.crop(box)
    block.thumbnail((TILE-14,TILE-14),Image.Resampling.LANCZOS)
    atlas.paste(block,(tile%2*TILE+(TILE-block.width)//2,tile//2*TILE+(TILE-block.height)//2))
atlas.save(Path(__file__).resolve().parent/'godot/canopy_sprigs.png', optimize=True)
