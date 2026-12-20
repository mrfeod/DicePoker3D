"""Regenerate models/candle_modern.obj with Blender 4.4.

blender --background --factory-startup --python-exit-code 1 --python tools/build_candle.py
"""
import math
from math import cos, sin, exp, tau
from pathlib import Path

import bmesh
import bpy
from mathutils.bvhtree import BVHTree

SEGMENTS = 112
BODY_ROWS = 51
RADIUS = 0.142
# Coordinates in the unscaled, Y-up model, aligned to the particle emitter.
TIP = (0.00296, -0.0237)
# Azimuth, bottom height, half-width in radians, wax buildup.
RUNS = [
    (0.12, 0.13, 0.105, 0.014), (0.68, -0.18, 0.15, 0.024),
    (1.01, 0.16, 0.10, 0.016), (1.47, 0.31, 0.15, 0.016),
    (2.06, -0.41, 0.19, 0.023), (2.49, 0.06, 0.12, 0.013),
    (3.32, 0.24, 0.18, 0.018), (3.74, -0.13, 0.11, 0.017),
    (4.59, -0.36, 0.14, 0.019), (4.87, 0.27, 0.12, 0.015),
    (5.53, 0.03, 0.15, 0.018), (5.92, 0.28, 0.095, 0.011),
]


def bell(t):
    return exp(-t*t)


def side(a, y):
    r = RADIUS + 0.003*cos(3*a+2*y) + 0.002*sin(5*a-3*y)
    r += 0.0012*sin(11*a+6*y) + 0.0006*cos(17*a-10*y)
    for direction, end, width, height in RUNS:
        # A shallow trail ending in a heavier, rounded drop.
        d = y-end
        if d < -0.055:
            continue
        center = direction + 0.032*sin(13*y+direction) + 0.07*d*sin(4*direction)
        tip = bell(d/0.029)
        arc = 2*sin((a-center)/2)/(width*(0.78+0.46*tip))
        r += height*bell(arc)*(0.75/(1+exp(-d/0.006)) + 0.94*tip)
    return r


def profile(a):
    c, s = cos(a), sin(a)
    rings = []
    def ring(radius, y, x=0.0, z=0.0):
        rings.append((x+c*radius, -(z+s*radius), y))

    # Rounded, scalloped puddle with a second layer of partly cooled wax.
    outer = 0.233 + 0.027*cos(3*a+1) + 0.015*sin(5*a) + 0.012*cos(8*a-1)
    outer += 0.006*sin(13*a) + 0.004*cos(19*a)
    outer = max(outer, 0.196)
    foot = side(a,-0.405)
    ridge = 0.008*sin(4*a+1)+0.004*cos(7*a)
    for fraction, y, weight in [
        (0.80,-0.4997,0), (0.95,-0.499,0), (0.99,-0.496,0),
        (1,-0.491,0), (0.99,-0.485,0.15), (0.94,-0.481,0.30),
        (0.79,-0.478,0.42), (0.58,-0.475,0.5), (0.47,-0.468,0.6),
        (0.41,-0.461,0.8), (0.29,-0.457,1), (0.12,-0.45,1),
        (0.03,-0.434,0.8)]:
        ring(foot+(outer-foot)*fraction, y+ridge*weight)

    # Compress the upper rings together at the low side of the melted rim.
    lip = 0.445 + 0.014*sin(2*a+0.6) + 0.008*cos(3*a-0.4) + 0.004*sin(7*a)
    lip -= 0.035*bell(2*sin((a-0.64)/2)/0.32)
    for i in range(BODY_ROWS):
        t = i/(BODY_ROWS-1)
        y = -0.41+0.82*t + (lip-0.445)*t**6
        ring(side(a,y),y)
    wall = side(a,lip-0.03)
    # Roll the lip inwards to the meniscus, leaving a shallow pool at the wick.
    for r, y in [(wall,lip-0.018),(wall-0.002,lip-0.008),
                 (wall-0.006,lip-0.002),(wall-0.012,lip),
                 (wall-0.019,lip-0.002),(0.113,lip-0.009),
                 (0.103,0.367+(lip-0.367)*0.59),(0.094,0.367+(lip-0.367)*0.29),
                 (0.085,0.372),(0.080,0.368),(0.071,0.366),
                 (0.053,0.3655),(0.033,0.3655),(0.016,0.366),
                 (0.010,0.368),(0.007,0.372)]:
        shift = min(1.0,max(0.0,(0.11-r)/0.08))
        ring(r,y,0.008*shift,-0.013*shift)

    # Continue the very same surface into the curved charred wick.
    for t in [0,0.14,0.29,0.46,0.63,0.79,0.92,0.98,1]:
        r = 0.0048*(1-0.22*t)*(1+0.07*sin(6*a+13*t))
        if t == 1:
            r *= 0.56
        ring(r,0.375+0.129*t,0.008+(TIP[0]-0.008)*t+0.009*sin(math.pi*t),
             -0.013+(TIP[1]+0.013)*t-0.004*sin(t*math.pi))
    return rings


