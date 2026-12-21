"""Run from Blender with --background --python tools/bake_window.py.
First run godot --headless --script tools/export_wax_table.gd.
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
import wax_uv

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
    n = Vector(normal)
    energy = visible = 0.0
    for d in rays:
        cosine = n.dot(d)
        if cosine > 0 and tree.ray_cast(origin,d)[0] is None:
            energy += cosine
            visible += 1
    return energy/SAMPLES, visible/SAMPLES

mesh = build_candle.build()
mesh.update()
root = Path(__file__).resolve().parents[1]
vertices = [v.co[:] for v in mesh.vertices]
faces = [f.vertices[:] for f in mesh.polygons]
wax_faces = len(faces)
table = np.fromfile(root/'build/wax_table.bin',dtype='<f4').reshape(-1,3)
faces.extend((np.arange(len(table)).reshape(-1,3)+len(vertices)).tolist())
vertices.extend(table.tolist())
tree = BVHTree.FromPolygons(vertices,faces,all_triangles=True)

# Cosine-weighted hemispherical integration at each vertex. Store the open
# hemisphere and the first diffuse bounce separately for each light, so that
# extinguishing the flame does not change reflected moonlight.
def indirect(vertex):
    n = vertex.normal
    start = vertex.co+n*0.00035
    tangent = n.orthogonal().normalized()
    bitangent = n.cross(tangent)
    sky = moon = fire = 0.0
    for i,(x,y,z) in enumerate(samples):
        d = tangent*x + bitangent*y + n*z
        hit,normal,index,_ = tree.ray_cast(start,d)
        if hit is None:
            sky += 1
            continue
        if normal.dot(d)>0:
            normal.negate()
        origin = hit+normal*0.00035
        # Mean diffuse reflectance of wood vs. wax. Modulate hue at runtime.
        reflectance = 0.32 if index>=wax_faces else 0.65
        w = rays[i%SAMPLES]
        cosine = normal.dot(w)
        if cosine>0 and tree.ray_cast(origin,w)[0] is None:
            moon += reflectance*cosine
        delta = lamp-origin
        distance = delta.length
        cosine = normal.dot(delta.normalized())
        if cosine>0 and tree.ray_cast(origin,delta.normalized(),distance)[0] is None:
            fire += reflectance*cosine/max(distance*4,1.0)
    return np.array((sky,moon,fire))/len(samples)

lamp = Vector((0.003,0.0237,0.57))
samples = []
for i in range(256):
    a = 2.39996323*i
    r = math.sqrt((i+0.5)/256)
    samples.append((r*math.cos(a),r*math.sin(a),math.sqrt(1-r*r)))
bounce = np.array([indirect(vertex) for vertex in mesh.vertices])
fill = np.zeros((SIZE,SIZE,3),dtype=np.float32)
image = np.zeros((SIZE,SIZE,4),dtype=np.float32)
covered = np.zeros((SIZE,SIZE),dtype=bool)
for x,y,face,weights,points,normals in wax_uv.texels(mesh,SIZE):
    fill[y,x] = weights @ bounce[list(face.vertices)]
    # Integrate cosine and visibility together at grazing angles.
    image[y,x,0],image[y,x,2] = np.array([visibility(p,n) for p,n in zip(points,normals)]).T
    # Alpha stores the flame visibility at the wick. Keep a separate coverage
    # mask for atlas padding, since fully shadowed wax also has zero visibility.
    to_light = np.array((0.003,0.0237,0.52))-points
    image[y,x,3] = [tree.ray_cast(Vector(p)+Vector(n)*0.00035,Vector(d).normalized(),float(length))[0] is None
                    for p,n,d,length in zip(points,normals,to_light,np.linalg.norm(to_light,axis=1))]
    covered[y,x] = True

image = np.concatenate((image,fill),axis=2)
wax_uv.pad(image,covered)
# Diffuse the incident irradiance along the unrolled surface. The two
# axes have different texel densities: circumference ~0.9, profile ~1.4.
# Repeated box filters approximate a Gaussian without a SciPy dependency.
diffuse = image[:,:,0].copy()
for _ in range(3):
    for axis,width in ((0,9),(1,17)):
        padded = np.pad(diffuse,((width+1,width),(0,0)) if axis==0 else
                        ((0,0),(width+1,width)),mode='edge')
        sums = padded.cumsum(axis=axis,dtype=np.float64)
        span = 2*width+1
        diffuse[:] = (np.take(sums,np.arange(SIZE)+span,axis=axis) -
                      np.take(sums,np.arange(SIZE),axis=axis))/span
image[:,:,1] = diffuse
vis = image[:,:,2]
for _ in range(3):
    for axis in (0,1):
        vis[:] = sum(np.roll(vis,i,axis) for i in range(-5,6))/11
for axis in (0,1):
    image[:,:,3] = sum(np.roll(image[:,:,3],i,axis) for i in range(-3,4))/7
out = bpy.data.images.new('Window',SIZE,SIZE,alpha=True,float_buffer=False)
out.colorspace_settings.name = 'Non-Color'
out.alpha_mode = 'CHANNEL_PACKED'
out.pixels.foreach_set(image[:,:,:4].copy().ravel())
out.filepath_raw = str(Path(__file__).resolve().parents[1]/'assets'/'wax_window.png')
out.file_format = 'PNG'
out.save()


# Indirect lighting is smooth; a quarter-resolution RGB atlas is sufficient.
small = SIZE//4
rgb = image[:,:,4:].reshape(small,4,small,4,3).mean(axis=(1,3))
data = np.ones((small,small,4),dtype=np.float32)
# The fire bounce is often below 1/255. Encode amplitude rather than
# irradiance so the darkest reflections survive an 8-bit texture.
data[:,:,:3] = np.sqrt(rgb)
ind = bpy.data.images.new('Wax bounce',small,small,alpha=False,float_buffer=False)
ind.colorspace_settings.name = 'Non-Color'
ind.pixels.foreach_set(data.ravel())
ind.filepath_raw = str(root/'assets'/'wax_bounce.png')
ind.file_format = 'PNG'
ind.save()
