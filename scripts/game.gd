extends Node3D
const FullscreenButton = preload("res://scripts/fullscreen_button.gd")
const GameText = preload("res://scripts/game_text.gd")
const Rules = preload("res://scripts/rules.gd")
const A = "res://assets/"
@onready var show_fullscreen := FullscreenButton.available()
var camera: Camera3D
var flame: Node3D
var candle_light: OmniLight3D
@onready var hd_flame_height = $Flame.position.y
@onready var wax: ShaderMaterial = $Candle/MeshInstance3D.material_override
@onready var flame_energy: float = $CandleLight.light_energy
const FLICKER_INTERVAL = 3.0 / 13.0
var flicker_elapsed := 0.0
var flicker_rng = RandomNumberGenerator.new()
@onready var shadows = preload("res://scripts/piece_shadows.gd").new()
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
# Detached bodies have neither a physics space nor a render scenario.
var spare_dice := []
var spare_coins := []
var pending_drops := {}
var ui: Control
var music: AudioStreamPlayer
@onready var music_volume: float = $Music.volume_linear
var music_enabled := true
var options = preload("res://scripts/options.gd").new()
var web_audio
var visibility_changed_web
var audio_changed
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
# The selection changes immediately; the main renderer stays HD during a mix.
var classic := false
var render_classic := false
var transition = preload("res://scripts/graphics_transition.gd").new()
var classic_materials = {}
var shadow_material: ShaderMaterial
var fire_frames: Array[Texture2D] = []
var materials = {}
var textures := {}
var warming_up := false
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

func linear_light(color: Color, energy: float) -> Vector3:
	var linear = color.srgb_to_linear()
	return Vector3(linear.r,linear.g,linear.b)*energy

func _ready():
	if not OS.has_feature("mobile") and DisplayServer.get_name() != "headless":
		var hook = preload("res://assets/hook.png")
		for shape in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND]:
			Input.set_custom_mouse_cursor(hook, shape, Vector2(1, 5))
	hand_material.shader = preload("res://scripts/hand_face.gdshader")
	for key in ["dice","coin"]:
		meshes[key] = load("res://models/"+key+".obj")
	materials.dice = material("cube",0.53,0.0,0.92)
	# Separate material uniforms work on WebGL Compatibility too.
	for slot in DieFaces.DICE:
		var variant = materials.dice if slot == 0 else materials.dice.duplicate()
		variant.set_shader_parameter("die_index",slot)
		variant.set_shader_parameter("window_dir",$WindowLight.basis.z)
		dice_materials.append(variant)
	materials.coin = material("coin",0.68,0.82,1.55)
	materials.table = $Table/MeshInstance3D.material_override
	materials.candle = wax
	# The bake stores transport only. Keep light colors and energy in the scene.
	var room = $WorldEnvironment.environment
	wax.set_shader_parameter("room_light",linear_light(room.ambient_light_color,room.ambient_light_energy))
	wax.set_shader_parameter("window_light",linear_light($WindowLight.light_color,$WindowLight.light_energy))
	wax.set_shader_parameter("fire_light",linear_light($CandleLight.light_color,flame_energy))
	# Match baked reflections and HUD fill to the HD directional light.
	for mat in dice_materials + [materials.coin,die_faces.icons,die_faces.frame,die_faces.backing]:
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
	materials.table.set_shader_parameter("candle_base",Vector2($Candle.position.x,$Candle.position.z))
	add_child(shadows)
	shadows.setup([meshes.dice,meshes.coin],dice_materials + [materials.coin,materials.table,wax],
		materials.table,$Table/MeshInstance3D.global_transform)
	# Keep ordinary gameplay opaque. Only the short exit transition needs blending.
	for source in dice_materials + [materials.coin]:
		var faded = source.duplicate()
		faded.shader = preload("res://shaders/piece_fade.gdshader")
		fade_materials[source] = faded
		shadows.receivers.append(faded)
	config.load("user://settings.cfg")
	lang = str(config.get_value("game","language",lang))
	if lang not in ["ru","en"]: lang = "en"
	music_enabled = config.get_value("game","music",true)
	if OS.has_feature("web"):
		# Stream the long Ogg instead of allocating full-length PCM buffers on first input.
		music.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		visibility_changed_web = JavaScriptBridge.create_callback(on_web_visibility)
		browser_window.addEventListener("dicevisibility",visibility_changed_web)
		get_tree().paused = browser_window.document.hidden
		web_audio = JavaScriptBridge.get_interface("diceAudio")
		if web_audio != null:
			audio_changed = JavaScriptBridge.create_callback(on_audio_changed)
			web_audio.addEventListener("statechange",audio_changed)
	$Interface.add_child(options)
	options.setup(self)
	sync_music()
	set_classic(true)
	transition.setup(self)
	if not config.get_value("game","classic",false): set_classic(false)
	for i in 5: spare_dice.append(build_die())
	# Both players share a total of 40 coins.
	for i in 40: spare_coins.append(build_coin())
	get_viewport().size_changed.connect(refresh)
	get_viewport().size_changed.connect(update_hover,CONNECT_DEFERRED)
	refresh()
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_args().has("--script"):
		$Startup.prepare(self)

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
	config.set_value("game","music",music_enabled)
	config.set_value("game","classic",classic)
	config.save("user://settings.cfg")

func _exit_tree():
	# Delayed coins have left the pool but are not children yet.
	for coin in pending_drops: coin.free()
	pending_drops.clear()
	for pool in [spare_dice,spare_coins]:
		for body in pool: body.free()
		pool.clear()
	if visibility_changed_web != null:
		browser_window.removeEventListener("dicevisibility",visibility_changed_web)
	if web_audio != null:
		web_audio.removeEventListener("statechange",audio_changed)

