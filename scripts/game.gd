extends Node3D
const FullscreenButton = preload("res://scripts/fullscreen_button.gd")
const Rules = preload("res://scripts/rules.gd")
const A = "res://assets/"
@onready var show_fullscreen := FullscreenButton.available()
var camera: Camera3D
var flame: Node3D
var candle_light: OmniLight3D
@onready var hd_flame_height = $Flame.position.y
@onready var wax: ShaderMaterial = $Candle/MeshInstance3D.material_override
@onready var flame_energy: float = $CandleLight.light_energy
var flicker_rng = RandomNumberGenerator.new()
var shadows = preload("res://scripts/piece_shadows.gd").new()
var contacts = {}
var contact_level := 1.0
var clock = 0.0
var state = "menu"
var money = [20,20]
var bets = [0,0]
var hands = [[],[]]
var die_ids = [range(5),range(5,10)]
var selected: Array = []
var lifts := {}
var dice: Array = []
var coins: Array = []
var ui: Control
var music: AudioStreamPlayer
var quitting = false
var generation = 0
var dark = false
var flame_level := 1.0
var melt := 1.0
var wax_heat := 1.0
var wick_heat := 1.0
const EMBER_SECONDS = 2.2
const COOL_SECONDS = 16.0
const SET_SECONDS = 5.0
@export var classic_environment: Environment
var classic = false
var classic_materials = {}
var shadow_material: ShaderMaterial
var fire_frames: Array[Texture2D] = []
var materials = {}
var meshes = {}
var lang = "ru" if OS.get_locale_language() == "ru" else "en"
var result_index = 0
var result_combos = [0,0]
var rolling_who = -1
var rolling_indices: Array = []
var dice_shape: Shape3D
const DieFaces = preload("res://scripts/die_faces.gd")
var dice_materials: Array[ShaderMaterial] = []
var die_faces = DieFaces.new()
var hand_material = ShaderMaterial.new()
var config = ConfigFile.new()
const GRAVITY_SCALE = 2.5
const COIN_SIZE = 1.45
var next_drop = 0.0

@onready var coin_shape = make_coin_shape()

func _ready():
	hand_material.shader = preload("res://scripts/hand_face.gdshader")
	for key in ["dice","coin"]:
		meshes[key] = load("res://models/"+key+".obj")
	materials.dice = material("cube",0.53,0.0,0.92)
	# Separate material uniforms work on WebGL Compatibility too.
	for slot in DieFaces.DICE:
		var variant = materials.dice if slot == 0 else materials.dice.duplicate()
		variant.set_shader_parameter("die_index",slot)
		variant.set_shader_parameter("window_dir",$WindowLight.basis.z)
		variant.set_shader_parameter("candle_source",$Flame.position)
		dice_materials.append(variant)
	materials.coin = material("coin",0.68,0.82,1.55)
	materials.table = $Table/MeshInstance3D.material_override
	materials.candle = wax
	# Match baked reflections and HUD fill to the HD directional light.
	for mat in dice_materials + [materials.coin,wax,die_faces.icons,die_faces.frame,die_faces.backing]:
		mat.set_shader_parameter("window_scale",$WindowLight.light_energy / 0.49)
	var board = ShaderMaterial.new()
	board.shader = preload("res://shaders/classic_table.gdshader")
	board.set_shader_parameter("wood",preload("res://assets/table_texture_1.png"))
	classic_materials.table = board
	shadow_material = board.duplicate()
	shadow_material.set_shader_parameter("projected",true)
	for key in ["candle","coin","dice"]:
		var flat = StandardMaterial3D.new()
		flat.albedo_texture = preload("res://assets/wax_texture_1.png") if key == "candle" else materials[key].get_shader_parameter("surface")
		flat.roughness = 0.85
		flat.cull_mode = BaseMaterial3D.CULL_DISABLED
		classic_materials[key] = flat
	dice_shape = BoxShape3D.new()
	dice_shape.margin = 0.08
	add_bounds()
	get_window().title = ProjectSettings.get_setting("application/config/name")
	camera = $Camera3D
	flame = $Flame
	ui = $Interface/Control
	music = $Music
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(quit_game)
	# The classic projection keeps the original silhouette even when the visible mesh changes.
	add_projection($Candle/MeshInstance3D)
	materials.table.set_shader_parameter("board_light",preload("res://assets/board_light.png"))
	for mat in dice_materials + [materials.coin,materials.table]:
		mat.set_shader_parameter("candle_depth",preload("res://assets/candle_depth.png"))
	materials.table.set_shader_parameter("candle",flame.position)
	materials.table.set_shader_parameter("candle_base",Vector2($Candle.position.x,$Candle.position.z))
	add_child(shadows)
	shadows.setup([meshes.dice,meshes.coin],dice_materials + [materials.coin,materials.table,wax])
	config.load("user://settings.cfg")
	lang = str(config.get_value("game","language",lang))
	if lang not in ["ru","en"]: lang = "en"
	if config.get_value("game","music",true): music.play()
	set_classic(config.get_value("game","classic",false))
	get_viewport().size_changed.connect(refresh)
	refresh()

