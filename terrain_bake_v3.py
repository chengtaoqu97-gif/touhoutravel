"""Rebuild the regional Godot height field, navigable trail and relief map.

Uses NumPy, SciPy, Pillow and contourpy. Coordinates are metres, north is
negative Z. RGB encodes an unsigned 16-bit elevation in RG and trail distance
in B. Keep the PNG lossless and sample RG as linear data in the engine.
"""
from pathlib import Path
import json

import contourpy
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.interpolate import CubicHermiteSpline

ROOT = Path(__file__).resolve().parent
N = 2049
X0, Z0, X1, Z1 = -8500, -5700, 3500, 4300
DX, DZ = (X1 - X0) / (N - 1), (Z1 - Z0) / (N - 1)
AX = np.linspace(X0, X1, N, dtype=np.float32)
AZ = np.linspace(Z0, Z1, N, dtype=np.float32)
X, Z = AX[None, :], AZ[:, None]
FOREST, SHRINE = [-3200, 1100], [2040, 630]
ISLETS = [(-132, 581, 64, 35, 9), (104, 450, 47, 24, 6.5),
          (377, 231, 83, 39, 12), (-362, -1512, 72, 43, 9)]
RNG = np.random.default_rng(402861)


def smooth(lo, hi, x):
    u = np.clip((x - lo) / (hi - lo), 0, 1)
    return u * u * (3 - 2 * u)


def noise(scale):
    """Cubic value noise, specified in physical metres."""
    gz = int(np.ceil((Z1 - Z0) / scale)) + 5
    gx = int(np.ceil((X1 - X0) / scale)) + 5
    values = RNG.uniform(-1, 1, (gz, gx)).astype(np.float32)
    u = (AX - X0) / scale + 1.4
    v = (AZ - Z0) / scale + 1.4
    # Separable interpolation avoids allocating two full-sized coordinate rasters.
    from scipy.interpolate import CubicSpline
    along_x = CubicSpline(np.arange(gx), values, axis=1)(u)
    return CubicSpline(np.arange(gz), along_x, axis=0)(v).astype(np.float32)


def path(points, step):
    """Chord-length parametrised Hermite curve, resampled at physical intervals."""
    p = np.array(points, dtype=np.float64)
    t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    tangents = np.gradient(p, t, axis=0)
    spline = CubicHermiteSpline(t, p, tangents)
    dense_t = np.unique(np.r_[t, np.arange(0, t[-1], min(step / 4, 2.5))])
    dense = spline(dense_t)
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(dense, axis=0), axis=1))]
    distance = np.linspace(0, s[-1], int(np.ceil(s[-1] / step)) + 1)
    return np.column_stack([np.interp(distance, s, dense[:, j]) for j in range(2)])


def coast(x, z):
    """Smooth union of the two major lobes with scalloped, asymmetric bays."""
    def lobe(cx, cz, rx, rz, phase):
        u, v = (x - cx) / rx, (z - cz) / rz
        a = np.arctan2(v, u)
        rim = (1 + .046 * np.sin(3*a + phase) + .034 * np.cos(5*a - .7*phase)
               + .021 * np.sin(9*a + .6) + .014*np.cos(13*a - .8))
        return (np.hypot(u, v) - rim) * min(rx, rz)
    a = lobe(0, 0, 700, 820, .25)
    b = lobe(-135, -1180, 550, 690, 1.4)
    blend = np.maximum(75 - np.abs(a - b), 0) / 75
    return np.minimum(a, b) - blend * blend * 18.75


def southern_shore(x):
    low, high = 400., 1100.
    for _ in range(28):
        middle = .5 * (low + high)
        if coast(x, middle) < 0:
            low = middle
        else:
            high = middle
    return (low + high) / 2


def distances(polyline):
    # A continuous centreline (including sub-pixel samples) is rasterised before
    # the anisotropic distance transform. The later trail mask uses exact segments.
    mask = Image.new("L", (N, N), 255)
    points = list(zip((polyline[:, 0] - X0) / DX, (polyline[:, 1] - Z0) / DZ))
    ImageDraw.Draw(mask).line(points, fill=0, width=1)
    return ndimage.distance_transform_edt(np.asarray(mask) != 0,
                                         sampling=(DZ, DX)).astype(np.float32)