func on_web_visibility(args):
	get_tree().paused = args[0].detail

func on_audio_changed(_args):
	sync_music.call_deferred()

func choose_language(code: String):
	lang = code
	save_settings()
	refresh()
	options.layout()

func sync_music():
	# Only start the stream once Web Audio can actually play it.
	# Keep a running decoder and the current loop position when muted.
	music.volume_linear = music_volume if music_enabled else 0.0
	if music_enabled and not music.playing and (web_audio == null or web_audio.state == "running"):
		music.play()
	options.music.set_pressed_no_signal(music_enabled)

func toggle_music():
	# A press that unlocks sound must not immediately mute it again.
	var unlock = web_audio != null and JavaScriptBridge.eval("window.diceAudioBlocked === true")
	music_enabled = unlock or not music_enabled
	sync_music()
	save_settings()

func set_classic(enabled: bool):
	if transition.active: transition.stop()
	classic = enabled
	apply_style(enabled)

func apply_style(enabled: bool):
	render_classic = enabled
	if render_classic and travelling:
		update_travel(travel_duration)
	if render_classic and fire_frames.is_empty():
		for i in range(1,26):
			fire_frames.append(tex("fire1_%02d.png"%i))
	var style = classic_materials if render_classic else materials
	$Table/MeshInstance3D.mesh = preload("res://models/table.obj") if render_classic else preload("res://models/table_hd.res")
	$Table/MeshInstance3D.material_override = style.table
	$Candle/MeshInstance3D.mesh = preload("res://models/candle.obj") if render_classic else preload("res://models/candle_modern.obj")
	$Candle/MeshInstance3D.material_override = style.candle
	$Candle/MeshInstance3D.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if render_classic else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for body in dice + coins:
		if not body.is_inside_tree(): continue
		if body.has_node("Surface"):
			var surface = body.get_node("Surface")
			if body in dice:
				surface.material_override = style.dice if render_classic else dice_materials[body.get_meta("slot")]
			else:
				surface.material_override = style.coin
			body.get_node("Contact").visible = not render_classic
	camera.environment = classic_environment if render_classic else null
	$Interface/Vignette.visible = not render_classic
	$WindowLight.visible = not render_classic
	shadows.sync(dice,coins,not render_classic)
	flame.position.y = 4.35 if render_classic else hd_flame_height
	candle_light = $ClassicLight if render_classic else $CandleLight
	candle_light.position = flame.position
	update_candle()

func update_candle():
	$Flame/ClassicFire.visible = render_classic
	$Flame/Fire.visible = not render_classic
	$Flame/Halo.visible = not render_classic
	if render_classic:
		flame_level = 0.0 if dark else 1.0
		flame.visible = not dark
		$Flame/ClassicFire.texture = fire_frames[int(clock*13)%25]
		flicker_elapsed = 0.0
		$CandleLight.visible = false
	else:
		update_flame(0.0,true)
	if render_classic:
		set_contact_level(flame_level)
	$ClassicLight.visible = not dark and render_classic
	if render_classic: shadow_material.set_shader_parameter("source_position",candle_light.position)
	$Candle/MeshInstance3D/Projection.visible = render_classic and not dark
	for body in dice + coins:
		if body.has_node("Surface"):
			body.get_node("Surface/Projection").visible = render_classic and not dark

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
	for quad in contacts.values():
		quad.material.set_shader_parameter("flame_level",level)

func add_contact(body: Node3D, rest_height: float, radius: float, die := false):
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
		mat.set_shader_parameter("source_position",Vector3(flame.position.x,hd_flame_height,flame.position.z))
		var quad = QuadMesh.new()
		quad.material = mat
		contacts[key] = quad
	var shade = MeshInstance3D.new()
	shade.name = "Contact"
	shade.visible = not render_classic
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
	shadow.visible = render_classic and not dark
	surface.add_child(shadow)

func visual(parent: Node3D, kind: String, size: Vector3 = Vector3.ONE):
	var v = shadows.make_surface(parent)
	v.name = "Surface"
	v.mesh = meshes[kind]
	v.material_override = classic_materials[kind] if render_classic else materials[kind]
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
	if fading_pieces:
		if travel <= 0.55:
			clear_exit_pieces()
		else:
			set_piece_opacity(ui.modulate.a)
	if not travelling:
		ui.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
		ui.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED

func begin_travel():
	if transition.active: finish_graphics_transition()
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

# All HD receivers share the moving source. Update the fading and cooling
# uniforms only while their corresponding values change.
var hd_flame := Vector4.ZERO
var last_ember := -1.0
var last_melt := -1.0