func quit_game():
	if quitting or OS.has_feature("web"):
		return
	quitting = true
	music.stop()
	music.stream = null
	# Let the audio mixer retire the last playback before engine shutdown.
	await get_tree().create_timer(0.1, true, false, true).timeout
	get_tree().quit()

func save_settings():
	config.set_value("game","language",lang)
	config.set_value("game","music",music.playing)
	config.set_value("game","classic",classic)
	config.save("user://settings.cfg")

func set_classic(enabled: bool):
	classic = enabled
	if classic and travelling:
		update_travel(travel_duration)
	if classic and fire_frames.is_empty():
		for i in range(1,26):
			fire_frames.append(load(A+"fire1_%02d.png"%i))
	var style = classic_materials if classic else materials
	$Table/MeshInstance3D.mesh = preload("res://models/table.obj") if classic else preload("res://models/table_hd.res")
	$Table/MeshInstance3D.material_override = style.table
	$Candle/MeshInstance3D.mesh = preload("res://models/candle.obj") if classic else preload("res://models/candle_modern.obj")
	$Candle/MeshInstance3D.material_override = style.candle
	$Candle/MeshInstance3D.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if classic else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for body in dice + coins:
		# Coins waiting for their drop have no visual yet.
		if body.has_node("Surface"):
			var surface = body.get_node("Surface")
			if body in dice:
				surface.material_override = style.dice if classic else dice_materials[body.get_meta("slot")]
			else:
				surface.material_override = style.coin
			body.get_node("Contact").visible = not classic
	camera.environment = classic_environment if classic else null
	$Interface/Vignette.visible = not classic
	$WindowLight.visible = not classic
	shadows.sync(dice,coins,not classic)
	flame.position.y = 4.35 if classic else hd_flame_height
	candle_light = $ClassicLight if classic else $CandleLight
	candle_light.position = flame.position
	update_candle()

func update_candle():
	$Flame/ClassicFire.visible = classic
	$Flame/Fire.visible = not classic
	$Flame/Halo.visible = not classic
	if classic:
		flame_level = 0.0 if dark else 1.0
		flame.visible = not dark
		$Flame/ClassicFire.texture = fire_frames[int(clock*13)%25]
		$Flame/Fire.emitting = false
		$CandleLight.visible = false
	else:
		$Flame/Fire.mesh.material.set_shader_parameter("wick_tip",$Flame/Fire.global_position)
		update_flame(0.0)
	if classic:
		set_contact_level(flame_level)
	$ClassicLight.visible = not dark and classic
	shadow_material.set_shader_parameter("source_position",candle_light.position)
	$Candle/MeshInstance3D/Projection.visible = classic and not dark
	for body in dice + coins:
		if body.has_node("Surface"):
			body.get_node("Surface/Projection").visible = classic and not dark

func material(kind: String, gloss: float, metal: float, relief: float) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = preload("res://shaders/surface.gdshader")
	m.set_shader_parameter("surface",tex(kind+"_texture_1.png"))
	m.set_shader_parameter("relief_map",tex(kind+"_relief.png"))
	m.set_shader_parameter("gloss",gloss)
	m.set_shader_parameter("metal",metal)
	m.set_shader_parameter("relief",relief)
	return m

func set_contact_level(level: float):
	if level == contact_level: return
	contact_level = level
	materials.coin.set_shader_parameter("flame_level",level)
	for mat in dice_materials:
		mat.set_shader_parameter("flame_level",level)
	for quad in contacts.values():
		quad.material.set_shader_parameter("flame_level",level)

func add_contact(body: Node3D, rest_height: float, radius: float, die := false):
	var key = Vector3(rest_height,radius,float(die))
	if not contacts.has(key):
		var mat = ShaderMaterial.new()
		mat.shader = preload("res://shaders/contact.gdshader")
		mat.set_shader_parameter("rest_height",rest_height)
		mat.set_shader_parameter("radius",radius)
		mat.set_shader_parameter("die",die)
		mat.set_shader_parameter("flame_level",contact_level)
		mat.set_shader_parameter("source_position",flame.position)
		var quad = QuadMesh.new()
		quad.material = mat
		contacts[key] = quad
	var shade = MeshInstance3D.new()
	shade.name = "Contact"
	shade.visible = not classic
	shade.mesh = contacts[key]
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.extra_cull_margin = 7.0
	body.add_child(shade)

func add_projection(surface: MeshInstance3D):
	var shadow = MeshInstance3D.new()
	shadow.name = "Projection"
	shadow.mesh = surface.mesh
	shadow.material_override = shadow_material
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.extra_cull_margin = 24.0
	shadow.visible = classic and not dark
	surface.add_child(shadow)

