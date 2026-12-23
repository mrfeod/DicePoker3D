# Run using a GPU: godot --windowed --script tools/bake_hand.gd
extends SceneTree

const Faces = preload("res://scripts/die_faces.gd")
const SPACING = 1.06
const TILE = Faces.TILE
var stage = SubViewport.new()
var camera = Camera3D.new()
var game
var candle: DirectionalLight3D
var window_light: DirectionalLight3D

func _initialize():
	bake.call_deferred()

func light(parent: Node, direction: Vector3, color: Color, energy: float) -> DirectionalLight3D:
	var source = DirectionalLight3D.new()
	source.light_color = color
	source.light_energy = energy
	source.basis = Basis.looking_at(-direction.normalized())
	parent.add_child(source)
	return source

func bake():
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	game.music.stop()
	game.set_classic(false)
	game.set_process(false)
	stage.own_world_3d = true
	stage.msaa_3d = Viewport.MSAA_4X
	stage.transparent_bg = true
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(stage)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color(0.85,0.83,0.81)
	camera.environment.ambient_light_energy = 0.49
	stage.add_child(camera)
	camera.make_current()
	candle = light(stage,Vector3(-0.6,0.9,0.75),Color(1.0,0.83,0.59),1.0)
	window_light = light(stage,Vector3(0.9,0.25,0.35),Color(0.68,0.82,1.0),0.55)
	var coins_only = "--coins-only" in OS.get_cmdline_user_args()
	# Preserve the original metal renders when rebuilding only the dice.
	var jobs = ["coin_lit","coin_unlit","pile_lit","pile_unlit"] if coins_only else ["dice"]
	for mat in game.art.dice_materials + [game.art.materials.coin]:
		mat.set_shader_parameter("hand_bake",true)
		mat.set_shader_parameter("window_scale",1.0)
		mat.set_shader_parameter("window_dir",window_light.basis.z)
		mat.set_shader_parameter("bake_direction",candle.basis.z)
	if "--graphics-only" in OS.get_cmdline_user_args():
		await bake_graphics_button()
		jobs.clear()
	var money = Image.create(TILE*2,TILE*2,false,Image.FORMAT_RGBA8)
	for job in jobs:
		var kind = job.get_slice("_",0)
		var lit = not job.ends_with("_unlit")
		candle.visible = lit
		var path = Faces.ATLAS.resource_path if kind == "dice" else Faces.MONEY.resource_path
		var group = Node3D.new()
		stage.add_child(group)
		var size = Vector2i(TILE,TILE)
		if kind == "dice":
			size = Vector2i.ONE*Faces.GRID*TILE
			arrange_dice(group)
		else:
			arrange_coins(group,kind=="pile")
		stage.size = size*2
		stage.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var image = stage.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
		group.free()
		if kind != "dice":
			match_silhouette(image,kind,lit)
			var offset = Vector2i(int(kind == "pile"), int(not lit)) * TILE
			money.blit_rect(image,Rect2i(Vector2i.ZERO,size),offset)
			if job != jobs.back(): continue
			image = money
		if image.save_png(path) != OK:
			quit(1)
			return
		print("Baked ",path)
	game.queue_free()
	stage.queue_free()
	await process_frame
	quit()

func arrange_dice(group):
	camera.position = Vector3(0,0,3)
	camera.look_at(Vector3.ZERO)
	camera.size = Faces.GRID*SPACING
	candle.shadow_enabled = false
	candle.light_energy = 1.0
	window_light.light_energy = 0.55
	for tile in Faces.FACE_COUNT:
		var i = tile%6
		var normal = Faces.NORMALS[i]
		var up = Vector3.FORWARD if absf(normal.y)>0.5 else Vector3.UP
		var die = model(group,"dice")
		die.material_override = game.art.dice_materials[tile/6]
		die.basis = Basis.looking_at(-normal,up).inverse()
		var half = (Faces.GRID-1)*0.5
		die.position = Vector3(tile%Faces.GRID-half,half-tile/Faces.GRID,0)*SPACING

