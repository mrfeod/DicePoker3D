extends SubViewport

# One cached depth atlas for both lights. Only physical objects are included,
# so neither the orbiting camera nor flame intensity invalidates a resting pile.
const DEPTH = preload("res://shaders/piece_depth.gdshader")
var batches: Array[MultiMesh] = []
var receivers: Array = []
var poses: Array = [[],[]]
var draws := 0
var active := false

func setup(meshes: Array, materials: Array):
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
	receivers = materials
	for mat in receivers:
		mat.set_shader_parameter("piece_depth",get_texture())

func sync(dice: Array, coins: Array, enabled: bool):
	var changed = false
	if enabled:
		changed = update_batch(0,dice)
		changed = update_batch(1,coins) or changed
	var present = enabled and (not poses[0].is_empty() or not poses[1].is_empty())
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
		batch.instance_count = maxi(16,count*4)
	batch.visible_instance_count = count*2
	for i in count:
		for light in 2:
			batch.set_instance_transform(2*i+light,previous[i])
			batch.set_instance_custom_data(2*i+light,Color(light,0,0))
	return true