func visual(parent: Node3D, kind: String, size: Vector3 = Vector3.ONE):
	var v = MeshInstance3D.new()
	v.name = "Surface"
	v.mesh = meshes[kind]
	v.material_override = classic_materials[kind] if classic else materials[kind]
	parent.add_child(v)
	v.scale = size
	add_projection(v)

func collision(parent: Node3D, shape: Shape3D):
	var c = CollisionShape3D.new()
	c.shape = shape
	parent.add_child(c)
# Match the original light jitter without consuming random numbers for rolls.
func light_offset() -> float:
	var sign_value = 1 if flicker_rng.randi_range(0,1) else -1
	return sign_value * flicker_rng.randi_range(0,9) / 5000.0

const MENU_FOCUS = Vector3(5,4,-0.5)

# One reversible camera path. Keep the menu orbit angle while playing.
const TRAVEL_TIME = 0.90
var travel := 0.0
var travelling := false
const MAX_TURN_RATE = PI/3.0
const RAMP = 0.20
var travel_duration := TRAVEL_TIME
var start_angle := 0.0
var showing_menu := true
var orbit := 0.0
var table_focus := Vector3.ZERO
var table_offset := Vector3.ZERO

func update_menu_camera():
	camera.position = MENU_FOCUS + Vector3(8*cos(orbit),6,8*sin(orbit))
	camera.look_at(MENU_FOCUS)

func position_camera():
	if travel == 0.0:
		update_menu_camera()
		return
	var finish = atan2(table_offset.z,table_offset.x)
	var turn = finish-start_angle
	var long_arc = smoothstep(0.3,1.25,absf(turn))
	# On long arcs ease into a steady angular speed instead of peaking halfway.
	var ramp_time = minf(travel,1.0-travel)
	var angle_t = (travel-0.5*RAMP)/(1.0-RAMP)
	if ramp_time < RAMP:
		var eased = ramp_time*ramp_time/(2.0*RAMP*(1.0-RAMP))
		angle_t = eased if travel < 0.5 else 1.0-eased
	var t = smoothstep(0.0,1.0,travel)
	var azimuth = start_angle + turn*lerpf(t,angle_t,long_arc)
	# Pull back first. Move the focus in camera-relative coordinates so the
	# candle drifts to its final screen position without sweeping side to side.
	var pan = smoothstep(0.32*long_arc,1.0,travel)
	var shift = (table_focus-MENU_FOCUS).rotated(Vector3.UP,(finish-azimuth)*long_arc)
	var focus = MENU_FOCUS + shift*pan
	t = lerpf(t,1.0-pow(1.0-t,2.0),long_arc)
	var radius = lerpf(8.0,Vector2(table_offset.x,table_offset.z).length(),t)
	var height = lerpf(6.0,table_offset.y,t) + 1.2*sin(PI*t)
	camera.position = focus + Vector3(radius*cos(azimuth),height,radius*sin(azimuth))
	camera.look_at(focus)

func update_travel(delta: float):
	var target = 0.0 if state == "menu" else 1.0
	travel = move_toward(travel,target,delta/travel_duration)
	travelling = travel != target
	if showing_menu != (travel < 0.5):
		refresh()
	else:
		position_camera()
	# Exchange the controls only while both screens are fully transparent.
	ui.modulate.a = smoothstep(0.10,0.90,absf(travel*2.0-1.0))
	if not travelling:
		ui.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
		ui.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED

func begin_travel():
	if classic: return
	if not travelling:
		var table_angle = atan2(table_offset.z,table_offset.x)
		var turn = angle_difference(orbit,table_angle)
		start_angle = table_angle-turn
		var peak = lerpf(1.5,1.0/(1.0-RAMP),smoothstep(0.3,1.25,absf(turn)))
		travel_duration = maxf(TRAVEL_TIME,absf(turn)*peak/MAX_TURN_RATE)
	travelling = true
	ui.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	ui.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED

func update_flame(delta: float):
	# Reverse in place on a second click, without restarting the particles.
	flame_level = move_toward(flame_level,0.0 if dark else 1.0,delta/(0.24 if dark else 0.36))
	var level := smoothstep(0.0,1.0,flame_level)
	set_contact_level(level)
	die_faces.set_light(level)
	var intensity := level * (1.0 + 0.018*sin(clock*8.5) + 0.007*sin(clock*15.5))
	var active := level > 0.0
	flame.visible = active
	candle_light.visible = active
	candle_light.light_energy = flame_energy*intensity
	# The center of the flame moves less than its tip, along the same curve.
	var wind = Vector2(sin(clock*3.2)+0.25*sin(clock*6.7)+0.08*sin(clock*10.1),cos(clock*3.7))
	var drift = wind*0.095*level
	candle_light.position = flame.position + Vector3(drift.x,0.0,drift.y)*0.08
	materials.table.set_shader_parameter("candle",candle_light.position)
	materials.coin.set_shader_parameter("candle_source",candle_light.position)
	for mat in dice_materials:
		mat.set_shader_parameter("candle_source",candle_light.position)
	$Flame/Fire.mesh.material.set_shader_parameter("drift",drift)
	$Flame/Fire.emitting = active
	$Flame/Fire.mesh.material.set_shader_parameter("level",level)
	$Flame/Halo.scale = Vector3.ONE * maxf(0.001,intensity)
	materials.table.set_shader_parameter("heat",level)
	wax.set_shader_parameter("heat",intensity)
	wax.set_shader_parameter("ember",wick_heat)
	wax.set_shader_parameter("melt",melt)