func update_flame(delta: float, force := false):
	flame_level = move_toward(flame_level,0.0 if dark else 1.0,delta/(0.24 if dark else 0.36))
	var level := smoothstep(0.0,1.0,flame_level)
	if force or wick_heat != last_ember:
		last_ember = wick_heat
		wax.set_shader_parameter("ember",wick_heat)
	if force or melt != last_melt:
		last_melt = melt
		wax.set_shader_parameter("melt",melt)
	var active := level > 0.0
	if not force and not active and hd_flame.w == 0.0: return
	if force or level != hd_flame.w:
		set_contact_level(level)
		die_faces.set_light(level)
		$Flame/Fire.mesh.material.set_shader_parameter("level",level)
	if force or active != (hd_flame.w > 0.0):
		flame.visible = active
		candle_light.visible = active
	var intensity := level * (1.0 + 0.018*sin(clock*8.5) + 0.007*sin(clock*15.5))
	candle_light.light_energy = flame_energy*intensity
	# The center of the flame moves less than its tip, along the same curve.
	var wind = Vector2(sin(clock*3.2)+0.25*sin(clock*6.7)+0.08*sin(clock*10.1),cos(clock*3.7))
	var drift = wind*0.095*level
	candle_light.position = flame.position + Vector3(drift.x,0.0,drift.y)*0.08
	var pos = candle_light.position
	hd_flame = Vector4(pos.x,pos.y,pos.z,level)
	RenderingServer.global_shader_parameter_set("hd_flame",hd_flame)
	$Flame/Fire.mesh.material.set_shader_parameter("drift",drift)
	$Flame/Fire.mesh.material.set_shader_parameter("candle_time",clock)
	materials.table.set_shader_parameter("candle_time",clock)
	$Flame/Halo.scale = Vector3.ONE * maxf(0.001,intensity)
	wax.set_shader_parameter("heat",intensity)

func _process(delta):
	if warming_up: return
	clock += delta
	if not render_classic: shadows.tick(dice,coins)
	# The pool loses heat before it starts to set. Relighting reverses the same curve.
	wax_heat = move_toward(wax_heat,0.0 if dark else 1.0,delta/COOL_SECONDS if dark else delta*1.5)
	melt = 0.1*wax_heat + 0.9*smoothstep(0.0,SET_SECONDS/COOL_SECONDS,wax_heat)
	wick_heat = move_toward(wick_heat,0.0 if dark else 1.0,delta/EMBER_SECONDS if dark else delta*3.0)
	if not render_classic: update_flame(delta)
	if travelling:
		update_travel(delta)
	elif state == "menu":
		orbit = wrapf(orbit+delta*0.1,0.1-PI,0.1+PI)
		update_menu_camera()
	if transition.active:
		if transition.advance(delta): finish_graphics_transition()
	elif render_classic:
		animate_classic(delta,candle_light,$Flame/ClassicFire,shadow_material,flame.position)

func classic_clock() -> float:
	return clock

func animate_classic(delta: float, light, sprite, projection, origin: Vector3):
	if light.visible: flicker_elapsed += delta
	while flicker_elapsed >= FLICKER_INTERVAL:
		flicker_elapsed -= FLICKER_INTERVAL
		light.position = origin + Vector3(light_offset(),light_offset(),light_offset())
	projection.set_shader_parameter("source_position",light.position)
	var t = classic_clock()
	sprite.texture = fire_frames[int(t*13)%25]
	light.light_energy = 3.8+0.12*sin(t*17)+0.07*sin(t*31)
	var toward = camera.position - origin
	toward.y = 0.0
	sprite.global_position = origin + toward.normalized()*0.1

# Touch also moves Godot's emulated mouse, which stays at the last tap.
# Keep press feedback, but only restore hover on real mouse input.
var touch_input := false
var touch_held := false
var browser_window = JavaScriptBridge.get_interface("window") if OS.has_feature("web") else null

func update_hover():
	if not is_inside_tree() or touch_input: return
	get_viewport().update_mouse_cursor_state()

# Handle gameplay shortcuts before a previously focused button can consume Enter or Space.
func shortcut(event: InputEventKey) -> bool:
	if state == "result" and not options.visible and not warming_up and not travelling:
		if event.pressed and not event.echo: throw_pressed()
		return true
	if warming_up or event.alt_pressed or event.ctrl_pressed or event.meta_pressed: return false
	var key = event.keycode
	if key not in [KEY_L,KEY_M,KEY_G] and event.physical_keycode in [KEY_L,KEY_M,KEY_G]:
		key = event.physical_keycode
	if key >= KEY_KP_1 and key <= KEY_KP_5:
		key = KEY_1 + (key - KEY_KP_1)
	var global_key = key in [KEY_L,KEY_M,KEY_G,KEY_F11]
	var game_key = key in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER] or (key >= KEY_1 and key <= KEY_5)
	if not global_key and (not game_key or options.visible or state == "menu"): return false
	if not event.pressed or event.echo: return true
	match key:
		KEY_M: toggle_music()
		KEY_F11:
			if show_fullscreen: options.fullscreen.toggle_from_key()
		KEY_L: choose_language("ru" if lang == "en" else "en")
		KEY_G:
			if not travelling: toggle_graphics()
		_:
			if travelling: return true
			if key == KEY_SPACE: bet()
			elif key in [KEY_ENTER,KEY_KP_ENTER]: throw_pressed()
			else: swap(key-KEY_1)
	return true

func bind_button(button: BaseButton):
	apply_pointer_mode(button)
	button.gui_input.connect(func(event):
		if not touch_input and event is InputEventMouseButton and not event.pressed:
			button.release_focus.call_deferred())

func apply_pointer_mode(button: BaseButton):
	if button is Button:
		GameText.set_hover(button,touch_input)
	elif button is TextureButton:
		button.texture_hover = null if touch_input else button.texture_pressed

# Clear Godot's cached pointer after GUI dispatch, including on the next screen.
func clear_touch_hover():
	if touch_held or not touch_input or not is_inside_tree(): return
	var viewport = get_viewport()
	var focused = viewport.gui_get_focus_owner()
	if focused is BaseButton: focused.release_focus()
	var leave = InputEventMouseMotion.new()
	leave.device = InputEvent.DEVICE_ID_EMULATION
	leave.position = Vector2(-1,-1)
	leave.global_position = leave.position
	viewport.push_input(leave,true)

