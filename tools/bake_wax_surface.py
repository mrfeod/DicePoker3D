"""Blender --background --python tools/bake_wax_surface.py after bake_wax.gd.
Bake the triplanar noise gradient in object space and RGB transmission.
"""
import sys
from pathlib import Path

import bpy
import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).parent))
import build_candle
import wax_uv

SIZE = 512
assets = Path(__file__).resolve().parents[1]/"assets"
source = bpy.data.images.load(str(assets/"wax_grain.png"))
source.colorspace_settings.name = "Non-Color"
pixels = np.empty((source.size[1],source.size[0],4),np.float32)
source.pixels.foreach_get(pixels.ravel())
noise = pixels[::-1,:,:2]


def sample(uv):
    coords = np.clip(uv*np.array(source.size)-0.5,0,np.array(source.size)-1.001)
    x,y = coords.astype(int).T
    u,v = (coords-coords.astype(int)).T[:,:,None]
    return ((1-v)*((1-u)*noise[y,x]+u*noise[y,x+1]) +
            v*((1-u)*noise[y+1,x]+u*noise[y+1,x+1]))


mesh = build_candle.build()
mesh.update()
data = np.zeros((SIZE,SIZE,8),np.float32)
covered = np.zeros((SIZE,SIZE),bool)
for x,y,_,_,points,normals in wax_uv.texels(mesh,SIZE):
    covered[y,x] = True
    data[y,x,:3] = points[:,[0,2,1]]*[1,1,-1]
    data[y,x,3:6] = normals[:,[0,2,1]]*[1,1,-1]
p = data[covered,:3]
n = data[covered,3:6]
weights = n**4
weights /= weights.sum(axis=1,keepdims=True)
uv = p*0.92+0.5
grain = np.zeros((len(p),2))
gradient = np.zeros_like(p)
for axis,pair in enumerate(((2,1),(0,2),(0,1))):
    plane = uv[:,pair]
    grain += weights[:,axis,None]*sample(plane)
    for j,k in enumerate(pair):
        step = np.eye(2)[j]*0.5/source.size[j]
        change = sample(plane+step)[:,1]-sample(plane-step)[:,1]
        gradient[:,k] += weights[:,axis]*change*source.size[j]*0.92
gradient -= n*(n*gradient).sum(axis=1,keepdims=True)
# Signed normal perturbation, then cloud density.
data[covered,:3] = 0.5 - 0.00085*gradient/0.16
data[covered,3] = grain[:,0]
radius = np.linalg.norm(p[:,[0,2]]-[0.008,-0.013],axis=1)
path = np.hypot(np.maximum(radius-0.105,0),np.maximum(0.405-p[:,1],0))
data[covered,4:7] = np.exp(-path[:,None]*[8.5,15.0,30.0])
data[covered,7] = grain[:,1]
wax_uv.pad(data,covered)
for start,name in [(0,'wax_detail'),(4,'wax_transmission')]:
    out = bpy.data.images.new(name,SIZE,SIZE,alpha=True)
    out.colorspace_settings.name = 'Non-Color'
    out.alpha_mode = 'CHANNEL_PACKED'
    out.pixels.foreach_set(data[:,:,start:start+4].copy().ravel())
    out.filepath_raw = str(assets/(name+'.png'))
    out.file_format = 'PNG'
    out.save()
