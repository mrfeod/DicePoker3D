extends SubViewport

# The same local normals are used to score a roll and to orient the previews.
const NORMALS = [Vector3.BACK, Vector3.UP, Vector3.RIGHT, Vector3.LEFT, Vector3.DOWN, Vector3.FORWARD]
const TILE = 256
const SPACING = 1.06
var faces: Array[AtlasTexture] = []
var candle_light: DirectionalLight3D

func _init():
	size = Vector2i(3,2) * TILE
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	transparent_bg = true
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED

func render_faces(mesh: Mesh, material: Material):
	var camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.0 * SPACING
	camera.position.z = 3.0
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color(0.85,0.83,0.81)
	camera.environment.ambient_light_energy = 0.49
	add_child(camera)
	camera.make_current()
	candle_light = add_light(Vector3(-0.6,0.9,0.75),Color(1.0,0.85,0.65),0.95)
	add_light(Vector3(0.9,0.25,0.35),Color(0.68,0.82,1.0),0.55)

	for i in range(NORMALS.size()):
		var cell = Vector2(i%3,floori(i/3.0))
		var die = MeshInstance3D.new()
		die.mesh = mesh
		die.material_override = material
		die.position = Vector3(cell.x-1.0,0.5-cell.y,0.0)*SPACING
		var up = Vector3.FORWARD if absf(NORMALS[i].y)>0.5 else Vector3.UP
		die.basis = Basis.looking_at(-NORMALS[i],up).inverse()
		add_child(die)
		var face = AtlasTexture.new()
		face.atlas = get_texture()
		face.region = Rect2(cell*TILE,Vector2.ONE*TILE)
		face.filter_clip = true
		faces.append(face)
	render_target_update_mode = SubViewport.UPDATE_ONCE

func set_candle_lit(lit: bool):
	candle_light.visible = lit
	render_target_update_mode = SubViewport.UPDATE_ONCE

func add_light(direction: Vector3, color: Color, energy: float) -> DirectionalLight3D:
	var light = DirectionalLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.basis = Basis.looking_at(-direction.normalized())
	add_child(light)
	return light
