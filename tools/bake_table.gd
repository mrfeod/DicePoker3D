# Run godot --headless --script tools/bake_table.gd after baking table_relief.png.
extends SceneTree

# One 40-unit texture repeat covers the play area. Coordinates are relief texels.
const SIZE = 2048
const START = 1400
const END = START + SIZE
const JOINTS = [1546,1811,2048,2306,2567,2834,3101,3331]
const OUTER_MIN = -12 * SIZE
const OUTER_MAX = 14.5 * SIZE
# Knot centers and radii in the eight-board scan. Keep scratches out of this mask.
const KNOTS = [
	Vector3(96,116,52), Vector3(83,833,55), Vector3(174,1038,28),
	Vector3(386,384,30), Vector3(498,840,24), Vector3(298,1670,48),
	Vector3(500,1637,32), Vector3(861,1115,42), Vector3(997,550,26),
	Vector3(1098,832,24), Vector3(1114,1135,31), Vector3(1189,951,31),
	Vector3(1463,145,36), Vector3(1405,1126,27), Vector3(1716,590,42),
	Vector3(1759,1699,46), Vector3(1862,414,32),
]

func _initialize():
	var wood = Image.load_from_file("res://assets/table_texture_hd.png")
	wood.resize(SIZE, SIZE, Image.INTERPOLATE_TRILINEAR)
	var columns = [OUTER_MIN, START]
	for center in JOINTS:
		fill_plank(columns, center-12)
		for offset in [-12,-9,-6,-3,-1,0,1,3,6,9,12]:
			columns.append(center + offset)
	fill_plank(columns, END)
	# Extend the shoulder without shifting the samples on the plank faces.
	for center in JOINTS:
		columns.append_array([center-15,center+15])
	columns.sort()
	columns.append_array([END, OUTER_MAX])
	var rows = [OUTER_MIN]
	# Spend more vertices across the long grain and near the camera and candle.
	rows.append_array(range(START, 2280, 44))
	rows.append_array(range(2280, 3162, 18))
	rows.append_array(range(3162, END, 41))
	rows.append(END)
	rows.append(OUTER_MAX)

	var mesh = SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous: Array[int] = []
	var base = 0
	for x in columns:
		var edge = 32
		var sample_x = x
		for joint in JOINTS:
			edge = mini(edge,absi(x-joint))
			# Use one sampling rate across each rounded joint.
			if absi(x-joint) <= 15:
				sample_x = joint
		var strip: Array[int] = []
		for j in rows.size():
			var pixel = Vector2i(x,rows[j])
			var uv = Vector2(pixel) / SIZE
			# Match table.obj after Godot's OBJ V flip. Table origin is at world Z=5.
			var pos = Vector2(50,55)-40.0*uv
			var stride = row_stride(Vector2(50.0-40.0*sample_x/SIZE,pos.y))
			# Preserve the short ramp where the joints meet the flat perimeter.
			if pixel.y > START+132 and pixel.y < END-164 and j % stride != 0:
				continue
			strip.append(pixel.y)
			var fade = smoothstep(0.0,132.0,minf(pixel.y-START,END-pixel.y))
			var depth = 0.0
			if x > START and x < END and fade > 0.0:
				depth = fade * sample_depth(wood, pixel, edge)
			mesh.set_uv2(Vector2(edge,fade))
			mesh.set_uv(uv)
			mesh.add_vertex(Vector3(pos.x, -depth, pos.y-5.0))
		if not previous.is_empty():
			join_strips(mesh, previous, strip, base)
		previous = strip
		base += strip.size()
	mesh.generate_normals()
	mesh.generate_tangents()
	var result = mesh.commit()
	print(result.surface_get_array_len(0)," vertices, ",result.surface_get_array_index_len(0)/3," triangles")
	quit(ResourceSaver.save(result,"res://models/table_hd.res",ResourceSaver.FLAG_COMPRESS))

# The menu orbits the candle. Its lower corners reach a radius of 7.7 at
# 21:9. Keep this disk and the play area through the coin piles at full density.
func row_stride(pos: Vector2) -> int:
	var radius = pos.distance_to(Vector2(5,-0.5))
	if radius <= 8.0 or Rect2(-7.5,-5,17,16).has_point(pos):
		return 1
	if radius < 12.0 and pos.x > -9.0:
		return 2
	if radius < 17.0:
		return 4
	return 8

# Advance the nearer segment midpoint first. Both strips share the same
# boundary vertices even when a coarse segment spans several fine ones.
func join_strips(mesh: SurfaceTool, left: Array[int], right: Array[int], base: int):
	var i = 0
	var j = 0
	while i+1 < left.size() or j+1 < right.size():
		var advance_right = i+1 == left.size() or (j+1 < right.size() and
			right[j]+right[j+1] <= left[i]+left[i+1])
		mesh.add_index(base-left.size()+i)
		mesh.add_index(base+j)
		if advance_right:
			j += 1
			mesh.add_index(base+j)
		else:
			i += 1
			mesh.add_index(base-left.size()+i)

func fill_plank(columns: Array, stop: int):
	var start: int = columns.back()
	var spacing = 10.0 if start >= 2048 and start < 3101 else 29.0
	var count = ceili((stop-start)/spacing)
	for i in range(1,count):
		columns.append(start + roundi(float(i*(stop-start))/count))

func grain_height(wood: Image, pixel: Vector2i) -> float:
	var value = 0.0
	for dy in [-5,0,5]:
		for dx in [-2,0,2]:
			value += wood.get_pixel(posmod(pixel.x+dx,SIZE),posmod(pixel.y+dy,SIZE)).g
	return value/9.0

func sample_depth(wood: Image, grid: Vector2i, edge: int) -> float:
	var pixel = grid % SIZE
	# Compare against nearby wood so darker boards don't sink as a whole.
	var center = grain_height(wood,pixel)
	var across = Vector2i(18,0)
	var local = (grain_height(wood,pixel-across)+grain_height(wood,pixel+across))*0.5
	var grooves = clampf(0.013 + (local-center)*0.32,0.0,0.065)
	var dent = 0.04*(1.0-smoothstep(0.08,0.32,center))
	var depth = grooves+dent
	for knot in KNOTS:
		var distance = Vector2(pixel).distance_to(Vector2(knot.x,knot.y))
		if distance < knot.z:
			depth += 0.075*(1.0-smoothstep(0.0,knot.z,distance))
	# Cosine profile meets the board and the bottom with a horizontal tangent.
	if edge < 32:
		var shoulder = lerpf(0.018,depth,smoothstep(15.0,32.0,edge))
		var curve = 0.5 + 0.5*cos(PI*minf(edge/15.0,1.0))
		return lerpf(shoulder,0.17,curve)
	return depth
