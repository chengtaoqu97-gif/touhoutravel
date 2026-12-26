"""Offline ray visibility for Compatibility. Run after Godot 4.6.3 import.

python3 tools/bake_light.py   (Godot on PATH, numpy, scipy, Pillow)
"""
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates

ROOT = Path(__file__).resolve().parents[1] / "godot"
SPAN = np.array([12000., 10000.])
ORIGIN = np.array([-8500., -5700.])


def decode(path, scale):
    data = np.asarray(Image.open(ROOT / path), dtype=np.float32)
    return (256*data[..., 0]+data[..., 1])*(scale/65535.)


def terrain():
    h = decode("atlas_height.png", 2048.)-64.
    # Add the separate shrine ridges before tracing the valley horizon.
    x, z = [a + np.arange(2049)*d/2048 for a, d in zip(ORIGIN, SPAN)]
    ix = np.flatnonzero((x >= 1230) & (x <= 2910))
    iz = np.flatnonzero((z >= -420) & (z <= 994))
    u, v = np.meshgrid((x[ix]-1230)*512/1680, (z[iz]+420)*512/1414)
    h[np.ix_(iz, ix)] += map_coordinates(
        decode("architecture/hakurei/hakurei_relief.png", 320), (v, u), order=1)
    return h


def horizon(h):
    # 24 azimuths per 23 x 20 m cell. Trace to 5 km, sampling densely close
    # to the receiver. Store sin(elevation), not slope, for stable cliffs.
    base = np.arange(2, 2048, 4)
    floor = np.maximum(h[np.ix_(base,base)], 0.) + 2.
    rays = []
    for theta in np.arange(24)*np.pi/12:
        direction = np.array([np.cos(theta), np.sin(theta)])
        slope = np.zeros_like(floor)
        for distance in np.geomspace(16., 5000., 49):
            delta = np.rint(direction*distance*2048/SPAN).astype(int)
            x, z = (base[None,:]+delta[:,None]).clip(0,2048)
            rise = h[np.ix_(z,x)]-floor
            np.maximum(slope, rise/np.linalg.norm(delta*SPAN/2048), out=slope)
        rays.append(slope/np.sqrt(1.+slope*slope))
    # Six interpolated sectors, denser along the path of the visible sun.
    field = np.stack(rays)
    sectors = [gaussian_filter(.6*field[i]+.2*(field[i-1]+field[i+1]), .67)
               for i in (0,3,6,9,12,18)]
    # Integral of blocked cosine-weighted sky over the upper hemisphere.
    occlusion = gaussian_filter(np.mean(field**2, axis=0), .75)
    # Keep the original single-channel trail intact in the spare channel.
    # It replaces its old binding, so terrain still fits the GLES sampler budget.
    trail = np.asarray(Image.open(ROOT/"architecture/scarlet/scarlet_trail_mask.png").convert("L"))
    left = np.dstack([*sectors[:3], occlusion])
    right = np.dstack([*sectors[3:], trail/255.])
    packed = np.rint(np.hstack([left,right])*255).astype('uint8')
    assert np.array_equal(packed[:,512:,3], trail)
    Image.fromarray(packed).save(ROOT/"sun_paths.png", optimize=True)


def shore(h, trees):
    # 4 m world cells. Ground, crown envelope and distance to the first
    # possible blocker allow bounded reflection rays without a screen copy.
    x,z = np.meshgrid(np.arange(-1022,1024,4),np.arange(-2046,1024,4))
    bed = map_coordinates(h, ((z+5700)*2048/10000, (x+8500)*2048/12000), order=1)
    tops = bed.copy()
    for tx, ty, tz, height in trees:
        radius = max(3., height*.34)
        i, j = int((tx+1024)//4), int((tz+2048)//4)
        patch = np.s_[max(0,j-3):j+4, max(0,i-3):i+4]
        r2 = ((x[patch]-tx)**2+(z[patch]-tz)**2)/(radius*radius)
        tree = ty+height*(.57+.43*np.sqrt(np.maximum(0.,1.-r2)))
        tops[patch] = np.where(r2<1.,np.maximum(tops[patch],tree),tops[patch])
    reach = distance_transform_edt(tops<=0)*4.
    packed = np.dstack([reach/512., (bed+4.)/64., (tops+4.)/64.])
    Image.fromarray(np.rint(255*np.clip(packed,0.,1.)).astype('uint8')).save(
        ROOT/"lake_probes.png", optimize=True)


if __name__ == "__main__":
    with TemporaryDirectory(dir=ROOT.parent) as folder:
        file = Path(folder)/"trees.txt"
        env = dict(os.environ, LAKE_PROBES=str(file), XDG_DATA_HOME=folder)
        subprocess.run(["godot","--headless","--path",str(ROOT),"--script",
                        "../tools/shore_probes.gd","--","--native-ui"], env=env, check=True)
        trees = np.loadtxt(file)
        assert len(trees)>1000
        h = terrain()
        shore(h,trees)
        horizon(h)
        print("Light bake complete:",len(trees),"shore and island trees")