func _process(delta):
	clock += delta
	shadows.sync(dice,coins,not classic)
	# Preserve the original 25-frame flicker cadence independently of the particles.
	var frame = int(clock*13)%25
	if classic and candle_light.visible and frame%3 == 0:
		candle_light.position = flame.position + Vector3(light_offset(),light_offset(),light_offset())
		shadow_material.set_shader_parameter("source_position",candle_light.position)
	# The pool loses heat before it starts to set. Relighting reverses the same curve.
	wax_heat = move_toward(wax_heat,0.0 if dark else 1.0,delta/COOL_SECONDS if dark else delta*1.5)
	melt = 0.1*wax_heat + 0.9*smoothstep(0.0,SET_SECONDS/COOL_SECONDS,wax_heat)
	wick_heat = move_toward(wick_heat,0.0 if dark else 1.0,delta/EMBER_SECONDS if dark else delta*3.0)
	if classic:
		$Flame/ClassicFire.texture = fire_frames[frame]
		candle_light.light_energy = 3.8+0.12*sin(clock*17)+0.07*sin(clock*31)
	else:
		update_flame(delta)
	if travelling:
		update_travel(delta)
	elif state == "menu":
		orbit = wrapf(orbit+delta*0.1,0.1-PI,0.1+PI)
		update_menu_camera()

	if classic:
		# Keep the sprite just in front of the wick as in RenderFlame.
		var toward_camera = camera.position - flame.position
		toward_camera.y = 0.0
		$Flame/ClassicFire.position = toward_camera.normalized() * 0.1

# Touch also moves Godot's emulated mouse, which stays at the last tap.
# Keep press feedback, but only restore hover on real mouse input.
var touch_input := false

func _input(event):
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	if not touch and not (event is InputEventMouseMotion or event is InputEventMouseButton):
		return
	if event.device == InputEvent.DEVICE_ID_EMULATION or touch == touch_input:
		return
	touch_input = touch
	if not is_instance_valid(ui): return
	for button in ui.get_children():
		if button is TextureButton:
			button.texture_hover = null if touch_input else button.texture_pressed

func _unhandled_input(event):
	if travelling:
		if state != "menu" and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			menu()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if state == "menu":
				quit_game()
			else:
				menu()
		elif event.keycode in [KEY_SPACE,KEY_ENTER]: throw_pressed()
		elif event.keycode == KEY_L:
			lang = "ru" if lang == "en" else "en"
			save_settings()
			refresh()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if camera.unproject_position(flame.position).distance_to(event.position) < maxf(22,ui.size.y/24):
			dark = not dark
			update_candle()

func clear_bodies(list: Array):
	for b in list:
		if is_instance_valid(b): b.queue_free()
	list.clear()
func menu():
	if state != "menu": begin_travel()
	generation += 1
	state = "menu"
	rolling_who = -1
	rolling_indices.clear()
	clear_bodies(dice)
	clear_bodies(coins)
	next_drop = clock
	refresh()
func new_game():
	if state == "menu": begin_travel()
	generation += 1
	money = [20,20]
	bets = [0,0]
	next_round()
func next_round():
	clear_bodies(dice)
	clear_bodies(coins)
	next_drop = clock
	hands = [[],[]]
	die_ids = [range(5),range(5,10)]
	selected.clear()
	state = "bet"
	refresh()
func add_bounds():
	# The table is the floor. Keep even airborne dice inside the camera frame.
	var walls = StaticBody3D.new()
	add_child(walls)
	for side in [-1, 1]:
		add_wall(walls, Vector3(-2.5+6*side,3,3), Vector3(1,8,16))
		add_wall(walls, Vector3(-2.5,3,3+7.5*side), Vector3(13,8,1))
	# Coins enter from above the dice ceiling.
	var ceiling = StaticBody3D.new()
	ceiling.collision_layer = 2
	ceiling.collision_mask = 0
	add_child(ceiling)
	add_wall(ceiling, Vector3(-2.5,6.5,3), Vector3(13,1,16))

func add_wall(walls: StaticBody3D, center: Vector3, dimensions: Vector3):
	var shape = BoxShape3D.new()
	shape.size = dimensions
	var c = CollisionShape3D.new()
	c.shape = shape
	c.position = center
	walls.add_child(c)