func _input(event):
	if event is InputEventKey and shortcut(event):
		get_viewport().set_input_as_handled()
		return
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	if not touch and not (event is InputEventMouseMotion or event is InputEventMouseButton):
		return
	if not touch:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			touch = touch_input
		elif browser_window != null:
			touch = browser_window.diceTouch == true
	if touch and (event is InputEventScreenTouch or event is InputEventMouseButton):
		touch_held = event.pressed
		if not touch_held: clear_touch_hover.call_deferred()
	if touch == touch_input: return
	touch_input = touch
	if not is_instance_valid(ui): return
	if touch and controls.has("GraphicsButton"):
		controls.GraphicsButton.stop_preview()
	for button in ui.get_children() + options.get_children():
		if button is BaseButton: apply_pointer_mode(button)

# A full-size target remains available while the flame is out.
func flame_rect() -> Rect2:
	var base: Vector3
	var size: Vector2
	if classic:
		var sprite = $Flame/ClassicFire
		size = sprite.texture.get_size() * sprite.pixel_size * Vector2(sprite.scale.x,sprite.scale.y)
		base = sprite.global_position - Vector3.UP*size.y*0.5
	else:
		base = $Flame/Fire.global_position
		size = $Flame/Fire.mesh.size
		# Exclude the transparent sides of the quad, allowing for the leaning tip.
		size.x *= 0.58
	var right = camera.global_basis.x * size.x * 0.5
	var rect = Rect2(camera.unproject_position(base),Vector2.ZERO)
	for end in [base,base+Vector3.UP*size.y]:
		rect = rect.expand(camera.unproject_position(end-right))
		rect = rect.expand(camera.unproject_position(end+right))
	var scale_factor := 1.0
	if OS.has_feature("web"):
		var css_width = JavaScriptBridge.eval("document.getElementById('canvas').clientWidth")
		if css_width > 0: scale_factor = ui.size.x/css_width
	elif OS.has_feature("mobile"):
		scale_factor = DisplayServer.screen_get_dpi()/160.0
	var target = rect.size.max(Vector2.ONE*48.0*maxf(scale_factor,1.0))
	return Rect2(rect.get_center()-target*0.5,target).grow(0.5)

func _unhandled_input(event):
	if warming_up: return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if options.visible: options.dismiss()
		elif state != "menu": menu()
		elif not travelling: quit_game()
	if travelling: return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# Active buttons already consumed their clicks in the GUI.
		if state == "result":
			get_viewport().set_input_as_handled()
			throw_pressed()
		elif flame_rect().has_point(event.position):
			dark = not dark
			update_candle()

func recycle(body: RigidBody3D, pool: Array):
	pending_drops.erase(body)
	if body.is_inside_tree(): remove_child(body)
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.sleeping = false
	if body.center_of_mass_mode == RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM:
		body.center_of_mass = Vector3.ZERO
		body.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_AUTO
	pool.append(body)

func activate(body: RigidBody3D, mat: Material):
	body.get_node("Surface").material_override = mat
	body.get_node("Surface/Projection").visible = render_classic and not dark
	body.get_node("Contact").visible = not render_classic
	add_child(body)
	body.reset_physics_interpolation()
	shadows.invalidate()

func clear_bodies(list: Array):
	shadows.invalidate()
	# Jolt can leave an entire stack asleep when its supporting die disappears.
	if is_same(list,dice) and not dice.is_empty():
		for coin in coins:
			if coin.gravity_scale != 0.0 and coin.sleeping:
				coin.sleeping = false
	for b in list:
		if is_instance_valid(b): recycle(b,spare_dice if is_same(list,dice) else spare_coins)
	list.clear()

var fade_materials := {}
var fading_pieces := false

func set_piece_opacity(opacity: float):
	for mat in fade_materials.values():
		mat.set_shader_parameter("piece_opacity",opacity)
	for quad in contacts.values():
		quad.material.set_shader_parameter("piece_opacity",opacity)
	materials.table.set_shader_parameter("piece_opacity",opacity)
	wax.set_shader_parameter("piece_opacity",opacity)

func clear_exit_pieces():
	clear_bodies(dice)
	clear_bodies(coins)
	if fading_pieces:
		shadows.sync([],[],false)
		set_piece_opacity(1.0)
		fading_pieces = false

func menu():
	if state != "menu": begin_travel()
	generation += 1
	state = "menu"
	rolling_who = -1
	rolling_indices.clear()
	if travelling and not render_classic and not fading_pieces:
		# Reclaim coins that have not appeared yet before fading the visible ones.
		for coin in pending_drops.keys():
			coins.erase(coin)
			recycle(coin,spare_coins)
		for body in dice + coins:
			if not body.is_inside_tree(): continue
			var surface = body.get_node("Surface")
			surface.material_override = fade_materials[surface.material_override]
			fading_pieces = true
	if not fading_pieces: clear_exit_pieces()
	next_drop = clock
	refresh()
func new_game():
	if state == "menu": begin_travel()
	generation += 1
	money = [20,20]
	bets = [0,0]
	next_round()
func next_round():
	clear_exit_pieces()
	next_drop = clock
	hands = [[],[]]
	die_ids = [range(5),range(5,10)]
	selected.clear()
	state = "bet"
	refresh()
const SIDE_WALL = 4

func add_bounds():
	# The table is the floor. Keep even airborne dice inside the camera frame.
	var walls = StaticBody3D.new()
	walls.collision_layer = SIDE_WALL
	walls.collision_mask = 0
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

