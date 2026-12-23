extends SubViewport

# HD stays in the main viewport throughout the mix. This world contains only
# classic visuals, with its own light and projection, never another simulation.
const MENU_SECONDS = 1.1
const TABLE_SECONDS = 38.0/120.0
var game
var overlay := TextureRect.new()
var camera := Camera3D.new()
var light: OmniLight3D
var fire: Sprite3D
var origin: Vector3
var projection: ShaderMaterial
var candle_shadow: MeshInstance3D
var meshes := {}
var hud: Control
var active := false
var diagonal := false
var phase := 0.0

func setup(owner_game):
	game = owner_game
	own_world_3d = true
	gui_disable_input = true
	msaa_3d = game.get_viewport().msaa_3d
	render_target_update_mode = UPDATE_DISABLED
	game.add_child(self)
	camera.environment = game.classic_environment
	add_child(camera)
	light = game.get_node("ClassicLight").duplicate()
	origin = light.position
	add_child(light)
	fire = game.get_node("Flame/ClassicFire").duplicate()
	add_child(fire)
	projection = game.shadow_material.duplicate()
	for path in ["Table/MeshInstance3D","Candle/MeshInstance3D"]:
		var original = game.get_node(path)
		var copy = original.duplicate()
		add_child(copy)
		copy.transform = original.global_transform
		if copy.has_node("Projection"):
			candle_shadow = copy.get_node("Projection")
			candle_shadow.material_override = projection
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overlay.texture = get_texture()
	var mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/graphics_transition.gdshader")
	overlay.material = mat
	overlay.hide()
	game.get_node("Interface").add_child(overlay)

func begin(from_classic: bool):
	active = true
	phase = float(from_classic)
	diagonal = game.state == "menu"
	var layer = overlay.get_parent()
	# Menu text and settings are shared, so keep them live above both views.
	layer.move_child(overlay,1 if diagonal else layer.get_child_count()-1)
	overlay.material.set_shader_parameter("diagonal",diagonal)
	overlay.material.set_shader_parameter("opacity",phase)
	light.position = game.get_node("ClassicLight").position if from_classic else origin
	render_target_update_mode = UPDATE_ALWAYS
	overlay.show()

func stop():
	active = false
	overlay.hide()
	render_target_update_mode = UPDATE_DISABLED
	if hud:
		hud.queue_free()
		hud = null
	for mesh in meshes.values(): mesh.hide()

func sync_pieces():
	var pieces = game.dice + game.coins
	for body in meshes:
		if body not in pieces or not body.is_inside_tree(): meshes[body].hide()
	for body in pieces:
		if not body.is_inside_tree(): continue
		var source = body.get_node("Surface")
		if not meshes.has(body):
			var copy = MeshInstance3D.new()
			copy.mesh = source.mesh
			copy.material_override = game.classic_materials.dice if body in game.dice else game.classic_materials.coin
			add_child(copy)
			game.add_projection(copy)
			copy.get_node("Projection").material_override = projection
			meshes[body] = copy
		var mesh = meshes[body]
		mesh.transform = source.global_transform
		mesh.get_node("Projection").visible = not game.dark
		mesh.show()

# Copy only visual state. Input, labels and roll results are driven by the
# original controls, even if the opponent starts rolling halfway through.
func sync_hud():
	if not active or diagonal: return
	if not hud:
		hud = Control.new()
		add_child(hud)
	for key in game.controls:
		var source = game.controls[key]
		var copy = hud.get_node_or_null(key)
		if not source.visible:
			if copy: copy.hide()
			continue
		if not copy:
			copy = source.duplicate(0)
			for child in copy.get_children(): child.free()
			hud.add_child(copy)
			copy.material = null
		copy.show()
		hud.move_child(copy,-1)
		copy.position = source.position
		copy.size = source.size
		if source is Label:
			copy.text = source.text
			copy.add_theme_font_size_override("font_size",source.get_theme_font_size("font_size"))
		if source is BaseButton: copy.disabled = source.disabled
		if key.begins_with("Hand"):
			var who = int(key[4])
			var i = int(key[-1])
			copy.self_modulate = Color.WHITE
			copy.texture_normal = game.classic_face(game.hands[who][i],who == 0 and i in game.selected)
			copy.material = game.hand_material
		elif key.begins_with("backing"): copy.texture = game.tex("box_texture_1.png")
		elif key.begins_with("frame"): copy.texture = game.tex("frame_texture_1.png")
		elif key.begins_with("balance_icon"): copy.texture = game.tex("coin_texture_1.png")
		elif key.begins_with("bet_icon"): copy.texture = game.tex("rate.png")
		elif key == "ResultScroll": copy.texture_normal = game.tex("final_texture_1.png")
		elif key == "GraphicsButton": copy.material = source.material

func sync_view(delta: float):
	size = game.get_viewport().get_visible_rect().size
	overlay.size = Vector2(size)
	camera.transform = game.camera.transform
	camera.fov = game.camera.fov
	light.visible = not game.dark
	fire.visible = not game.dark
	candle_shadow.visible = not game.dark
	game.animate_classic(delta,light,fire,projection,origin)
	sync_pieces()

func advance(delta: float):
	phase = move_toward(phase,float(game.classic),delta/(MENU_SECONDS if diagonal else TABLE_SECONDS))
	sync_view(delta)
	overlay.material.set_shader_parameter("opacity",smoothstep(0.0,1.0,phase))
	return phase == float(game.classic)