func model(group,kind):
	var instance = MeshInstance3D.new()
	instance.mesh = game.art.meshes[kind]
	instance.material_override = game.art.materials[kind]
	group.add_child(instance)
	return instance

func arrange_coins(group,pile):
	candle.light_energy = 1.25
	# A broad skylight keeps the metal legible at small icon sizes.
	light(group,Vector3(-0.45,1.0,-0.25),Color(0.72,0.84,1.0),0.62)
	window_light.light_energy = 0.88
	candle.shadow_enabled = pile
	candle.directional_shadow_max_distance = 10.0
	if not pile:
		camera.position = Vector3.UP*4
		camera.look_at(Vector3.ZERO,Vector3.FORWARD)
		camera.size = 1.0
		model(group,"coin").rotation.y = -0.12
		return

	# Orthographic projection in the 128px coordinate system of rate.png.
	camera.position = Vector3(0,2,4.5)
	camera.look_at(Vector3.ZERO)
	camera.size = 128.0
	camera.far = 300.0
	camera.position = camera.basis.z*150.0
	# Screen center, diameter, and depth order from the back row forward.
	for pose in [Vector4(24,46,47,0),Vector4(103,47,48,0),
			Vector4(73,63,50,1),Vector4(74,55,49,2),Vector4(75,45,48,3),
			Vector4(40,74,50,4),Vector4(39,64,50,5),Vector4(102,89,51,6)]:
		var coin = model(group,"coin")
		coin.scale = Vector3.ONE*pose.z
		coin.rotation.y = -0.12
		coin.position = camera.basis * Vector3(pose.x-64,64-pose.y,pose.w*8-24)

func match_silhouette(image: Image, kind: String, lit: bool):
	var file = "coin_texture_1.png" if kind == "coin" else "rate.png"
	var reference = Image.load_from_file("res://assets/"+file)
	if kind != "coin":
		var pile = reference
		reference = Image.create(TILE,TILE,false,pile.get_format())
		reference.blit_rect(pile,Rect2i(Vector2i.ZERO,pile.get_size()),Vector2i(0,24))
	else:
		reference.resize(TILE,TILE,Image.INTERPOLATE_BILINEAR)
	for y in TILE:
		for x in TILE:
			var original = reference.get_pixel(x,y)
			var metal = image.get_pixel(x,y)
			# Retain the original rim and antialiasing outside the rendered mesh.
			if not lit: original *= Color(0.68,0.75,0.86)
			var color = original.lerp(metal,0.78*metal.a)
			color.a = original.a
			image.set_pixel(x,y,color)

# godot --windowed --script tools/bake_hand.gd -- --graphics-only
func bake_graphics_button():
	stage.size = Vector2i(1536,1536)
	camera.position = Vector3(0,0,3)
	camera.size = 1.75
	var die = model(stage,"dice")
	die.basis = Basis.looking_at(-Faces.NORMALS[0],Faces.NORMALS[2]).inverse()
	die.rotate_y(-0.39)
	die.rotate_x(0.33)
	die.rotate_z(-0.09)
	for style in ["classic","hd"]:
		if style == "hd":
			camera.environment.ambient_light_energy = 0.64
			camera.environment.ambient_light_color = Color(0.83,0.87,0.99)
			candle.light_energy = 1.27
			candle.light_color = Color(1.0,0.90,0.68)
			window_light.light_energy = 0.84
		die.material_override = game.art.classic_materials.dice if style == "classic" else game.art.dice_materials[0]
		stage.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var image = stage.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(256,256,Image.INTERPOLATE_LANCZOS)
		image = image.get_region(Rect2i(16,16,224,224))
		if image.save_png("res://assets/graphics_"+style+".png") != OK:
			quit(1)
			return