func build_die() -> RigidBody3D:
	var b = RigidBody3D.new()
	b.gravity_scale = GRAVITY_SCALE
	b.collision_mask = 3 | SIDE_WALL
	b.max_contacts_reported = 16
	b.contact_monitor = true
	b.mass = 0.01
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = 0.65
	b.physics_material_override.bounce = 0.22
	b.angular_damp = 1.6
	b.linear_damp = 0.15
	b.continuous_cd = true
	collision(b,dice_shape)
	visual(b,"dice")
	add_contact(b,0.5,1.03,true)
	return b

func make_die(pos: Vector3, slot: int = 0) -> RigidBody3D:
	var b = build_die() if spare_dice.is_empty() else spare_dice.pop_back()
	b.collision_mask = 3 | SIDE_WALL
	b.transform = Transform3D(Basis.IDENTITY,pos)
	b.set_meta("slot",slot)
	activate(b,classic_materials.dice if render_classic else dice_materials[slot])
	return b

func make_coin_shape() -> ConvexPolygonShape3D:
	# Flat faces give resting coins stable contact points in a pile.
	var shape = ConvexPolygonShape3D.new()
	var points = PackedVector3Array()
	for i in range(16):
		var angle = TAU*i/16
		# Bevel the rim so a nearly upright coin can roll onto a face.
		var radial = Vector3(cos(angle),0,sin(angle))
		# Offset the ridge slightly to avoid perfect balance at 90 degrees.
		points.append((radial*0.5+Vector3.UP*0.003)*COIN_SIZE)
		for y in [-0.05,0.05]:
			points.append((radial*0.48+Vector3.UP*y)*COIN_SIZE)
	shape.points = points
	shape.margin = 0.005
	return shape

class Coin extends RigidBody3D:
	const EDGE_TIME = 1.25
	var edge_time := 0.0

	func _integrate_forces(body: PhysicsDirectBodyState3D):
		# Give slow rocking coins extra time, but let a supported coin sleep eventually.
		if absf(body.transform.basis.y.y) < 0.25 and body.linear_velocity.length_squared() < 0.25:
			edge_time += body.step
		else:
			edge_time = 0.0
		var allow_sleep = edge_time == 0.0 or edge_time >= EDGE_TIME
		if can_sleep != allow_sleep: can_sleep = allow_sleep

func build_coin() -> RigidBody3D:
	var coin = Coin.new()
	coin.collision_mask |= SIDE_WALL
	coin.mass = 0.007
	coin.linear_damp = 1.2
	coin.angular_damp = 3.0
	coin.continuous_cd = true
	coin.physics_material_override = PhysicsMaterial.new()
	coin.physics_material_override.friction = 0.7
	coin.physics_material_override.bounce = 0.16
	collision(coin,coin_shape)
	visual(coin,"coin",Vector3.ONE*COIN_SIZE)
	add_contact(coin,COIN_SIZE*0.05,COIN_SIZE*0.76)
	return coin

func drop_coin(coin: Coin):
	coin.edge_time = 0.0
	coin.can_sleep = true
	coin.gravity_scale = GRAVITY_SCALE
	activate(coin,classic_materials.coin if render_classic else materials.coin)

func add_coin():
	var coin = build_coin() if spare_coins.is_empty() else spare_coins.pop_back()
	coin.position = Vector3(randf_range(-7,-5),4+coins.size()*0.22,randf_range(-3,-1))
	coin.rotation = Vector3(randf_range(-0.3,0.3),randf()*TAU,randf_range(-0.3,0.3))
	coin.gravity_scale = 0.0
	coins.append(coin)
	var delay = maxf(0,next_drop-clock)
	next_drop = clock+delay+0.12
	if delay > 0:
		# A cancelled bet can reuse the same body before this timer expires.
		var timer = get_tree().create_timer(delay,false)
		pending_drops[coin] = timer
		await timer.timeout
		if pending_drops.get(coin) != timer: return
		pending_drops.erase(coin)
	drop_coin(coin)

func pay(who: int, amount: int):
	money[who] -= amount
	bets[who] += amount
	for i in range(amount): add_coin()
func bet():
	if state == "bet" and money[0]>0 and bets[0]<10:
		pay(0,1)
		if not showing_menu and controls.has("Money0"):
			GameText.fit_caption(controls.Money0,GameText.count_text(money[0]),controls.Money0.size,12)
			GameText.fit_caption(controls.Bet0,GameText.count_text(bets[0]),controls.Bet0.size,12)
		if transition.active: transition.sync_hud()
func swap(i: int):
	if state != "swap": return
	var was_selected = i in selected
	if was_selected:
		selected.erase(i)
		money[0] += 1
		bets[0] -= 1
		if not coins.is_empty(): recycle(coins.pop_back(),spare_coins)
	elif money[0]>0:
		selected.append(i)
		pay(0,1)
	if not render_classic and was_selected != (i in selected) and not lifts.has(i):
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

# Wait for the entire throw to slow down, including dice still near the apex.
func can_release_walls() -> bool:
	for die in dice:
		if die.sleeping: continue
		if die.position.y > 1.8 or die.linear_velocity.length_squared() > 0.25 or die.angular_velocity.length_squared() > 1.0:
			return false
	return true

func release_walls():
	for die in dice:
		die.collision_mask &= ~SIDE_WALL
		# Jolt may already have put a die against a side wall to sleep.
		var p = die.position
		if p.x < -7.1 or p.x > 2.1 or p.z < -3.1 or p.z > 9.1:
			die.sleeping = false

const MAX_FACE_TILT = 30.0

func has_piece_support(die: RigidBody3D) -> bool:
	# A nearby piece can be separated by a small gap. Require a physics contact.
	for body in die.get_colliding_bodies():
		if body in coins or body in dice:
			return true
	return false