func make_die(pos: Vector3, slot: int = 0) -> RigidBody3D:
	var b = RigidBody3D.new()
	b.gravity_scale = GRAVITY_SCALE
	b.collision_mask = 3
	b.mass = 0.01
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = 0.65
	b.physics_material_override.bounce = 0.22
	b.angular_damp = 1.6
	b.linear_damp = 0.15
	b.continuous_cd = true
	b.position = pos
	add_child(b)
	collision(b,dice_shape)
	b.set_meta("slot",slot)
	visual(b,"dice")
	if not classic:
		b.get_node("Surface").material_override = dice_materials[slot]
	add_contact(b,0.5,1.03,true)
	return b

func make_coin_shape() -> ConvexPolygonShape3D:
	# Flat faces give resting coins stable contact points in a pile.
	var shape = ConvexPolygonShape3D.new()
	var points = PackedVector3Array()
	for i in range(16):
		var angle = TAU*i/16
		for y in [-0.05,0.05]:
			points.append(Vector3(cos(angle)*0.5,y,sin(angle)*0.5)*COIN_SIZE)
	shape.points = points
	shape.margin = 0.005
	return shape

func add_coin():
	# Space out simultaneous bets so coins never spawn inside one another.
	var coin = RigidBody3D.new()
	coin.mass = 0.007
	coin.linear_damp = 1.2
	coin.angular_damp = 3.0
	coin.continuous_cd = true
	coin.physics_material_override = PhysicsMaterial.new()
	coin.physics_material_override.friction = 0.7
	coin.physics_material_override.bounce = 0.16
	coin.position = Vector3(randf_range(-7,-5),4+coins.size()*0.22,randf_range(-3,-1))
	coin.rotation = Vector3(randf_range(-0.3,0.3),randf()*TAU,randf_range(-0.3,0.3))
	coin.gravity_scale = 0.0
	add_child(coin)
	coins.append(coin)
	var delay = maxf(0,next_drop-clock)
	next_drop = clock+delay+0.12
	if delay > 0:
		await get_tree().create_timer(delay).timeout
		if not is_instance_valid(coin) or coin.is_queued_for_deletion(): return
	collision(coin,coin_shape)
	visual(coin,"coin",Vector3.ONE*COIN_SIZE)
	add_contact(coin,COIN_SIZE*0.05,COIN_SIZE*0.76)
	coin.gravity_scale = GRAVITY_SCALE
	coin.sleeping = false

func pay(who: int, amount: int):
	money[who] -= amount
	bets[who] += amount
	for i in range(amount): add_coin()
func bet():
	if state == "bet" and money[0]>0 and bets[0]<10:
		pay(0,1)
		refresh()
func swap(i: int):
	if state != "swap": return
	var was_selected = i in selected
	if was_selected:
		selected.erase(i)
		money[0] += 1
		bets[0] -= 1
		if not coins.is_empty(): coins.pop_back().queue_free()
	elif money[0]>0:
		selected.append(i)
		pay(0,1)
	if not classic and was_selected != (i in selected) and not lifts.has(i):
		lifts[i] = float(was_selected)
	refresh()
func top_value(b: RigidBody3D) -> int:
	var normals = DieFaces.NORMALS
	var best = -2.0
	var value = 1
	for i in range(6):
		var y = (b.global_basis * normals[i]).y
		if y>best:
			best = y
			value = i+1
	return value

func roll_settled() -> bool:
	# A queued coin may still land on a sleeping die. Ignore only tiny
	# residual motion in the pile, which can persist after the last drop.
	for coin in coins:
		if coin.gravity_scale == 0.0: return false
		if not coin.sleeping and (coin.linear_velocity.length() > 0.05 or coin.angular_velocity.length() > 0.1):
			return false
	for die in dice:
		if not die.sleeping: return false
	return true

# Hold the natural resting pose briefly before revealing the result.
const ROLL_REST_SECONDS = 0.25

