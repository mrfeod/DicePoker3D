extends RefCounted

var game
var contacts = {}
var contact_level := 1.0
var classic_materials = {}
var materials = {}
var meshes = {}
var shadow_material: ShaderMaterial
var dice_materials: Array[ShaderMaterial] = []
var fade_materials := {}

func setup(owner_game) -> void:
	game = owner_game
	var window_light = game.get_node("WindowLight")
	var board_mesh = game.get_node("Table/MeshInstance3D")
	var base = game.get_node("Candle").position
	for key in ["dice","coin"]:
		meshes[key] = load("res://models/"+key+".obj")
	materials.dice = material("cube",0.53,0.0,0.92)
	# Separate material uniforms work on WebGL Compatibility too.
	for slot in game.DieFaces.DICE:
		var variant = materials.dice if slot == 0 else materials.dice.duplicate()
		variant.set_shader_parameter("die_index",slot)
		variant.set_shader_parameter("window_dir",window_light.basis.z)
		dice_materials.append(variant)
	materials.coin = material("coin",0.68,0.82,1.55)
	materials.table = board_mesh.material_override
	materials.candle = game.wax
	# The bake stores transport only. Keep light colors and energy in the scene.
	var room = game.get_node("WorldEnvironment").environment
	game.wax.set_shader_parameter("room_light",linear_light(room.ambient_light_color,room.ambient_light_energy))
	game.wax.set_shader_parameter("window_light",linear_light(window_light.light_color,window_light.light_energy))
	game.wax.set_shader_parameter("fire_light",linear_light(game.get_node("CandleLight").light_color,game.flame_energy))
	# Match baked reflections and HUD fill to the HD directional light.
	for mat in dice_materials + [materials.coin,game.die_faces.icons,game.die_faces.frame,game.die_faces.backing]:
		mat.set_shader_parameter("window_scale",window_light.light_energy / 0.49)
	var board = ShaderMaterial.new()
	board.shader = preload("res://shaders/classic_table.gdshader")
	board.set_shader_parameter("wood",preload("res://assets/table_texture_1.png"))
	classic_materials.table = board
	shadow_material = ShaderMaterial.new()
	shadow_material.shader = preload("res://shaders/classic_projection.gdshader")
	shadow_material.render_priority = -1
	var originals = {
		"candle": preload("res://assets/wax_texture_1.png"),
		"coin": materials.coin.get_shader_parameter("surface"),
		"dice": materials.dice.get_shader_parameter("surface"),
	}
	for key in originals:
		var flat := ShaderMaterial.new()
		flat.shader = preload("res://shaders/classic_surface.gdshader")
		flat.set_shader_parameter("surface",originals[key])
		flat.set_shader_parameter("wax",key == "candle")
		classic_materials[key] = flat
	# The stencil pass drew the candle at 3.9 instead of 4.0.
	add_projection(game.get_node("Candle/MeshInstance3D")).scale = Vector3.ONE * (3.9 / 4.0)
	materials.table.set_shader_parameter("board_light",preload("res://assets/board_light.png"))
	for mat in dice_materials + [materials.coin,materials.table]:
		mat.set_shader_parameter("candle_depth",preload("res://assets/candle_depth.png"))
	materials.table.set_shader_parameter("candle_base",Vector2(base.x,base.z))
	game.add_child(game.shadows)
	game.shadows.setup([meshes.dice,meshes.coin],dice_materials + [materials.coin,materials.table,game.wax],
		materials.table,board_mesh.global_transform)
	# Keep ordinary gameplay opaque. Only the short exit transition needs blending.
	for source in dice_materials + [materials.coin]:
		var faded = source.duplicate()
		faded.shader = preload("res://shaders/piece_fade.gdshader")
		fade_materials[source] = faded
		game.shadows.receivers.append(faded)

var classic_source := Vector4(0,0,0,-1)

func set_classic_light(position: Vector3, enabled: bool) -> void:
	var source := Vector4(position.x, position.y, position.z, float(enabled))
	if source == classic_source: return
	if source.w != classic_source.w:
		classic_materials.table.set_shader_parameter("lit",enabled)
	classic_source = source
	for key in ["candle","dice","coin"]:
		classic_materials[key].set_shader_parameter("lamp",source)

func linear_light(color: Color, energy: float) -> Vector3:
	var linear = color.srgb_to_linear()
	return Vector3(linear.r,linear.g,linear.b)*energy

func material(kind: String, gloss: float, metal: float, relief: float) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = preload("res://shaders/surface.gdshader")
	m.set_shader_parameter("surface",game.tex(kind+"_texture_1.png"))
	m.set_shader_parameter("relief_map",game.tex(kind+"_relief.png"))
	m.set_shader_parameter("gloss",gloss)
	m.set_shader_parameter("metal",metal)
	m.set_shader_parameter("relief",relief)
	return m

func set_contact_level(level: float) -> void:
	if level == contact_level: return
	contact_level = level
	for quad in contacts.values():
		quad.material.set_shader_parameter("flame_level",level)

func add_contact(body: Node3D, rest_height: float, radius: float, die := false) -> void:
	var key = Vector3(rest_height,radius,float(die))
	if not contacts.has(key):
		var mat = ShaderMaterial.new()
		mat.shader = preload("res://shaders/contact.gdshader")
		# Contact shadows must stay behind translucent pieces during menu travel.
		mat.render_priority = -1
		mat.set_shader_parameter("rest_height",rest_height)
		mat.set_shader_parameter("radius",radius)
		mat.set_shader_parameter("die",die)
		mat.set_shader_parameter("flame_level",contact_level)
		mat.set_shader_parameter("source_position",game.hd_flame_position)
		var quad = QuadMesh.new()
		quad.material = mat
		contacts[key] = quad
	var shade = MeshInstance3D.new()
	shade.name = "Contact"
	shade.visible = not game.render_classic
	shade.mesh = contacts[key]
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.extra_cull_margin = 7.0
	body.add_child(shade)
	body.contact = shade

func add_projection(surface: MeshInstance3D) -> MeshInstance3D:
	var shadow = MeshInstance3D.new()
	shadow.name = "Projection"
	shadow.mesh = surface.mesh
	shadow.material_override = shadow_material
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.extra_cull_margin = 24.0
	shadow.visible = game.render_classic and not game.candle.dark
	surface.add_child(shadow)
	return shadow

func visual(parent: Node3D, kind: String, size: Vector3 = Vector3.ONE) -> void:
	var v = game.shadows.make_surface(parent)
	v.name = "Surface"
	v.mesh = meshes[kind]
	v.material_override = classic_materials[kind] if game.render_classic else materials[kind]
	parent.add_child(v)
	v.scale = size
	parent.surface = v
	parent.projection = add_projection(v)

func set_piece_opacity(opacity: float) -> void:
	for mat in fade_materials.values():
		mat.set_shader_parameter("piece_opacity",opacity)
	for quad in contacts.values():
		quad.material.set_shader_parameter("piece_opacity",opacity)
	materials.table.set_shader_parameter("piece_opacity",opacity)
	game.wax.set_shader_parameter("piece_opacity",opacity)

func piece_material(slot: int) -> Material:
	if slot < 0:
		return classic_materials.coin if game.render_classic else materials.coin
	return classic_materials.dice if game.render_classic else dice_materials[slot]
