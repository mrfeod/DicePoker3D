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
var meshes: Dictionary[RigidBody3D, MeshInstance3D] = {}
var hud := Control.new()
var copies: Dictionary[Control, Control] = {}
var projections: Dictionary[RigidBody3D, MeshInstance3D] = {}
var prepared_controls := 0
var active := false
var diagonal := false
var phase := 0.0

func setup(owner_game) -> void:
	game = owner_game
	own_world_3d = true
	gui_disable_input = true
	# The temporary classic layer keeps native resolution without a multisample buffer.
	msaa_3d = Viewport.MSAA_DISABLED
	game.get_viewport().size_changed.connect(_resize_overlay)
	render_target_update_mode = UPDATE_DISABLED
	game.add_child(self)
	add_child(hud)
	hud.hide()
	camera.environment = game.classic_environment
	add_child(camera)
	light = game.get_node("ClassicLight").duplicate()
	origin = light.position
	add_child(light)
	fire = game.get_node("Flame/ClassicFire").duplicate()
	add_child(fire)
	projection = game.art.shadow_material.duplicate()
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

func begin(from_classic: bool) -> void:
	active = true
	_resize_overlay()
	phase = float(from_classic)
	diagonal = game.state == game.State.MENU
	hud.visible = not diagonal
	var layer = overlay.get_parent()
	# Menu text and settings are shared, so keep them live above both views.
	layer.move_child(overlay,1 if diagonal else layer.get_child_count()-1)
	overlay.material.set_shader_parameter("diagonal",diagonal)
	overlay.material.set_shader_parameter("opacity",phase)
	light.position = game.get_node("ClassicLight").position if from_classic else origin
	render_target_update_mode = UPDATE_ALWAYS
	overlay.show()

func stop() -> void:
	active = false
	overlay.hide()
	render_target_update_mode = UPDATE_DISABLED
	hud.hide()
	for mesh in meshes.values(): mesh.hide()

func prepare_piece(body: RigidBody3D, material: Material) -> void:
	var copy = MeshInstance3D.new()
	copy.mesh = body.surface.mesh
	copy.material_override = material
	copy.hide()
	# Pooled bodies can disappear mid-blend, then return on a later throw.
	body.tree_exiting.connect(copy.hide)
	add_child(copy)
	var shadow = game.art.add_projection(copy)
	shadow.material_override = projection
	meshes[body] = copy
	projections[body] = shadow

func warm_pieces() -> void:
	for die in game.physics.spare_dice:
		prepare_piece(die, game.art.classic_materials.dice)
	for coin in game.physics.spare_coins:
		prepare_piece(coin, game.art.classic_materials.coin)

func sync_pieces() -> void:
	for body in game.physics.dice:
		sync_piece(body, game.art.classic_materials.dice)
	for body in game.physics.coins:
		sync_piece(body, game.art.classic_materials.coin)

func sync_piece(body: RigidBody3D, material: Material) -> void:
	if not body.is_inside_tree(): return
	if not meshes.has(body): prepare_piece(body, material)
	var mesh = meshes[body]
	var pose = body.surface.global_transform
	if mesh.transform != pose: mesh.transform = pose
	var shadow = projections[body]
	if shadow.visible == game.candle.dark: shadow.visible = not game.candle.dark
	if not mesh.visible: mesh.show()

# Controls live as long as the game. Mirror visual properties, never signals,
# child tweens or scripts. Hidden hand slots can appear mid-transition.
func prepare_hud() -> void:
	if prepared_controls == game.hud.controls.size(): return
	prepared_controls = game.hud.controls.size()
	for source in game.hud.controls.values():
		if copies.has(source) or source in game.hud.menu_controls: continue
		var copy = source.duplicate(0)
		for child in copy.get_children(): child.free()
		copy.material = game.hud.classic_materials.get(source)
		copy.self_modulate = Color.WHITE
		hud.add_child(copy)
		copies[source] = copy

func sync_hud() -> void:
	if not active or diagonal: return
	prepare_hud()
	for source in copies:
		var copy = copies[source]
		if copy.visible != source.visible: copy.visible = source.visible
		if not source.visible: continue
		if source is Label:
			if copy.text != source.text: copy.text = source.text
			var font = source.get_theme_font("font")
			if copy.get_theme_font("font") != font:
				copy.add_theme_font_override("font",font)
			var pixels = source.get_theme_font_size("font_size")
			if copy.get_theme_font_size("font_size") != pixels:
				copy.add_theme_font_size_override("font_size",pixels)
			var outline = source.get_theme_constant("outline_size")
			if copy.get_theme_constant("outline_size") != outline:
				copy.add_theme_constant_override("outline_size",outline)
		# Text and font affect the minimum size, so apply the final bounds last.
		if copy.size != source.size: copy.size = source.size
		if copy.position != source.position: copy.position = source.position
		if source is BaseButton and copy.disabled != source.disabled:
			copy.disabled = source.disabled
		var artwork = game.hud.classic_textures.get(source)
		if not artwork: continue
		if copy is TextureButton:
			if copy.texture_normal != artwork: copy.texture_normal = artwork
		elif copy.texture != artwork:
			copy.texture = artwork

func _resize_overlay() -> void:
	if not active: return
	var target := Vector2i(game.get_viewport().get_visible_rect().size)
	if size != target: size = target
	if overlay.size != Vector2(target): overlay.size = Vector2(target)

func sync_view(delta: float) -> void:
	var source: Camera3D = game.camera
	if camera.transform != source.transform: camera.transform = source.transform
	if camera.fov != source.fov: camera.fov = source.fov
	var lit: bool = not game.candle.dark
	if light.visible != lit or delta == 0.0:
		light.visible = lit
		fire.visible = lit
		candle_shadow.visible = lit
	game.candle.animate_classic(delta,light,fire,projection,origin)
	sync_pieces()

func advance(delta: float) -> bool:
	# Keep HD fully visible until the raised faces meet their slots.
	if game.classic and phase == 0.0 and not game.hud.lift_tweens.is_empty():
		return false
	phase = move_toward(phase,float(game.classic),delta/(MENU_SECONDS if diagonal else TABLE_SECONDS))
	if game.render_suspended: return phase == float(game.classic)
	sync_view(delta)
	var weight := smoothstep(0.0,1.0,phase)
	overlay.material.set_shader_parameter("opacity",weight)
	return phase == float(game.classic)