func roll(who: int, indices: Array, token: int):
	clear_bodies(dice)
	rolling_who = who
	rolling_indices = indices.duplicate()
	refresh()
	if indices.is_empty():
		rolling_who = -1
		rolling_indices.clear()
		return
	for i in range(indices.size()):
		# Stagger the dice along the near edge without overlapping at release.
		var lane = i - (indices.size()-1)*0.5
		var b = make_die(Vector3(1.55+0.5*(i%2),4.0+0.2*i,4+lane*1.85),die_ids[who][indices[i]])
		b.rotation = Vector3(randf()*TAU,randf()*TAU,randf()*TAU)
		var forward = randf_range(-4.5,-2.5) + 1.65*minf(lane,0.0)
		b.linear_velocity = Vector3(forward,randf_range(0,1),lane*0.5+randf_range(-2,2))
		var axis = Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1)).normalized()
		b.angular_velocity = axis*randf_range(6,11)
		dice.append(b)
	var still = 0.0
	while still < ROLL_REST_SECONDS:
		await get_tree().physics_frame
		if token != generation: return
		if roll_settled():
			still += get_physics_process_delta_time()
		else:
			still = 0.0
	if hands[who].is_empty(): hands[who] = [0,0,0,0,0]
	for i in range(indices.size()): hands[who][indices[i]] = top_value(dice[i])
	# Sort values and identities together. Equal rolls retain their relative order.
	var order = range(5)
	order.sort_custom(func(a,b):
		if hands[who][a] == hands[who][b]: return a < b
		return hands[who][a] < hands[who][b])
	die_ids[who] = order.map(func(i): return die_ids[who][i])
	hands[who] = order.map(func(i): return hands[who][i])
	rolling_who = -1
	rolling_indices.clear()
	refresh()
func throw_pressed():
	var token = generation
	if state == "bet":
		state = "rolling"
		pay(1,mini(money[1],bets[0]))
		refresh()
		await roll(0,[0,1,2,3,4],token)
		if token != generation: return
		await get_tree().create_timer(0.45).timeout
		if token != generation: return
		await roll(1,[0,1,2,3,4],token)
		if token != generation: return
		clear_bodies(dice)
		state = "swap"
		refresh()
	elif state == "swap":
		state = "rolling"
		refresh()
		await roll(0,selected.duplicate(),token)
		if token != generation: return
		selected.clear()
		var ai = Rules.ai_swap(hands[1],money[1])
		pay(1,ai.size())
		refresh()
		await roll(1,ai,token)
		if token != generation: return
		finish()
	elif state == "result":
		if money[0]==0 or money[1]==0: menu()
		else: next_round()
func finish():
	var a = Rules.score(hands[0])
	var b = Rules.score(hands[1])
	var winner = -1
	if a.x>b.x or (a.x==b.x and a.y>b.y): winner = 0
	elif b.x>a.x or (a.x==b.x and b.y>a.y): winner = 1
	if winner == -1:
		money[0]+=bets[0]
		money[1]+=bets[1]
	else: money[winner]+=bets[0]+bets[1]
	bets = [0,0]
	clear_bodies(coins)
	next_drop = clock
	result_index = 0 if winner==-1 else (1 if winner==0 else 2)
	result_combos = [a.x,b.x]
	state = "result"
	refresh()
func tex(file: String) -> Texture2D:
	return load(A+file)
func picture(texture: Texture2D, p: Vector2, s: Vector2):
	var t = TextureRect.new()
	t.texture = texture
	if texture is AtlasTexture: t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.position = p
	t.size = s
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(t)
	return t
func image_button(file: String, p: Vector2, s: Vector2, action: Callable, locked: bool=false, hover: String="", lockfile: String=""):
	var t = texture_button(tex(file),p,s,action,locked)
	if not classic and file == "button_exit_1.png":
		t.material = preload("res://assets/hd_controls.tres")
	if hover != "":
		t.texture_pressed = tex(hover)
		if not touch_input: t.texture_hover = t.texture_pressed
	if lockfile != "": t.texture_disabled = tex(lockfile)
	return t
func texture_button(texture: Texture2D, p: Vector2, s: Vector2, action: Callable, locked: bool):
	var t = TextureButton.new()
	t.texture_normal = texture
	t.ignore_texture_size = true
	t.stretch_mode = TextureButton.STRETCH_SCALE
	t.position = p
	t.size = s
	t.disabled = locked
	# Refresh replaces the controls. Let touch dispatch finish before removing them.
	t.pressed.connect(action,CONNECT_DEFERRED)
	ui.add_child(t)
	return t
func bitmap_label(file: String, p: Vector2, s: Vector2):
	var origin = p.round()
	var t = picture(tex("labels/"+file+".png"),origin,(p+s).round()-origin)
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return t
func menu_button(index: int,p: Vector2,s: Vector2,action: Callable):
	var file = "labels/"+lang+"_menu"+str(index)
	var b = image_button(file+".png",p,s,action,false,file+"_hover.png")
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
# Horizontal centers of the five openings in the 256 x 64 frame.
const SLOT_X = [28.6, 78.5, 128.3, 178.2, 227.9]

const CLASSIC_CENTERS = [
	Vector2(118,30), Vector2(119.5,82), Vector2(204.5,211.5),
	Vector2(52,212), Vector2(124,210.5), Vector2(122,148)
]

func classic_face(value: int, marked: bool) -> AtlasTexture:
	var face = AtlasTexture.new()
	face.atlas = tex("cube_texture_lock_1.png" if marked else "cube_texture_1.png")
	var crop = Vector2(72,54)
	face.region = Rect2(CLASSIC_CENTERS[value-1]-crop*0.5,crop)
	return face