def build():
    columns = [profile(tau*i/SEGMENTS) for i in range(SEGMENTS)]
    rows = len(columns[0])
    vertices = [pt for ring in zip(*columns) for pt in ring]
    vertices += [(0,0,-0.4997),(TIP[0],-TIP[1],0.505)]
    faces = []
    for i in range(SEGMENTS):
        j = (i+1)%SEGMENTS
        faces.append((len(vertices)-2,i,j))
        for row in range(rows-1):
            a, b = row*SEGMENTS+i, row*SEGMENTS+j
            faces.append((a,a+SEGMENTS,b+SEGMENTS,b))
        last = (rows-1)*SEGMENTS
        faces.append((len(vertices)-1,last+j,last+i))

    mesh = bpy.data.meshes.new("Beeswax")
    mesh.from_pydata(vertices,[],faces)
    mesh.update()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    bm.faces.index_update()
    bm.faces.ensure_lookup_table()
    assert all(e.is_contiguous for e in bm.edges)
    assert bm.calc_volume(signed=True)>0
    assert all(f.calc_area()>1e-11 for f in bm.faces)
    tree = BVHTree.FromBMesh(bm)
    crossings = [(i,j) for i,j in tree.overlap(tree)
                 if i<j and not set(bm.faces[i].verts).intersection(bm.faces[j].verts)]
    assert not crossings, crossings[:8]
    bm.to_mesh(mesh)
    bm.free()

    # Separate charts for foot, barrel, bowl and wick. Reserve the dark
    # lower-right patch of the original wax texture for the burnt thread.
    uv = mesh.uv_layers.new(name="Wax")
    for face in mesh.polygons:
        face.use_smooth = True
        indices = list(face.vertices)
        seam = any(i%SEGMENTS == SEGMENTS-1 for i in indices)
        row = min(indices)//SEGMENTS
        for loop in face.loop_indices:
            idx = mesh.loops[loop].vertex_index
            x,y,z = mesh.vertices[idx].co
            u = (idx%SEGMENTS)/SEGMENTS
            if seam and u == 0:
                u = 1
            if row < 3:
                coord = (0.877+x*0.36,0.27+y*0.36)
            elif row < 13:
                coord = (0.195+x*0.61,0.20+y*0.61)
            elif row < 13+BODY_ROWS-1:
                coord = (u,0.41+(z+0.41)*0.655)
            elif row < rows-9:
                coord = (0.60+x*1.1,0.20+y*1.1)
            elif row < rows-1:
                coord = (0.91+0.07*u,0.02+(z-0.375)*0.62)
            else:
                coord = (0.94+(x-TIP[0])*3.0,0.114+(y+TIP[1])*3.0)
            uv.data[loop].uv = coord
    print("Validated closed candle:",len(mesh.polygons),"triangles")
    return mesh


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    candle = bpy.data.objects.new("Candle",build())
    bpy.context.collection.objects.link(candle)
    path = Path(__file__).resolve().parents[1]/"models"/"candle_modern.obj"
    bpy.ops.wm.obj_export(filepath=str(path),export_materials=False,export_uv=True,
                          export_normals=True,forward_axis="NEGATIVE_Z",up_axis="Y")
