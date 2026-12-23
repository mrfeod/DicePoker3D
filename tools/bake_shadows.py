"""Blender --background --python tools/bake_shadows.py after build_candle.py.
Project the HD candle into the two light spaces, independent of the camera.
"""
import math
from pathlib import Path
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ASSETS = Path(__file__).resolve().parents[1]/"assets"
SIZE = 512
HD_WICK_XZ = (4.935,-0.57)
sun = Vector((math.sin(-0.65)*math.cos(0.73), math.sin(0.73), math.cos(0.65)*math.cos(0.73)))
c,s = math.cos(0.872665),math.sin(0.872665)

def candle_tree(name, scale):
    verts, faces = [], []
    for line in (ASSETS.parent/'models'/name).read_text().splitlines():
        if line.startswith('v '):
            x,y,z = map(float,line.split()[1:])
            verts.append((5+scale*(c*x+s*z),2+scale*y,-0.5+scale*(c*z-s*x)))
        elif line.startswith('f '):
            faces.append([int(i.split('/')[0])-1 for i in line.split()[1:]])
    return BVHTree.FromPolygons(verts,faces,all_triangles=True)

tree = candle_tree('candle_modern.obj',4.0)
# Match the Classic stencil silhouette and lamp, keeping HD penumbra filtering.
rim = candle_tree('candle.obj',3.9)
projection = Vector((5.0,4.35,-0.5))

def save(name, data):
    img = bpy.data.images.new(name,data.shape[1],data.shape[0],alpha=True)
    img.colorspace_settings.name = 'Non-Color'
    img.alpha_mode = 'CHANNEL_PACKED'
    img.pixels.foreach_set(data[::-1].astype(np.float32).ravel())
    img.filepath_raw = str(ASSETS/name)
    img.file_format = 'PNG'
    img.save()

# R/G store blocker height (zero = no blocker). BA store soft coverage.
maps = np.zeros((SIZE,SIZE,4),np.float32)
for row in range(SIZE):
    v = (row+0.5)/SIZE
    for col in range(SIZE):
        u = (col+0.5)/SIZE
        p = Vector((3+7*u,0,-6+8*v))
        hit = tree.ray_cast(p+sun*9,-sun)[0]
        if hit is not None:
            maps[row,col,0] = max(0.01,hit.y/4.28)
        ray = Vector(((u-0.5)*6,-1,(v-0.5)*6))
        hit = rim.ray_cast(projection,ray.normalized())[0]
        if hit is not None:
            maps[row,col,1] = max(0.01,hit.y/4.28)
for i,width in enumerate([5,3]):
    mask = (maps[:,:,i]>0).astype(np.float32)
    # Keep the blocker height valid throughout the penumbra.
    for _ in range(3):
        for axis in (0,1):
            mask = sum(np.roll(mask,j,axis) for j in range(-width,width+1))/(2*width+1)
            h = maps[:,:,i]
            expanded = np.maximum(np.roll(h,width,axis),np.roll(h,-width,axis))
            h[h==0] = expanded[h==0]
    maps[:,:,i+2] = mask
save('candle_depth.png',maps)

# World-space light falloff, wood occlusion and transmitted amber light.
# Match the 40-unit board repeat, covering x,z = [-20,20].
n = 1024
z,x = (np.mgrid[:n,:n]+0.5)*40/n-20
r = np.hypot(x-HD_WICK_XZ[0],z-HD_WICK_XZ[1])
d = 0.76*x-0.65*z+3.2
def smooth(a,b,t):
    t = np.clip((t-a)/(b-a),0,1)
    return t*t*(3-2*t)
light = np.zeros((n,n,4),np.float32)
light[:,:,0] = (0.34+np.exp(-0.021*d*d)*(0.94-0.59*np.exp(-0.48*d*d)))/1.28
light[:,:,1] = (0.06+0.78*smooth(2.7,7,r)+1.15*smooth(8,15,r))/2
light[:,:,3] = np.exp(-0.16*r*r)
wood = bpy.data.images.load(str(ASSETS/'table_texture_hd.png'))
wood.colorspace_settings.name = 'Non-Color'
wood.scale(n,n)
pixels = np.empty(n*n*4,np.float32)
wood.pixels.foreach_get(pixels)
height = pixels.reshape(n,n,4)[::-1,:,1]
nearby = sum(np.roll(height,j,axis) for axis in (0,1) for j in (-4,-1,1,4))/8
ao = 1.0-np.clip((nearby-height)*0.65,0.0,0.25)
light[:,:,2] = ao[((55-z)*n/40).astype(int)%n,((50-x)*n/40).astype(int)%n]
save('board_light.png',light)