func hand_button(value: int, who: int, index: int, panel: Rect2, locked: bool, marked: bool):
	var center = panel.position + panel.size * Vector2(SLOT_X[index]/256.0,0.5)
	var size = Vector2.ONE * (roundf(panel.size.y*0.75) + 2.0)
	var face = die_faces.faces[die_ids[who][index]*6+value-1]
	if classic:
		face = classic_face(value,marked)
	var button = texture_button(face,center-size*0.5,size,swap.bind(index),locked)
	button.material = hand_material if classic else die_faces.icons
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if not classic and not locked and (marked or index in lifts):
		raised_face(button,index,marked)

func raised_face(button: TextureButton, index: int, marked: bool):
	var target = float(marked)
	var start = lifts.get(index,target)
	if start == target:
		lifts.erase(index)
		if not marked: return
	# Move only the artwork. The original button keeps its hit rectangle.
	button.self_modulate.a = 0.0
	var side = button.size.x
	var shadow = Panel.new()
	shadow.name = "CastShadow"
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.size = button.size*0.94
	shadow.position = button.size*0.03
	shadow.z_index = 1
	var style = StyleBoxFlat.new()
	style.set_corner_radius_all(roundi(side*0.16))
	style.bg_color = Color(0.03,0.015,0.006,0.48)
	style.shadow_color = Color(0,0,0,0.6)
	style.shadow_size = maxi(2,roundi(side*0.12))
	style.shadow_offset = Vector2(0.035,0.055)*side
	shadow.add_theme_stylebox_override("panel",style)
	button.add_child(shadow)
	var face = TextureRect.new()
	face.name = "RaisedFace"
	face.texture = button.texture_normal
	face.material = die_faces.icons
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.size = button.size
	face.pivot_offset = button.size*0.5
	face.z_index = 2
	button.add_child(face)
	var update = func(amount: float):
		shadow.modulate.a = amount
		face.scale = Vector2.ONE*(1.0+0.115*amount)
		face.position = Vector2.UP*side*0.245*amount
	update.call(start)
	if start == target: return
	# Preserve progress when another bet rebuilds the UI mid-animation.
	var tween = button.create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(func(amount):
		lifts[index] = amount
		update.call(amount),start,target,0.135*absf(target-start))
	tween.tween_callback(func():
		lifts.erase(index)
		if not marked:
			button.self_modulate.a = 1.0
			face.queue_free()
			shadow.queue_free())

func toggle_graphics():
	set_classic(not classic)
	save_settings()
	refresh()

func toolbar(width: float, side: float):
	# Show the style the player will get on the next click.
	var origin = Vector2(width-side,side)
	var size = Vector2.ONE*side
	var icon = "button_color" if classic else "button_sepia"
	var button = image_button(icon+".png",origin,size,toggle_graphics,false,icon+"_active.png")
	button.name = "GraphicsButton"
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if show_fullscreen:
		var fullscreen = FullscreenButton.new()
		fullscreen.position = origin+Vector2(0,side)
		fullscreen.size = size
		ui.add_child(fullscreen)
		if touch_input: fullscreen.texture_hover = null

	var last = Vector2(width-side,0)
	if showing_menu:
		image_button("button_music_on_1.png" if music.playing else "button_music_off_1.png",last,size,func():
			if music.playing: music.stop()
			else: music.play()
			save_settings()
			refresh(),false,"button_music_active_1.png")
	else:
		image_button("button_exit_1.png",last,size,menu,false,"button_exit_active_1.png")

func layout_table(view: Vector2):
	var aspect = view.x/view.y
	table_focus = Vector3(0,0,4)
	table_offset = Vector3(18,12,8)-table_focus
	if aspect >= 4.0/3.0: return

	# Look slightly farther down the table, keeping the same vertical FOV.
	var target = Vector3(-2.5,1,3)
	var back = Vector3(1,1.05,0).normalized()
	# Allow for perspective at the nearest top corner of the dice enclosure.
	var near_depth = (Vector3(3,6,3)-target).dot(back)
	var distance = near_depth + 7.15/(aspect*tan(deg_to_rad(camera.fov*0.5)))
	# Blend through near-square sizes so resizing never snaps the view.
	var wide = smoothstep(1.0,4.0/3.0,aspect)
	var eye = (target+back*distance).lerp(table_focus+table_offset,wide)
	table_focus = target.lerp(table_focus,wide)
	table_offset = eye-table_focus

