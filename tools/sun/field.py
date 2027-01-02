"""Build the garden visibility volume and petal/leaf shader lookup from numeric data.
Run lightmap.gd -- DIR, python3 field.py DIR, lightmap.gd -- DIR pack.
"""
from pathlib import Path
import sys
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates, maximum_filter

path = Path(sys.argv[1])


def pack(name, channels):
    data = np.stack(channels, axis=-1)
    np.rint(data.clip(0, 1)*255).astype("u1").tofile(path/(name+".rgba"))


def visibility():
    # Local X/Z bounds of slope.res. Height samples are centred on texels.
    h, w = 844, 1024
    z, x = np.mgrid[:h, :w].astype("f")
    x = (x+.5)*(408/w)-204
    z = (z+.5)*(336/h)-180
    terrain = np.fromfile(path/"soil.f32", "<f4").reshape(337, 409)
    floor = map_coordinates(terrain, (z+180, x+204), order=1)
    sprouts = np.zeros_like(floor)
    for name in ["flowers", "tree"]:
        p = np.fromfile(path/(name+".f32"), "<f4").reshape(-1, 12)
        rows = ((p[:, 11]+180)*(h/336)).astype(int)
        cols = ((p[:, 3]+204)*(w/408)).astype(int)
        if name == "flowers":
            np.maximum.at(sprouts, (rows, cols), 1.74*p[:, 5])
            density = gaussian_filter((sprouts > 0).astype("f"), 2.5)
            tops = np.maximum(sprouts, .58*maximum_filter(sprouts, 3))
        else:
            for r, c, scale in zip(rows, cols, p[:, 5]):
                at = np.s_[r-11:r+12, c-11:c+12]
                radius = ((x[at]-x[r,c])**2+(z[at]-z[r,c])**2)/(3.2*scale)**2
                tops[at] = np.maximum(tops[at], 10*scale*np.sqrt(np.maximum(0, 1-radius)))
    # Only the roof footprint blocks the sky, keep the approaches open.
    roof = np.maximum(abs(x+12)/6.37, abs(z+4)/5.1)
    tops = np.where(roof < 1, 8.38-3.8*roof-floor, tops)
    tops = np.where((abs(x-7.74)<1.63)&(abs(z+26)<.55), 7.58-floor, tops)
    envelope = floor+tops
    occlusion = np.zeros_like(floor)
    # Integrate cos-weighted sky obstruction along 16 azimuths. The direct
    # ray is evaluated separately in the shader and follows the world clock.
    for angle in np.arange(16)*(np.pi/8):
        slope = np.zeros_like(floor)
        for step in [1, 2, 4, 7, 11, 17, 26, 42, 68]:
            dx, dz = np.rint(step*np.array([np.cos(angle), np.sin(angle)])).astype(int)
            r, c = slice(max(0,-dz), min(h,h-dz)), slice(max(0,-dx), min(w,w-dx))
            sample = envelope[r.start+dz:r.stop+dz,c.start+dx:c.stop+dx]
            slope[r,c] = np.maximum(slope[r,c], (sample-floor[r,c]-.23)/(.399*np.hypot(dx,dz)))
        occlusion += (slope*slope)/(1+slope*slope)/16
    pack("horizon", [(floor+4)/44, tops/14, gaussian_filter(occlusion,.82), density*2.2])


def floret():
    # Polar petal profiles. Two offset whorls with folded, fluted edges.
    y, x = (np.mgrid[:512,:512]+.5)/256-1
    radius = np.hypot(x,y)
    angle = np.arctan2(y,x)
    rgb = np.zeros((512,512,3))
    alpha = np.zeros_like(radius)
    for count, turn, length, gain in [(24, .12, .94, .82), (21, 0., .87, 1.)]:
        step = 2*np.pi/count
        index = np.rint((angle+turn+.044*radius)/step)
        phase = index*step
        along = (radius-.27)/(length-.27+.045*np.cos(phase*7))
        across = (angle+turn+.044*radius-phase)/step
        width = (.73+.09*np.sin(phase*5))*np.sin(np.pi*along.clip(0,1))**.68
        edge = np.abs(across)/np.maximum(.001, width)
        inside = (edge < 1)&(along < 1)
        groove = .032*np.cos(across*31)-.086*np.exp(-across**2*390)
        relief = gain*(.98+groove-.18*edge.clip(0,1)**2+.027*np.sin(phase*9))
        tint = np.stack([1+.04*along, .45+.43*along, .025+.16*along**2], axis=2)
        rgb[inside] = (tint*relief[:,:,None])[inside]
        alpha[inside] = 1
    disc = radius<.394+.008*np.sin(angle*51)
    ring = np.exp(-((radius-.365)*39)**2)
    rgb[disc] = np.column_stack([.26+.35*ring[disc],.113+.185*ring[disc],.063+.02*ring[disc]])
    alpha[disc] = 1
    for i in range(890):
        a = i*np.pi*(3-np.sqrt(5))
        r = np.sqrt(i/890)*.388
        u, v = np.rint(256+256*r*np.array([np.cos(a),np.sin(a)])).astype(int)
        sy, sx = np.mgrid[-3:4,-3:4]
        seed = np.maximum(0,1-(sx*sx+sy*sy)/10)
        sparkle = np.maximum(0,1-((sx-1)**2+(sy+1)**2)/5)
        color = np.array([.46,.285,.11]) if r>.319 else np.array([.17,.101,.043])
        rgb[v-3:v+4,u-3:u+4] += (.38*seed+.7*sparkle)[:,:,None]*color
    # The lower third stores a serrated leaf with paired lateral veins.
    t, s = (np.mgrid[:256,:512]+.5)/np.array([256,256])[:,None,None]
    s -= 1
    b = abs(s)
    w = .91*np.sin(np.pi*t**.67)**.73+.024*np.sin(t*101)
    veins = np.exp(-np.square(63*(np.mod(t-b*.26-b*b*.08,.143)-.071)))
    veins += 1.7*np.exp(-np.square(s*44))
    leaf = np.array([.30,.50,.16])*(.80+.23*t+.12*s+.24*veins+.04*np.cos(s*23))[:,:,None]
    rgba = np.concatenate([np.dstack((rgb,alpha)), np.dstack((leaf,b<w))])
    pack("floret", np.moveaxis(rgba,2,0))


def clusters():
    # Seamless mipmapped overhead cover. R/G/B encode petals, disc and
    # leaves, not illumination. Keep the channels separate as the sun sets.
    rng = np.random.default_rng(684)
    mat = np.zeros((512, 512, 4), "f")
    mat[:, :, 3] = 1
    z, x = np.mgrid[-22:23,-22:23]
    for i in rng.permutation(18*18):
        r, c = divmod(i, 18)
        u, v = np.rint((np.array([c,r])+rng.uniform(-.38,.38,2))*512/18).astype(int)
        radius = np.hypot(x,z*rng.uniform(.85,1.15))/rng.uniform(11,19)
        radius *= 1+.06*np.sin(13*np.arctan2(z,x)+i)
        at = (z+v)%512, (x+u)%512
        patch = mat[at]
        patch[:,:,2] = np.maximum(patch[:,:,2], (.5+.5*np.sin(x/5+i))*np.exp(-radius**2))
        patch[radius<1, 0] = rng.uniform(.71,1.)
        patch[radius<1, 1] = (radius[radius<1]<.39)
        mat[at] = patch
    pack("clusters", np.moveaxis(mat,2,0))


clusters()
visibility()
floret()
