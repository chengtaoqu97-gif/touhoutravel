"""A terrain paint mask following the untouched route in geography-v3.json."""
from pathlib import Path
import json
import re

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent
source = (ROOT/"godot/scripts/env/shrine_approach.gd").read_text()
ox,oz,w,h = map(float, re.search(r"const TEXTURE_RECT := Rect2\(([^)]+)\)",source)[1].split(","))
data = json.loads((ROOT/"godot/geography-v3.json").read_text())
route = np.asarray(data["line"][-105:])-np.asarray(data["shrine"])
nx,nz=768,736
x,z=np.meshgrid(ox+(np.arange(nx)+.5)*w/nx,oz+(np.arange(nz)+.5)*h/nz)
dist2=np.full_like(x,1e8)
toward_gate=np.zeros_like(x)
elapsed=0.
for a,b in zip(route[:0:-1],route[-2::-1]):
    dx,dz=b-a
    length=np.linalg.norm(b-a)
    t=np.clip(((x-a[0])*dx+(z-a[1])*dz)/length**2,0.,1.)
    d=(x-a[0]-dx*t)**2+(z-a[1]-dz*t)**2
    toward_gate=np.where(d<dist2,elapsed+t*length,toward_gate)
    dist2=np.minimum(dist2,d)
    elapsed+=length

def smooth(a,b,x):
    q=np.clip((x-a)/(b-a),0.,1.)
    return q*q*(3.-2.*q)

distance=np.sqrt(dist2)
edge=smooth(ox,ox+3,x)*(1.-smooth(ox+w-3,ox+w,x))*smooth(oz,oz+3,z)*(1.-smooth(oz+h-3,oz+h,z))
carry=smooth(53.1,54.06,z)*(1.-smooth(301.,337.,toward_gate))*edge
toe=1.-smooth(58.,72.,z)
half_width=1.22+1.10*toe
noise=(.11*np.sin(x*.83+z*.62)+.09*np.cos(z*.59-x*.94)+.05*np.sin(x*2.14+z*1.46))*(.7+.30*(1.-toe))
road=(1.-smooth(half_width-.26,half_width+.60,distance+noise))*carry
correct_old=(1.-smooth(3.3,8.2,distance))*carry
stone=1.-smooth(56.7,69.8,z)
pixels=np.uint8(np.round(np.stack([road,correct_old,stone],axis=2)*255))
target=ROOT/"godot/architecture/hakurei/hakurei_approach_mask.png"
Image.fromarray(pixels).save(target,optimize=True)
print(f"{target.name}: terrain paint follows final ~337 m of existing switchback; width tapers to stone foot.")