def build_terrain():
    n1400, n650, n285, n120, n52, n22 = (noise(s) for s in (1400, 650, 285, 120, 52, 22))
    sea_d = coast(X, Z)
    # Warped watersheds with separate sustained crests, rock ribs and saddle
    # passes. The little frequencies only roughen already exposed high ground.
    earth = 26 + n1400*12 + n650*10 + n285*5 + n120*2.1 + n52*.6
    xn = X + 185 * n650 + 64 * n285 + 23 * n120
    zn = Z + 206 * noise(720) + 77 * noise(310) + 21 * n120
    # The main massif is in the north-west and sees three narrower adjoining
    # chains. Low eastern and southern ridges enclose, but do not fill, the lake.
    mountains = [
        (-6430,-3980,2000,720,-.64,1300),(-5510,-4430,1090,600,-.90,1490),
        (-7190,-3270,2040,625,-.78,945),(-7050,-5220,1450,910,.49,1020),
        (-4700,-3500,2060,490,-1.13,1110),(-3730,-4270,1810,630,-.86,1380),
        (-2450,-4850,1960,680,-.52,1130),(-1250,-4150,1730,510,-1.14,775),
        (680,-3770,1610,565,-.81,875),(2030,-2910,1360,500,.20,635),
        (-7850,-1040,1830,650,-1.03,620),(-6270,-1750,1560,635,-.51,740),
        (-4580,-1760,1290,330,-.89,435),(-2740,-2190,1140,345,-.84,400),
        (-2230,-375,700,290,-1.02,242),(1970,-1060,925,325,.95,440),
        (2910,510,1300,515,-1.18,590),(2370,2150,1410,615,-1.09,520),
        (-7180,2480,1930,640,-1.05,655),(-5530,3560,1450,550,-.41,495),
        (-1760,3320,1810,635,-.36,420),(280,3720,1280,580,.38,398)]
    crest = np.zeros((N, N), dtype=np.float32)
    wide = crest.copy()
    for cx, cz, length, width, angle, amp in mountains:
        a, b = np.cos(angle), np.sin(angle)
        lx, lz = xn - cx, zn - cz
        along = (a * lx + b * lz) / length
        across = (-b * lx + a * lz) / width
        radius = np.sqrt(along*along + across*across)
        primary = amp * np.maximum(1 - radius/1.92, 0)**1.75
        # V-shaped gullies alternate with spur sides down each ridge.
        branch = np.sin(along*12.3 + np.abs(across)*3.7 + n285*1.05)
        rib = (.65 * np.abs(branch) + .35*np.abs(np.sin(along*28.6 + across*5.4)))
        primary *= .83 + .17 * rib
        crest = np.maximum(crest, primary.astype(np.float32))
        wide += (amp * .14 * np.exp(-radius*radius*.90)).astype(np.float32)
    earth += crest + wide
    rugged = smooth(70, 680, crest)
    earth += rugged*(n285*40 + n120*27 + n52*12 + n22*4)
    earth += np.minimum(120, .13*crest) * (1 - np.abs(n285))
    # Small shoulder overlooking the lake, with a gently rising approach to the shrine.
    temple_r = np.hypot((X - SHRINE[0])/595, (Z - SHRINE[1])/595)
    earth += 80 * np.exp(-temple_r*temple_r).astype(np.float32)
    forest_d = np.hypot(X - FOREST[0], Z - FOREST[1])
    cabin_shelf = 41 + .010*(X - FOREST[0]) + .014*(Z - FOREST[1]) + .75*n120
    cabin_weight = 1 - smooth(35, 152, forest_d)
    earth += (cabin_shelf-earth) * cabin_weight
    # Shelf and sandy shoals transition to deep water in both basins.
    inland = smooth(3, 320, sea_d)
    lake_bed = np.maximum(sea_d * .16, -42) + smooth(10, 250, -sea_d)*(n285*2 + n52*.4)
    earth = np.where(sea_d < 0, lake_bed,
                     (1-inland)*np.minimum(sea_d*.12, 35) + inland*earth)
    rivers = [
        (30,[(-8740,860),(-8150,759),(-7600,846),(-7150,659),(-6830,675),(-6420,300),
             (-6100,388),(-5700,495),(-5230,278),(-4935,310),(-4510,127),(-4300,-186),
             (-3910,-283),(-3500,-404),(-3150,-356),(-2820,-493),(-2480,-558),
             (-2170,-791),(-1760,-682),(-1490,-770),(-1180,-703),(-931,-569),(-648,-504),(-450,-365)]),
        (22,[(3650,-2080),(3190,-1940),(2860,-1860),(2530,-1570),(2200,-1550),
             (1990,-1370),(1700,-1305),(1400,-1110),(1080,-1170),(784,-1000),(460,-1030),(136,-1020)]),
        (12,[(-5270,-4800),(-5350,-4330),(-5460,-3900),(-5410,-3600),(-5580,-3280),
             (-5560,-2880),(-5710,-2500),(-5620,-2150),(-5750,-1820),(-5760,-1440),
             (-5690,-1140),(-5780,-875),(-5640,-460),(-5560,-260),(-5620,100),(-5500,437)])]
    river_lines = []
    for width, coords in rivers:
        line = path(coords, 3.0)
        d = distances(line)
        sea_dist = d - width * (1 + .13*n120 + .12*n285)
        transverse = np.maximum(sea_dist, 0)
        # Small headwater canyons keep a higher, steeper outer wall.
        blend = smooth(7, 390 if width > 20 else 150, transverse)
        profile = (np.minimum(sea_dist, 0) * .22 + transverse*.124
                   + np.maximum(transverse - 55, 0)*.11)
        if width < 20:
            # The source is a shallow alpine cleft. Its bed rises inland,
            # crossing the common lake-water datum only in the low valley.
            upstream = smooth(180, 4650, 430-Z)
            bed = np.maximum(earth-48-65*(1-upstream), 0) * upstream
            profile += bed + 36*upstream
            cap = smooth(0, 520, Z+4800)
            blend = 1 - (1-blend)*cap
        carved = (1-blend)*np.minimum(profile, earth) + blend*earth
        earth = np.minimum(earth, carved)
        river_lines.append(np.round(line[::18],1).tolist())
    for i, (cx, cz, rx, rz, h) in enumerate(ISLETS):
        u, v = (X-cx)/rx, (Z-cz)/rz
        a = np.arctan2(v,u)
        dist = np.hypot(u,v) - (1 + .12*np.sin(3*a+i*.8) + .055*np.cos(7*a))
        island = -dist * h + (1-smooth(.1,.8,dist+1)) * 1.5
        # Extend the underwater shoal to meet the actual basin depth; never
        # cut it at the rectangular edge of the island bounding box.
        earth = np.maximum(earth, island)
    return np.asarray(earth, np.float32), sea_d, n285, n52, river_lines