func face_is_clear(die: RigidBody3D) -> bool:
	var vertical = die.global_basis.transposed() * Vector3.UP
	var upright = maxf(absf(vertical.x),maxf(absf(vertical.y),absf(vertical.z)))
	return upright >= cos(deg_to_rad(MAX_FACE_TILT)) or has_piece_support(die)

# Only a free-standing edge needs help. Let gravity tip it without an impulse.
const MASS_SHIFT = 0.055
const SHIFT_SECONDS = 0.45

func balance_offset(basis: Basis) -> Vector3:
	# Favor the existing lean. Break ties in world space, independently of
	# face numbers, die order and the random stream used for future throws.
	var up = Vector3.DOWN
	for normal in DieFaces.NORMALS:
		var n = basis * normal
		if is_equal_approx(n.y,up.y):
			if n.x > up.x or (n.x == up.x and n.z > up.z):
				up = n
		elif n.y > up.y:
			up = n
	var offset = Vector3(-up.x,0,-up.z).normalized() * MASS_SHIFT
	return basis.transposed() * offset

func shift_balance(die: RigidBody3D):
	die.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	die.center_of_mass = balance_offset(die.global_basis)
	die.sleeping = false

func roll_settled() -> bool:
	return bodies_at_rest() and dice.all(face_is_clear)

func bodies_at_rest() -> bool:
	# A queued coin may still land on a sleeping die. Ignore only tiny
	# residual motion in the pile, which can persist after the last drop.
	for coin in coins:
		if coin.gravity_scale == 0.0 or not coin.can_sleep: return false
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
	var walls_active = true
	var still = 0.0
	while true:
		await get_tree().physics_frame
		if get_tree().paused: continue
		if token != generation: return
		if walls_active:
			if not can_release_walls(): continue
			release_walls()
			walls_active = false
			continue
		still = still+get_physics_process_delta_time() if bodies_at_rest() else 0.0
		if still < ROLL_REST_SECONDS: continue
		var shifted = []
		for die in dice:
			if not face_is_clear(die):
				shift_balance(die)
				shifted.append(die)
		if shifted.is_empty(): break
		await get_tree().create_timer(SHIFT_SECONDS,false,true).timeout
		if token != generation: return
		for die in shifted:
			die.center_of_mass = Vector3.ZERO
			die.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_AUTO
			die.sleeping = false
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
		await roll(0,[0,1,2,3,4],token)
		if token != generation: return
		await get_tree().create_timer(0.45,false).timeout
		if token != generation: return
		await roll(1,[0,1,2,3,4],token)
		if token != generation: return
		clear_bodies(dice)
		state = "swap"
		refresh()
	elif state == "swap":
		state = "rolling"
		await roll(0,selected.duplicate(),token)
		if token != generation: return
		selected.clear()
		var ai = Rules.ai_swap(hands[1],money[1])
		pay(1,ai.size())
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
	# Retain textures across screens.
	if not textures.has(file):
		textures[file] = load(A+file)
	return textures[file]
# Each screen keeps its controls. Only change visibility when switching screens.
var controls := {}
var menu_visible := true
var result_visible := false
var menu_controls := []
var play_controls := []
var result_controls := []
var lift_tweens := {}
var classic_faces := {}

func register_control(key: String, node: Control):
	controls[key] = node
	node.name = key
	ui.add_child(node)
	if node is BaseButton: bind_button(node)
	if key.begins_with("Menu"): menu_controls.append(node)
	elif key.begins_with("Result"): result_controls.append(node)
	elif key != "GraphicsButton": play_controls.append(node)

func picture(key: String, texture: Texture2D, p: Vector2, s: Vector2):
	if not controls.has(key): register_control(key,TextureRect.new())
	var t = controls[key]
	t.texture = texture
	if texture is AtlasTexture: t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.position = p
	t.size = s
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t
func image_button(key: String, file: String, p: Vector2, s: Vector2, action: Callable, locked: bool=false, hover: String="", lockfile: String=""):
	var t = texture_button(key,tex(file),p,s,action,locked)
	if key == "Exit": t.material = null if render_classic else preload("res://assets/hd_controls.tres")
	if hover != "":
		t.texture_pressed = tex(hover)
		apply_pointer_mode(t)
	if lockfile != "": t.texture_disabled = tex(lockfile)
	return t
func texture_button(key: String, texture: Texture2D, p: Vector2, s: Vector2, action: Callable, locked: bool):
	if not controls.has(key):
		var button = TextureButton.new()
		button.pressed.connect(action,CONNECT_DEFERRED)
		register_control(key,button)
	var t = controls[key]
	t.texture_normal = texture
	t.ignore_texture_size = true
	t.stretch_mode = TextureButton.STRETCH_SCALE
	t.position = p
	t.size = s
	t.disabled = locked
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE if locked and state == "result" else Control.MOUSE_FILTER_STOP
	return t
func text_label(key: String, value: String, p: Vector2, s: Vector2, counter := false):
	if not controls.has(key):
		var label = Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.clip_text = true
		label.add_theme_font_override("font",GameText.FONT)
		label.add_theme_color_override("font_color",Color.WHITE if counter else GameText.INK)
		if counter:
			label.add_theme_color_override("font_outline_color",GameText.INK)
		register_control(key,label)
	var t = controls[key]
	var area = (p+s).round()-p.round()
	GameText.fit_caption(t,value,area,12 if counter else (3 if key == "ResultTitle" else 6))
	if counter: t.add_theme_constant_override("outline_size",maxi(1,roundi(area.y*0.05)))
	t.position = p.round()
	t.size = area
	return t

