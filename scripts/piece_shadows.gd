extends SubViewport

# One cached depth atlas for both lights. Only physical objects are included,
# so neither the orbiting camera nor flame intensity invalidates a resting pile.
const DEPTH = preload("res://shaders/piece_depth.gdshader")
var batches: Array[MultiMesh] = []
var receivers: Array = []
var poses: Array = [[],[]]
var draws := 0
var active := false

var table: ShaderMaterial
var filtered: SubViewport
var cached := false
var dirty := true
var quiet_frames := 0
var table_draws := 0

# Transform notifications include scripted moves of frozen bodies, which
# need not emit sleeping_state_changed. No per-body polling while at rest.
class Surface extends MeshInstance3D:
	var cache
	func _notification(what):
		if what == NOTIFICATION_TRANSFORM_CHANGED and cache:
			cache.invalidate()

func make_surface(body: RigidBody3D) -> MeshInstance3D:
	var surface = Surface.new()
	surface.cache = self
	surface.set_notify_transform(true)
	body.sleeping_state_changed.connect(invalidate)
	body.tree_exiting.connect(invalidate)
	invalidate()
	return surface

func invalidate():
	dirty = true

func setup(meshes: Array, materials: Array, wood: ShaderMaterial, board: Transform3D):
	size = Vector2i(2048,1024)
	own_world_3d = true
	transparent_bg = true
	render_target_update_mode = UPDATE_DISABLED
	var camera = Camera3D.new()
	camera.position = Vector3(0,0,24)
	add_child(camera)
	var depth = ShaderMaterial.new()
	depth.shader = DEPTH
	for mesh in meshes:
		var batch = MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.mesh = mesh
		batches.append(batch)
		var node = MultiMeshInstance3D.new()
		node.multimesh = batch
		node.material_override = depth
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-20,-20,-20),Vector3.ONE*40)
		add_child(node)
	table = wood
	filtered = SubViewport.new()
	filtered.own_world_3d = true
	filtered.render_target_update_mode = UPDATE_DISABLED
	filtered.transparent_bg = true
	add_sibling(filtered)
	var overhead = Camera3D.new()
	overhead.position = Vector3(0,0,24)
	filtered.add_child(overhead)
	var projection = MeshInstance3D.new()
	projection.mesh = preload("res://models/table_hd.res")
	projection.transform = board
	projection.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material = ShaderMaterial.new()
	material.shader = preload("res://shaders/table_shadow.gdshader")
	material.set_shader_parameter("piece_depth",get_texture())
	projection.material_override = material
	filtered.add_child(projection)
	table.set_shader_parameter("table_shadow",filtered.get_texture())
	receivers = materials
	for mat in receivers:
		mat.set_shader_parameter("piece_depth",get_texture())

func tick(dice: Array, coins: Array):
	if dirty:
		sync(dice,coins,true)
	if not active or cached: return
	# Wait for the last depth draw to finish. Avoid a second shadow pass
	# during a throw or a transient pause at the top of a bounce.
	quiet_frames += 1
	if quiet_frames >= 5: filter_table()

func filter_table():
	if filtered.size.x != 1024:
		filtered.size = Vector2i(1024,1024)
	filtered.render_target_update_mode = UPDATE_ONCE
	table_draws += 1
	cached = true
	table.set_shader_parameter("table_cached",true)

func sync(dice: Array, coins: Array, enabled: bool):
	dirty = false
	var changed = false
	if enabled:
		changed = update_batch(0,dice)
		changed = update_batch(1,coins) or changed
	var present = enabled and (not poses[0].is_empty() or not poses[1].is_empty())
	if changed or present != active:
		quiet_frames = 0
		if cached:
			cached = false
			table.set_shader_parameter("table_cached",false)
	if present and (changed or not active):
		render_target_update_mode = UPDATE_ONCE
		draws += 1
	if active != present:
		active = present
		for mat in receivers:
			mat.set_shader_parameter("pieces_present",active)

func update_batch(index: int, bodies: Array) -> bool:
	var previous = poses[index]
	var count = 0
	var dirty = false
	for body in bodies:
		if not body.is_inside_tree(): continue
		var surface = body.get_node_or_null("Surface")
		if not surface: continue
		var pose = surface.global_transform
		if count == previous.size():
			previous.append(pose)
			dirty = true
		elif previous[count] != pose:
			previous[count] = pose
			dirty = true
		count += 1
	if count == previous.size() and not dirty: return false
	previous.resize(count)
	var batch = batches[index]
	if batch.instance_count < count*2:
		# Two light views per piece. Reserve enough for the whole match
		# during startup, so additional bets never resize the live buffer.
		batch.instance_count = maxi(20 if index == 0 else 80,count*4)
	batch.visible_instance_count = count*2
	for i in count:
		for light in 2:
			batch.set_instance_transform(2*i+light,previous[i])
			batch.set_instance_custom_data(2*i+light,Color(light,0,0))
	return true