def make_trail():
    board_z = southern_shore(-30)
    route = [
        (-3206,1135),(-3209,1110),(-3201,1087),(-3185,1072),
        (-3137,1060),(-3057,1046),(-2965,1014),(-2835,1018),(-2638,973),
        (-2470,987),(-2190,855),(-1970,887),(-1750,780),(-1550,759),
        (-1350,627),(-1160,650),(-1020,605),(-921,659),(-797,667),
        (-690,730),(-518,741),(-346,839),(-225,856),(-125,851),
        (-62,board_z+18),(-30,board_z+18),(12,southern_shore(12)+23),
        (85,southern_shore(85)+28),(180,southern_shore(180)+38),
        (290,southern_shore(290)+56),(430,southern_shore(430)+100),
        (592,807),(715,800),(832,872),(1064,863),(1216,760),(1405,774),
        (1525,829),(1670,827),(1800,878),(1908,868),(1992,820),
        (2085,811),(2112,790),(2093,764),(2005,752),(1987,731),
        (2004,709),(2038,698),(2040,686),(2040,674),(2040,654),(2040,634)]
    return path(route, 4.75)


def burn_trail(line):
    """Return exact segment distances on the grid; the cap matches the encoding."""
    # Only compute around the ~5 km trail, where values can be below the 12m cap.
    field = np.full((N, N), 12., dtype=np.float32)
    for a, b in zip(line[:-1],line[1:]):
        left, top = np.minimum(a, b)-13
        right,bottom = np.maximum(a, b)+13
        xs = slice(max(0,int((left-X0)//DX)), min(N,int((right-X0)//DX)+2))
        zs = slice(max(0,int((top-Z0)//DZ)), min(N,int((bottom-Z0)//DZ)+2))
        vx, vz = b-a
        px, pz = X[0:1,xs]-a[0], Z[zs,0:1]-a[1]
        t = np.clip((px*vx + pz*vz) / (vx*vx+vz*vz), 0, 1)
        dist = np.hypot(px-vx*t,pz-vz*t)
        np.minimum(field[zs,xs], dist, out=field[zs,xs])
    return field


def heights(grid, xy):
    pts = np.atleast_2d(xy)
    coords = np.stack(((pts[:,1]-Z0)/DZ, (pts[:,0]-X0)/DX))
    return ndimage.map_coordinates(grid, coords, order=1)


def relief(terrain, coast_grid, n285, n52):
    # Hypsometric colours + directional hillshade, local ambient occlusion and
    # subtle canopy grain. Water follows this exact elevation raster.
    gz, gx = np.gradient(terrain, DZ, DX)
    inv_len = 1 / np.sqrt(1 + gz*gz + gx*gx)
    light = np.clip((.78*gx + .46*gz + .68) * inv_len, -.35, 1.05)
    horizons = ndimage.gaussian_filter(terrain, sigma=8)-terrain
    shade = .76 + .36*light - np.clip(horizons / 100, 0, .21)
    coarse = n285*.65 + n52*.35
    palette = np.array([[129,157,104],[116,150,91],[99,135,83],[90,121,83],
                       [103,119,90],[133,136,111],[153,151,129],[177,175,152],
                       [209,208,187],[224,221,202]],dtype=np.float32)
    levels = [0,24,60,140,290,475,650,920,1260,1700]
    land = np.stack([np.interp(terrain,levels,palette[:,i]).astype(np.float32)
                     for i in range(3)],axis=-1)
    # Dense forest in the southwest, lighter lowland meadows through the river valley.
    forest = np.exp(-((X+3940)/3210)**2-((Z-1500)/1560)**2)
    grain = RNG.normal(0,1.45,terrain.shape).astype(np.float32)
    jungle = np.clip(.14*coarse + .06*n52 + .88*forest,0,.9) * (1-smooth(65,570,terrain))
    land[...,0] -= jungle*44
    land[...,1] -= jungle*22
    land[...,2] -= jungle*17
    # Mark open meadow, uneven canopy clearings and outcrops through variations
    # in pigment. Sunward highlights and leeside shadows stay in geographic space.
    grove_noise = noise(168)*.51 + noise(77)*.33 + noise(31)*.16
    woods = smooth(-.36,.45,grove_noise + .64*forest - .14) * (1-smooth(320,920,terrain))
    woods *= smooth(1,35,terrain)
    land[...,0] -= 22*woods
    land[...,1] -= 13*woods
    land[...,2] -= 9*woods
    land += (smooth(0,.8,n285)*smooth(1,58,terrain)*(1-woods))[...,None]*np.array([13,9,2],np.float32)
    land *= (shade + .036*coarse)[...,None]
    land += (grain*(1 + 1.10*woods))[...,None]
    # Contour accents every 80 m, strongest on mountain faces.
    contour = np.abs(np.mod(terrain+40,80)-40)
    ink = (1-smooth(.6,2.7,contour)) * smooth(90,350,terrain)
    land *= (1 - ink*.105)[...,None]
    beach = (1-smooth(0,43,coast_grid)) * smooth(0,7,coast_grid)
    sand = np.array([190,184,133],np.float32)
    land += ((sand - land)*beach[...,None])*.33
    depth = smooth(0,36,-terrain)
    water = ((1-depth[...,None])*np.array([117,174,163],np.float32)
             +depth[...,None]*np.array([58,118,139],np.float32))
    water += (.27*grain+1.6*n285)[...,None]
    rgb = np.clip(np.where((terrain<0)[...,None],water,land),0,255).astype(np.uint8)
    image = Image.fromarray(rgb).resize((1800,1500),Image.Resampling.LANCZOS)
    image.save(ROOT/"dist/assets/atlas-v3.webp",quality=91, method=5)


def main():
    terrain, lake_d, coarse, grain, rivers = build_terrain()
    line = make_trail()
    route_band = burn_trail(line)
    floor = float(heights(terrain,SHRINE)[0])
    # Feather a base shelf into the larger ridge. The near-field shrine mesh
    # applies exact steps and the pond at runtime, where sub-metre detail is available.
    sx, sz = X-SHRINE[0], Z-SHRINE[1]
    shoulder = np.hypot(np.maximum(np.abs(sx)-20,0),
                        np.maximum(np.abs(sz-13)-48,0))
    terrace = floor - np.clip(sz-30,0,24)*.4
    terrain += (terrace-terrain) * (1-smooth(0,64,shoulder))
    code = np.rint((terrain+64)*(65535/2048)).clip(0,65535).astype(np.uint16)
    encoded = np.stack([(code>>8).astype(np.uint8),(code & 255).astype(np.uint8),
                        np.rint(route_band*(255/12)).astype(np.uint8)],axis=-1)
    Image.fromarray(encoded).save(ROOT/"godot/atlas_height.png",compress_level=7)
    decoded = code.astype(np.float32)*(2048/65535)-64
    walk_heights = heights(decoded,line)
    steps = np.linalg.norm(np.diff(line,axis=0),axis=1)
    assert np.all(walk_heights>.30), (np.min(walk_heights),line[walk_heights.argmin()])
    assert steps.max()<5 and steps.min()>4
    assert terrain.max()>1000 and terrain.min()>-64 and terrain.max()<1984
    assert np.max(np.abs(decoded-terrain))<.016
    outline = max(contourpy.contour_generator(x=AX,y=AZ,z=lake_d).lines(0),key=len)
    # Count only the main lake polygon, subtracting the exposed islets.
    surface = (lake_d<0)&(terrain<0)
    water_cells = np.count_nonzero(surface)
    lo, hi = 20., 230.
    for _ in range(16):
        border = .5*(lo+hi)
        if water_cells / np.count_nonzero(lake_d<border)>.7:
            lo = border
        else:
            hi = border
    district_border = (lo+hi)*.5
    notch = int(np.argmin(np.abs(line[:,0]+30)+np.abs(line[:,1]-southern_shore(-30)-18)))
    data = {
        "bounds":[X0,Z0,X1,Z1], "grid_size":N,
        "length":int(np.rint(steps.sum())), "line":np.round(line,2).tolist(),
        "origins":[line[0].tolist(),[-30,round(southern_shore(-30)+16,2)],[2041.6,663]],
        "forest":FOREST,"shrine":SHRINE,"temple_floor":round(float(heights(decoded,SHRINE)[0]),3),
        "lake_outline":np.round(outline[::4],1).tolist(),
        "islets":[[v[0],v[1]] for v in ISLETS],
        "islet_dimensions":[list(v[:4]) for v in ISLETS],
        "rivers":rivers,
        "lake_district_shore_width_m":round(district_border,2),
        "lake_district_water_fraction":round(water_cells/np.count_nonzero(lake_d<district_border),4),
        "lake_surface_km2":round(water_cells*DX*DZ/1e6,3),
        "shore_south_at_board":round(southern_shore(-30),2),
        "route_at_lake_m":round(float(steps[:notch].sum()),1),
        "elevation_range_m":[round(float(decoded.min()),2),round(float(decoded.max()),2)]
    }
    (ROOT/"godot/geography-v3.json").write_text(json.dumps(data,separators=(",",":"))+"\n")
    relief(decoded,lake_d,coarse,grain)
    print({k:v for k,v in data.items() if k not in ("line","rivers","islets","islet_dimensions","lake_outline")})
    print("Minimum trail elevation in metres",float(walk_heights.min()))


if __name__ == "__main__":
    main()