func refresh():
	if not is_instance_valid(ui): return
	if not travelling:
		travel = 0.0 if state == "menu" else 1.0
	layout_table(get_viewport().get_visible_rect().size)
	position_camera()
	if travelling and (travel < 0.5) != (state == "menu"):
		return
	showing_menu = state == "menu"
	if state != "swap" or classic: lifts.clear()
	for child in ui.get_children():
		ui.remove_child(child)
		child.queue_free()
	var v = get_viewport().get_visible_rect().size
	# Keep the same pixel grid for all three toolbar slots across game states.
	var side = roundf(minf(v.y*0.094,v.x*0.16))
	# Keep both hands aligned. Stack the action buttons only when the
	# remaining space beside the lower hand cannot fit them side by side.
	var k = minf(v.y/660.0,(v.x-side)/544.0)
	var stacked = 544*k+224*0.85*k > v.x
	if stacked: k = minf(k,v.x/(544+128*0.85))
	toolbar(v.x,side)
	if state == "menu":
		k = minf((v.x-2*(side+4))/300.0,minf(v.x/440.0,v.y/660.0))
		update_menu_camera()
		# Use the typical flame tip on the orbit axis so flicker never moves the buttons.
		var tip = camera.unproject_position(MENU_FOCUS+Vector3.UP*0.78).y
		position_camera()
		var menu_height = 65.0 if OS.has_feature("web") else 135.0
		var top = (tip-menu_height*k)*0.5
		menu_button(0,Vector2(v.x/2-150*k,top),Vector2(300,65)*k,new_game)
		if not OS.has_feature("web"):
			menu_button(1,Vector2(v.x/2-150*k,top+70*k),Vector2(300,65)*k,quit_game)
		return
	var actions = k*0.85
	for who in range(2):
		var y = v.y-96*k if who==0 else 0.0
		var panel = Rect2(Vector2(0,y),Vector2(432,96)*k)
		# The HD atlas margins align its plank seams inside the classic frame.
		var box = tex("box_texture_1.png") if classic else preload("res://assets/box_texture_hd.tres")
		var backing = picture(box,panel.position,panel.size)
		if not classic:
			backing.material = die_faces.backing
		for i in range(hands[who].size()):
			var marked = who==0 and i in selected and state=="swap"
			if hands[who][i]>0 and not (who == rolling_who and i in rolling_indices):
				hand_button(hands[who][i],who,i,panel,who!=0 or state!="swap",marked)
		var frame = picture(tex("frame_texture_1.png"),panel.position,panel.size)
		if not classic:
			frame.material = die_faces.frame
		var balance_icon = picture(tex("coin_texture_1.png") if classic else die_faces.coin,Vector2(440*k,y+8*k),Vector2(32,32)*k)
		var bet_icon = picture(tex("rate.png") if classic else die_faces.pile,Vector2(436*k,y+46*k),Vector2(40,40)*k)
		if not classic:
			balance_icon.material = die_faces.coin_light
			bet_icon.material = die_faces.pile_light
		bitmap_label("count"+str(money[who]),Vector2(474*k,y+11.5*k),Vector2(58,25)*k)
		bitmap_label("count"+str(bets[who]),Vector2(474*k,y+53.5*k),Vector2(58,25)*k)
	var rate_pos = v-Vector2(224,96)*actions
	if stacked: rate_pos = v-Vector2(112,224)*actions
	image_button("button_rate_1.png",rate_pos,Vector2(96,96)*actions,bet,state!="bet","button_rate_active_1.png","button_rate_lock_1.png")
	image_button("button_throw_1.png",v-Vector2(128,128)*actions,Vector2(128,128)*actions,throw_pressed,state not in ["bet","swap"],"button_throw_active_1.png","button_throw_lock_1.png")
	if state == "result":
		# Fit the result either between the two hands or inside the side controls.
		var top = side*(3 if show_fullscreen else 2)
		var bottom = (224 if stacked else 128)*actions
		var vertical = (v.y-2*maxf(top,bottom))/3.0
		var inset = (v.x-2*maxf(side,128*actions))/4.0
		var s = Vector2(4,3)*minf(minf(v.x/4.0,(v.y-256*actions)/3.0),maxf(vertical,inset))
		var p = (v-s)/2
		image_button("final_texture_1.png" if classic else "final_texture_hd.png",p,s,throw_pressed)
		bitmap_label(lang+"_result"+str(result_index),p+Vector2(s.x*0.19,s.y*0.24),Vector2(s.x*0.62,s.y*0.16))
		bitmap_label(lang+"_combo"+str(result_combos[0]),p+Vector2(s.x*0.2,s.y*0.41),Vector2(s.x*0.6,s.y*0.065))
		bitmap_label("vs",p+Vector2(s.x*0.4,s.y*0.48),Vector2(s.x*0.2,s.y*0.055))
		bitmap_label(lang+"_combo"+str(result_combos[1]),p+Vector2(s.x*0.2,s.y*0.54),Vector2(s.x*0.6,s.y*0.065))
		if money[0]==0 or money[1]==0:
			var index = 0 if money[0]==0 else 1
			for j in range(2):
				bitmap_label(lang+"_extra"+str(index)+"_"+str(j),p+Vector2(s.x*0.2,s.y*(0.64+j*0.065)),Vector2(s.x*0.6,s.y*0.065))
