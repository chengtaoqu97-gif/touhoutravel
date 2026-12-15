"""Build the local Hakurei ridge height/forest overlay, without touching the main atlas."""
from pathlib import Path
import json
import re

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent
SITE_SCRIPT = ROOT / "godot/scripts/env/shrine_hills.gd"
SRC = SITE_SCRIPT.read_text()
def terms(key):
    return tuple(float(x) for x in re.search(rf"const {key} := \w+\(([^)]+)\)", SRC)[1].split(","))
origin = np.array(terms("CENTER"))
left, rear, width, depth = terms("ENVELOPE")
nx, nz = map(int, terms("SAMPLES"))
MAX_DELTA = float(re.search(r"const MAX_DELTA := ([0-9.]+)", SRC)[1])
x, z = np.meshgrid(np.linspace(left,left+width,nx), np.linspace(rear,rear+depth,nz))

def smooth(a,b,u):
    u = np.clip((u-a)/(b-a),0.,1.)
    return u*u*(3.-2.*u)

def ridge(cx,cz,along,across,angle,amp,phase):
    c,s=np.cos(angle),np.sin(angle)
    dx,dz=x-cx,z-cz
    u,v=(c*dx+s*dz)/along,(-s*dx+c*dz)/across
    bends=v+.17*np.sin(u*3.1+phase)+.093*np.sin(u*6.8+2.2*phase)
    crest=np.maximum(1.-u*u-bends*bends,0.)**1.77
    ribs=.882+.083*np.cos(5.5*u+4.1*bends+phase)+.045*np.cos(12.4*u-8.7*bends)
    return amp*crest*ribs

# Asymmetric ridges folded into the existing high eastern terrain. A larger
# spur sits behind the shrine, with a lower broken shoulder to the northwest.
ridges=np.stack([
    ridge(-48,-392,434,206,-.29,222,.1),
    ridge(169,-522,402,169,-.67,224,.85),
    ridge(311,-284,344,131,-.95,143,1.38),
    ridge(-164,-249,238,132,-.75,105,2.17),
    ridge(-420,-460,308,150,-.49,105,2.65),
    ridge(392,-645,320,183,-.57,137,1.72),
    ridge(41,-770,289,140,-.18,132,2.90),
    ridge(223,-78,171,101,-.86,67,1.81),
],axis=0)
highest=np.max(ridges,axis=0)
relief=highest+.30*(ridges.sum(axis=0)-highest)

# Keep every centimetre of the hall/courts/circle/stone stairs and preserve
# the existing trail and every height sample around the open south/west side.
yard=np.hypot(np.maximum(abs(x-3.)-62.,0.),np.maximum(abs(z+6.)-72.,0.))
turn=smooth(9.,94.,yard)
north=smooth(-8.,100.,-z)
eastern=smooth(120.,272.,x)*.94
protected=turn*np.maximum(north,eastern)
edge=smooth(left,left+70,x)*(1.-smooth(left+width-70,left+width,x))
edge*=smooth(rear,rear+85,z)*(1.-smooth(rear+depth-75,rear+depth,z))

coords=np.array(json.loads((ROOT/"godot/geography-v3.json").read_text())["line"])-origin
distance_sq=np.full(x.shape, 1e12)
for a,b in zip(coords[:-1],coords[1:]):
    if max(a[0],b[0])<left-80 or min(a[0],b[0])>left+width+80: continue
    if max(a[1],b[1])<rear-80 or min(a[1],b[1])>rear+depth+80: continue
    ab=b-a
    t=np.clip(((x-a[0])*ab[0]+(z-a[1])*ab[1])/np.dot(ab,ab),0.,1.)
    distance_sq=np.minimum(distance_sq,(x-a[0]-t*ab[0])**2+(z-a[1]-t*ab[1])**2)
dist=np.sqrt(distance_sq)
anchored=smooth(25.,92.,dist)
delta=relief*edge*protected*anchored

# Plant lower slopes and the back of the plateau, not the engineered shrine
# court, cliffs, stairs, or the west-facing overlook. Woodland fades at edges.
gr=np.gradient(delta,float(depth)/(nz-1),float(width)/(nx-1))
pitch=np.hypot(gr[0],gr[1])
rearwood=(1.-smooth(.50,1.10,np.hypot((x-44.)/630.,(z+304.)/510.)))
rearwood*=smooth(25.,134.,-z)
eastwood=(1.-smooth(.30,1.12,np.hypot((x-260.)/460.,(z+54.)/390.)))
eastwood*=smooth(83.,155.,x)*.86
patch=.78+.13*np.sin(x*.036+z*.027)*np.sin(z*.046-x*.018)+.09*np.cos(x*.083+z*.062)
grove=np.maximum(rearwood,eastwood)*edge*patch
grove*=smooth(6.,52.,yard)*smooth(10.,37.,dist)*(1.-.63*smooth(.70,1.35,pitch))
q=np.uint16(np.rint(np.clip(delta/MAX_DELTA,0.,1.)*65535))
encoded=np.stack([(q>>8).astype("uint8"),(q&255).astype("uint8"),
                  np.rint(np.clip(grove,0.,1.)*255.).astype("uint8")],axis=2)
file=ROOT/"godot/architecture/hakurei/hakurei_relief.png"
Image.fromarray(encoded).save(file,optimize=True)
print(f"{file.name} {nx}x{nz}: local rise up to {delta.max():.1f} m, preserved route and courtyard, {file.stat().st_size} bytes.")