func menu_button(index: int,p: Vector2,s: Vector2,action: Callable):
	var key = "Menu"+str(index)
	if not controls.has(key):
		var button = Button.new()
		GameText.style_button(button)
		button.pressed.connect(action,CONNECT_DEFERRED)
		register_control(key,button)
	var b = controls[key]
	GameText.fit_caption(b,GameText.MENU[lang][index],s,4,GameText.menu_size(GameText.MENU,s),GameText.MENU["en" if lang == "ru" else "ru"][index])
	b.position = p
	b.size = s

# Horizontal centers of the five openings in the 256 x 64 frame.
const SLOT_X = [28.6, 78.5, 128.3, 178.2, 227.9]

const CLASSIC_CENTERS = [
	Vector2(118,30), Vector2(119.5,82), Vector2(204.5,211.5),
	Vector2(52,212), Vector2(124,210.5), Vector2(122,148)
]

func classic_face(value: int, marked: bool) -> AtlasTexture:
	var key = value + (6 if marked else 0)
	if classic_faces.has(key): return classic_faces[key]
	var face = AtlasTexture.new()
	classic_faces[key] = face
	face.atlas = tex("cube_texture_lock_1.png" if marked else "cube_texture_1.png")
	var crop = Vector2(72,54)
	face.region = Rect2(CLASSIC_CENTERS[value-1]-crop*0.5,crop)
	return face

func hand_button(value: int, who: int, index: int, panel: Rect2, locked: bool, marked: bool):
	var center = panel.position + panel.size * Vector2(SLOT_X[index]/256.0,0.5)
	var size = Vector2.ONE * (roundf(panel.size.y*0.75) + 2.0)
	var face = die_faces.faces[die_ids[who][index]*6+value-1]
	if render_classic:
		face = classic_face(value,marked)
	var button = texture_button("Hand%dSlot%d" % [who,index],face,center-size*0.5,size,swap.bind(index),locked)
	button.material = hand_material if render_classic else die_faces.icons
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if lift_tweens.has(button):
		lift_tweens[button].kill()
		lift_tweens.erase(button)
	if button.has_node("RaisedFace"):
		button.get_node("RaisedFace").hide()
		button.get_node("CastShadow").hide()
		button.self_modulate.a = 1.0
	if not render_classic and not locked and (marked or index in lifts):
		raised_face(button,index,marked)
	return button

func raised_face(button: TextureButton, index: int, marked: bool):
	var target = float(marked)
	var start = lifts.get(index,target)
	if start == target:
		lifts.erase(index)
		if not marked: return
	# Move only the artwork. The original button keeps its hit rectangle.
	button.self_modulate.a = 0.0
	var side = button.size.x
	if not button.has_node("RaisedFace"):
		var panel = Panel.new()
		panel.name = "CastShadow"
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.z_index = 1
		var box = StyleBoxFlat.new()
		box.bg_color = Color(0.03,0.015,0.006,0.48)
		box.shadow_color = Color(0,0,0,0.6)
		panel.add_theme_stylebox_override("panel",box)
		button.add_child(panel)
		var art = TextureRect.new()
		art.name = "RaisedFace"
		art.material = die_faces.icons
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.z_index = 2
		button.add_child(art)
	var shadow = button.get_node("CastShadow")
	shadow.show()
	shadow.size = button.size*0.94
	shadow.position = button.size*0.03
	var style = shadow.get_theme_stylebox("panel")
	style.set_corner_radius_all(roundi(side*0.16))
	style.shadow_size = maxi(2,roundi(side*0.12))
	style.shadow_offset = Vector2(0.035,0.055)*side
	var face = button.get_node("RaisedFace")
	face.show()
	face.texture = button.texture_normal
	face.size = button.size
	face.pivot_offset = button.size*0.5
	var update = func(amount: float):
		shadow.modulate.a = amount
		face.scale = Vector2.ONE*(1.0+0.115*amount)
		face.position = Vector2.UP*side*0.245*amount
	update.call(start)
	if start == target: return
	# Preserve progress when another bet updates the UI mid-animation.
	var tween = button.create_tween()
	lift_tweens[button] = tween
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(func(amount):
		lifts[index] = amount
		update.call(amount),start,target,0.135*absf(target-start))
	tween.tween_callback(func():
		lift_tweens.erase(button)
		lifts.erase(index)
		if not marked:
			button.self_modulate.a = 1.0
			face.hide()
			shadow.hide())

func toggle_graphics():
	if travelling or warming_up: return
	classic = not classic
	save_settings()
	if not transition.active:
		transition.begin(render_classic)
		if render_classic: apply_style(false)
	refresh()
	transition.sync_view(0.0)

func finish_graphics_transition():
	transition.stop()
	if classic:
		var elapsed = flicker_elapsed
		apply_style(true)
		flicker_elapsed = elapsed
		candle_light.position = transition.light.position
		animate_classic(0.0,candle_light,$Flame/ClassicFire,shadow_material,flame.position)
	refresh()

func toolbar(width: float, side: float):
	var size = Vector2.ONE*side
	if not controls.has("GraphicsButton"):
		var graphics = preload("res://scripts/graphics_button.gd").new()
		register_control("GraphicsButton",graphics)
		graphics.setup(self)
	var button = controls.GraphicsButton
	button.position = Vector2(width-side,side)
	button.size = size
	button.layout(classic)
	var last = Vector2(width-side,0)
	if showing_menu:
		image_button("MenuSettings","button_music_on_1.png",last,size,options.open,false,"button_music_active_1.png")
	else:
		image_button("Exit","button_exit_1.png",last,size,menu,false,"button_exit_active_1.png")

