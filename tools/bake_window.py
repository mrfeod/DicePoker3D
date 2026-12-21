"""Run from Blender with --background --python tools/bake_window.py.
Rebuild the mesh first with build_candle.py after changing its shape or UVs.
"""
from pathlib import Path
import math
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
import build_candle

SIZE = 2048
# WindowLight relative to Candle/MeshInstance3D in Main.tscn, in Blender axes.
azimuth = -0.65 - 0.872665
elevation = 0.73
sun = Vector((math.sin(azimuth)*math.cos(elevation),
              -math.cos(azimuth)*math.cos(elevation), math.sin(elevation)))

# Integrate a soft window at every covered texel.
SAMPLES = 16
u = sun.orthogonal().normalized()
v = sun.cross(u)
rays = []
for i in range(SAMPLES):
    theta = i*2.39996323
    radius = 0.24*math.sqrt((i+0.5)/SAMPLES)
    rays.append((sun + radius*(math.cos(theta)*u + math.sin(theta)*v)).normalized())

def visibility(point, normal):
    origin = Vector(point) + Vector(normal)*0.00035
    return sum(tree.ray_cast(origin,d)[0] is None for d in rays)/len(rays)

def smooth(a, b, value):
    t = np.clip((value-a)/(b-a), 0, 1)
    return t*t*(3-2*t)

mesh = build_candle.build()
mesh.update()
tree = BVHTree.FromPolygons([v.co for v in mesh.vertices],
                            [f.vertices[:] for f in mesh.polygons], all_triangles=True)
uv = mesh.uv_layers.active.data
image = np.zeros((SIZE,SIZE,4),dtype=np.float32)
covered = np.zeros((SIZE,SIZE),dtype=bool)
for face in mesh.polygons:
    # Rasterize at texel centers in Blender's bottom-up image coordinates.
    a,b,c = np.array([uv[i].uv[:] for i in face.loop_indices])*SIZE-0.5
    lo = np.ceil(np.minimum(np.minimum(a,b),c)).astype(int)
    hi = np.floor(np.maximum(np.maximum(a,b),c)).astype(int)
    y,x = np.mgrid[lo[1]:hi[1]+1,lo[0]:hi[0]+1]
    if not x.size:
        continue
    matrix = np.column_stack((b-a,c-a))
    if abs(np.linalg.det(matrix)) < 1e-8:
        continue
    s,t = np.linalg.inv(matrix) @ np.array([x.ravel()-a[0],y.ravel()-a[1]])
    keep = (s>=-1e-7)&(t>=-1e-7)&(s+t<=1.0000001)
    x,y = x.ravel()[keep],y.ravel()[keep]
    if not len(x):
        continue
    weights = np.column_stack((1-s-t,s,t))[keep]
    points = weights @ np.array([mesh.vertices[i].co[:] for i in face.vertices])
    normals = weights @ np.array([mesh.vertices[i].normal[:] for i in face.vertices])
    normals /= np.linalg.norm(normals,axis=1,keepdims=True)
    nl = normals @ np.array(sun[:])
    outward = smooth(0.03,0.11,(normals[:,:2]*points[:,:2]).sum(axis=1))
    wrap = 0.28*outward
    image[y,x,0] = np.maximum(nl+wrap,0)/(1+wrap)
    image[y,x,1] = (0.15+0.54*outward)*smooth(-0.65,0.24,nl)
    # First occluder along the window direction, including the wick and drips.
    image[y,x,2] = [visibility(p,n) for p,n in zip(points,normals)]
    # Alpha stores the flame visibility at the wick. Keep a separate coverage
    # mask for atlas padding, since fully shadowed wax also has zero visibility.
    to_light = np.array((0.003,0.0237,0.52))-points
    image[y,x,3] = [tree.ray_cast(Vector(p)+Vector(n)*0.00035,Vector(d).normalized(),float(length))[0] is None
                    for p,n,d,length in zip(points,normals,to_light,np.linalg.norm(to_light,axis=1))]
    covered[y,x] = True

# Extend the cylindrical seam before filtering, then pad islands for mipmaps.
left,right = round(0.02*SIZE),round(0.98*SIZE)
wall = image[round(0.15*SIZE):round(0.98*SIZE)]
assert covered[round(0.15*SIZE):round(0.98*SIZE),left:right].all()
covered[round(0.15*SIZE):round(0.98*SIZE),left-32:right+32] = True
wall[:,left-32:left] = wall[:,right-32:right]
wall[:,right:right+32] = wall[:,left:left+32]
for _ in range(8):
    for axis in (0,1):
        for step in (-1,1):
            src = np.roll(image,step,axis)
            mask = ~covered & np.roll(covered,step,axis)
            covered[mask] = True
            image[mask] = src[mask]
# Feather only visibility, preserving the normal detail in both light terms.
vis = image[:,:,2]
for _ in range(3):
    for axis in (0,1):
        vis[:] = sum(np.roll(vis,i,axis) for i in range(-5,6))/11
for axis in (0,1):
    image[:,:,3] = sum(np.roll(image[:,:,3],i,axis) for i in range(-3,4))/7
out = bpy.data.images.new('Window',SIZE,SIZE,alpha=True,float_buffer=False)
out.colorspace_settings.name = 'Non-Color'
out.alpha_mode = 'CHANNEL_PACKED'
out.pixels.foreach_set(image.ravel())
out.filepath_raw = str(Path(__file__).resolve().parents[1]/'assets'/'wax_window.png')
out.file_format = 'PNG'
out.save()