func layout_table(view: Vector2):
	var aspect = view.x/view.y
	table_focus = Vector3(0,0,4)
	table_offset = Vector3(18,12,8)-table_focus
	# Keep room on the right for the wax rim through 4:3 and tablet widths.
	if aspect >= 1.5: return

	# Look slightly farther down the table, keeping the same vertical FOV.
	var target = Vector3(-2.5,1,3)
	var back = Vector3(1,1.05,0).normalized()
	# Allow for perspective at the nearest top corner of the dice enclosure.
	var near_depth = (Vector3(3,6,3)-target).dot(back)
	var distance = near_depth + 7.15/(aspect*tan(deg_to_rad(camera.fov*0.5)))
	# Blend through near-square sizes so resizing never snaps the view.
	var wide = smoothstep(1.0,1.5,aspect)
	var eye = (target+back*distance).lerp(table_focus+table_offset,wide)
	table_focus = target.lerp(table_focus,wide)
	table_offset = eye-table_focus

func refresh():
	refresh_layout()
	if transition.active: transition.sync_hud()

func refresh_layout():
	if not is_instance_valid(ui): return
	if not travelling:
		travel = 0.0 if state == "menu" else 1.0
	layout_table(get_viewport().get_visible_rect().size)
	position_camera()
	if travelling and (travel < 0.5) != (state == "menu"):
		return
	showing_menu = state == "menu"
	if state != "swap" or render_classic: lifts.clear()
	if showing_menu != menu_visible:
		menu_visible = showing_menu
		for item in menu_controls: item.visible = showing_menu
		for item in play_controls: item.visible = not showing_menu
	if result_visible != (state == "result"):
		result_visible = state == "result"
		for item in result_controls: item.visible = result_visible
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
		var box = tex("box_texture_1.png") if render_classic else preload("res://assets/box_texture_hd.tres")
		var backing = picture("backing"+str(who),box,panel.position,panel.size)
		backing.material = null if render_classic else die_faces.backing
		for i in 5:
			var value = hands[who][i] if i < hands[who].size() else 0
			var marked = who==0 and i in selected and state=="swap"
			var slot = hand_button(maxi(1,value),who,i,panel,who!=0 or state!="swap",marked)
			slot.visible = value > 0 and not (who == rolling_who and i in rolling_indices)
		var frame = picture("frame"+str(who),tex("frame_texture_1.png"),panel.position,panel.size)
		frame.material = null if render_classic else die_faces.frame
		var balance_icon = picture("balance_icon"+str(who),tex("coin_texture_1.png") if render_classic else die_faces.coin,Vector2(440*k,y+8*k),Vector2(32,32)*k)
		var bet_icon = picture("bet_icon"+str(who),tex("rate.png") if render_classic else die_faces.pile,Vector2(436*k,y+46*k),Vector2(40,40)*k)
		if render_classic:
			for icon in [balance_icon,bet_icon]:
				icon.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
				icon.material = null
		else:
			balance_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			bet_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			balance_icon.material = die_faces.coin_light
			bet_icon.material = die_faces.pile_light
		text_label("Money"+str(who),GameText.count_text(money[who]),Vector2(474*k,y+11.5*k),Vector2(58,25)*k,true)
		text_label("Bet"+str(who),GameText.count_text(bets[who]),Vector2(474*k,y+53.5*k),Vector2(58,25)*k,true)
	var rate_pos = v-Vector2(224,96)*actions
	if stacked: rate_pos = v-Vector2(112,224)*actions
	image_button("Rate","button_rate_1.png",rate_pos,Vector2(96,96)*actions,bet,state!="bet","button_rate_active_1.png","button_rate_lock_1.png")
	image_button("Throw","button_throw_1.png",v-Vector2(128,128)*actions,Vector2(128,128)*actions,throw_pressed,state not in ["bet","swap"],"button_throw_active_1.png","button_throw_lock_1.png")
	if state == "result":
		# Fit the result either between the two hands or inside the side controls.
		var top = side*2
		var bottom = (224 if stacked else 128)*actions
		var vertical = (v.y-2*maxf(top,bottom))/3.0
		var inset = (v.x-2*maxf(side,128*actions))/4.0
		var s = Vector2(4,3)*minf(minf(v.x/4.0,(v.y-256*actions)/3.0),maxf(vertical,inset))
		var p = (v-s)/2
		var scroll = image_button("ResultScroll","final_texture_1.png" if render_classic else "final_texture_hd.png",p,s,throw_pressed)
		scroll.material = null if render_classic else die_faces.backing
		text_label("ResultTitle",GameText.RESULTS[lang][result_index],p+Vector2(s.x*0.19,s.y*0.24),Vector2(s.x*0.62,s.y*0.16))
		text_label("ResultFirst",GameText.COMBOS[lang][result_combos[0]],p+Vector2(s.x*0.2,s.y*0.41),Vector2(s.x*0.6,s.y*0.065))
		text_label("ResultVs","vs",p+Vector2(s.x*0.4,s.y*0.48),Vector2(s.x*0.2,s.y*0.055))
		text_label("ResultSecond",GameText.COMBOS[lang][result_combos[1]],p+Vector2(s.x*0.2,s.y*0.54),Vector2(s.x*0.6,s.y*0.065))
		if money[0]==0 or money[1]==0:
			var index = 0 if money[0]==0 else 1
			for j in range(2):
				text_label("ResultExtra"+str(j),GameText.EXTRA[lang][index][j],p+Vector2(s.x*0.2,s.y*(0.64+j*0.065)),Vector2(s.x*0.6,s.y*0.065)).show()
		elif controls.has("ResultExtra0"):
			controls.ResultExtra0.hide()
			controls.ResultExtra1.hide()
