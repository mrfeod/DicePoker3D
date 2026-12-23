extends Node3D
const FullscreenButton = preload("res://scripts/fullscreen_button.gd")
const GameText = preload("res://scripts/game_text.gd")
const Rules = preload("res://scripts/rules.gd")
const A = "res://assets/"
@onready var show_fullscreen := FullscreenButton.available()
var camera: Camera3D
var flame: Node3D
var candle_light: OmniLight3D
@onready var hd_flame_position: Vector3 = $Flame.position
@onready var wax: ShaderMaterial = $Candle/MeshInstance3D.material_override
@onready var flame_energy: float = $CandleLight.light_energy
@onready var shadows = preload("res://scripts/piece_shadows.gd").new()
var clock := 0.0
enum State { MENU, BET, ROLLING, SWAP, RESULT }
const CLASSIC_FLAME_POSITION := Vector3(5.0,4.35,-0.5)
const MAX_BET = 10
const HUMAN = 0
const CPU = 1
const Player = preload("res://scripts/player.gd")
var players: Array[Player] = [Player.new(HUMAN), Player.new(CPU)]
var state: State = State.MENU
var selected: Array = []
var ui: Control
var music: AudioStreamPlayer
@onready var music_volume: float = $Music.volume_linear
var music_enabled := true
var options = preload("res://scripts/options.gd").new()
var web_audio
var render_suspended := false
const BACKGROUND_FPS := 30
var _restore_render_loop := false
var _foreground_fps := 0
var _page_hidden := false
var _app_paused := false
var _desktop_window: Window
var visibility_changed_web
var audio_changed
var quitting = false
var generation = 0
@export var classic_environment: Environment
# The selection changes immediately; the main renderer stays HD during a mix.
var classic := false
var render_classic := false
var transition = preload("res://scripts/graphics_transition.gd").new()
var textures := {}
var warming_up := false
var lang = "ru" if OS.get_locale_language() == "ru" else "en"
var result_index = 0
var result_combos = [0,0]
var rolling_who = -1
var rolling_indices: Array = []
const DieFaces = preload("res://scripts/die_faces.gd")
var die_faces = DieFaces.new()
var hand_material = ShaderMaterial.new()
var config = ConfigFile.new()

var art = preload("res://scripts/table_materials.gd").new()
var physics = preload("res://scripts/table_physics.gd").new(self)
var view = preload("res://scripts/table_camera.gd").new(self)
var candle = preload("res://scripts/candle.gd").new(self)
var hud = preload("res://scripts/game_ui.gd").new(self)

func _ready() -> void:
	if not OS.has_feature("mobile") and DisplayServer.get_name() != "headless":
		var hook = preload("res://assets/hook.png")
		for shape in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND]:
			Input.set_custom_mouse_cursor(hook, shape, Vector2(1, 5))
	hand_material.shader = preload("res://scripts/hand_face.gdshader")
	get_window().title = ProjectSettings.get_setting("application/config/name")
	camera = $Camera3D
	flame = $Flame
	ui = $Interface/Control
	music = $Music
	art.setup(self)
	physics.setup()
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(quit_game)
	config.load("user://settings.cfg")
	lang = str(config.get_value("game","language",lang))
	if lang not in ["ru","en"]: lang = "en"
	music_enabled = config.get_value("game","music",true)
	if OS.has_feature("web"):
		# Stream the long Ogg instead of allocating full-length PCM buffers on first input.
		music.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		visibility_changed_web = JavaScriptBridge.create_callback(on_web_visibility)
		browser_window.addEventListener("dicevisibility",visibility_changed_web)
		_page_hidden = browser_window.document.hidden
		web_audio = JavaScriptBridge.get_interface("diceAudio")
		if web_audio != null:
			audio_changed = JavaScriptBridge.create_callback(on_audio_changed)
			web_audio.addEventListener("statechange",audio_changed)
	if not OS.has_feature("web") and not OS.has_feature("mobile") and DisplayServer.get_name() != "headless":
		_desktop_window = get_window()
	$Interface.add_child(options)
	options.setup(self)
	sync_music()
	set_classic(true)
	transition.setup(self)
	if not config.get_value("game","classic",false): set_classic(false)
	physics.populate_pool()
	get_viewport().size_changed.connect(refresh)
	get_viewport().size_changed.connect(update_hover,CONNECT_DEFERRED)
	refresh()
	_update_rendering()
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_args().has("--script"):
		$Startup.prepare(self)

func quit_game() -> void:
	if quitting or OS.has_feature("web"):
		return
	quitting = true
	music.stop()
	music.stream = null
	# Let the audio mixer retire the last playback before engine shutdown.
	await get_tree().create_timer(0.1, true, false, true).timeout
	get_tree().quit()

func save_settings() -> void:
	config.set_value("game","language",lang)
	config.set_value("game","music",music_enabled)
	config.set_value("game","classic",classic)
	config.save("user://settings.cfg")

func _exit_tree() -> void:
	if render_suspended: _restore_rendering()
	if not OS.has_feature("mobile") and DisplayServer.get_name() != "headless":
		for shape in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND]:
			Input.set_custom_mouse_cursor(null, shape)
	if music: music.stop()
	physics.dispose()
	if visibility_changed_web != null:
		browser_window.removeEventListener("dicevisibility",visibility_changed_web)
	if web_audio != null:
		web_audio.removeEventListener("statechange",audio_changed)

func on_web_visibility(args) -> void:
	_page_hidden = args[0].detail
	_update_rendering()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_RESUMED:
		_app_paused = what == NOTIFICATION_APPLICATION_PAUSED
		if is_node_ready(): _update_rendering()

# Keep simulation and timers running whenever the OS still delivers ticks.
# The startup coroutine waits for post-draw signals and resumes on the first draw.
func _restore_rendering() -> void:
	if _restore_render_loop: RenderingServer.set_render_loop_enabled(true)
	_restore_render_loop = false
	Engine.max_fps = _foreground_fps

func _update_rendering() -> void:
	var hidden := _page_hidden or _app_paused or (_desktop_window != null and _desktop_window.mode == Window.MODE_MINIMIZED)
	if hidden == render_suspended: return
	render_suspended = hidden
	if hidden:
		_foreground_fps = Engine.max_fps
		if _foreground_fps == 0 or _foreground_fps > BACKGROUND_FPS:
			Engine.max_fps = BACKGROUND_FPS
		_restore_render_loop = RenderingServer.is_render_loop_enabled()
		if _restore_render_loop: RenderingServer.set_render_loop_enabled(false)
		return
	_restore_rendering()
	if warming_up: return
	if render_classic:
		candle.animate_classic(0.0,candle_light,candle.classic_fire,art.shadow_material,flame.position)
	else:
		candle.update_flame(0.0,true)
		shadows.rebuild = true
		shadows.sync(physics.dice, physics.coins, true)
	if transition.active:
		transition.sync_view(0.0)
		transition.sync_hud()
	refresh()
	update_hover.call_deferred()

func on_audio_changed(_args) -> void:
	sync_music.call_deferred()

func choose_language(code: String) -> void:
	lang = code
	save_settings()
	refresh()
	options.layout()

func sync_music() -> void:
	# Only start the stream once Web Audio can actually play it.
	# Keep a running decoder and the current loop position when muted.
	music.volume_linear = music_volume if music_enabled else 0.0
	if music_enabled and not music.playing and (web_audio == null or web_audio.state == "running"):
		music.play()
	options.music.set_pressed_no_signal(music_enabled)

func toggle_music() -> void:
	# A press that unlocks sound must not immediately mute it again.
	var unlock = web_audio != null and JavaScriptBridge.eval("window.diceAudioBlocked === true")
	music_enabled = unlock or not music_enabled
	sync_music()
	save_settings()

func set_classic(enabled: bool) -> void:
	if transition.active: transition.stop()
	classic = enabled
	apply_style(enabled)

func apply_style(enabled: bool) -> void:
	render_classic = enabled
	if render_classic and view.travelling:
		view.update_travel(view.travel_duration)

	var style = art.classic_materials if render_classic else art.materials
	$Table/MeshInstance3D.material_override = style.table
	$Candle/MeshInstance3D.mesh = preload("res://models/candle.obj") if render_classic else preload("res://models/candle_modern.obj")
	$Candle/MeshInstance3D.material_override = style.candle
	for body in physics.dice + physics.coins:
		if not body.is_inside_tree(): continue
		body.surface.material_override = art.piece_material(body.slot)
		body.contact.visible = not render_classic
	camera.environment = classic_environment if render_classic else null
	$Interface/Vignette.visible = not render_classic
	$WindowLight.visible = not render_classic
	flame.position = CLASSIC_FLAME_POSITION if render_classic else hd_flame_position
	candle_light = $ClassicLight if render_classic else $CandleLight
	candle_light.position = flame.position
	candle.update_candle()
	shadows.sync(physics.dice,physics.coins,not render_classic)

func _process(delta: float) -> void:
	if _desktop_window: _update_rendering()
	if warming_up: return
	clock += delta
	candle.tick(delta)
	if not render_classic and not render_suspended: shadows.tick(physics.dice,physics.coins)
	if view.travelling:
		view.update_travel(delta)
	elif state == State.MENU:
		view.orbit = wrapf(view.orbit+delta*0.1,0.1-PI,0.1+PI)
		view.update_menu_camera()
	if transition.active:
		if transition.advance(delta): finish_graphics_transition()
	elif render_classic and not render_suspended:
		candle.animate_classic(delta,candle_light,candle.classic_fire,art.shadow_material,flame.position)

func classic_clock() -> float:
	return clock

# Touch also moves Godot's emulated mouse, which stays at the last tap.
# Keep press feedback, but only restore hover on real mouse input.
var touch_input := false
var touch_held := false
var browser_window = JavaScriptBridge.get_interface("window") if OS.has_feature("web") else null

func update_hover() -> void:
	if not is_inside_tree() or touch_input: return
	get_viewport().update_mouse_cursor_state()

# Handle gameplay shortcuts before a previously focused button can consume Enter or Space.

func shortcut(event: InputEventKey) -> bool:
	if state == State.RESULT and not options.visible and not warming_up and not view.travelling:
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
	if not global_key and (not game_key or options.visible or state == State.MENU): return false
	if not event.pressed or event.echo: return true
	match key:
		KEY_M: toggle_music()
		KEY_F11:
			if show_fullscreen: options.fullscreen.toggle_from_key()
		KEY_L: choose_language("ru" if lang == "en" else "en")
		KEY_G:
			if not view.travelling: toggle_graphics()
		_:
			if view.travelling: return true
			if key == KEY_SPACE: bet()
			elif key in [KEY_ENTER,KEY_KP_ENTER]: throw_pressed()
			else: swap(key-KEY_1)
	return true

func bind_button(button: BaseButton) -> void:
	apply_pointer_mode(button)
	button.gui_input.connect(func(event):
		if not touch_input and event is InputEventMouseButton and not event.pressed:
			button.release_focus.call_deferred())

func apply_pointer_mode(button: BaseButton) -> void:
	if button is Button:
		GameText.set_hover(button,touch_input)
	elif button is TextureButton:
		button.texture_hover = null if touch_input else button.texture_pressed

# Clear Godot's cached pointer after GUI dispatch, including on the next screen.

func clear_touch_hover() -> void:
	if touch_held or not touch_input or not is_inside_tree(): return
	var viewport = get_viewport()
	var focused = viewport.gui_get_focus_owner()
	if focused is BaseButton: focused.release_focus()
	var leave = InputEventMouseMotion.new()
	leave.device = InputEvent.DEVICE_ID_EMULATION
	leave.position = Vector2(-1,-1)
	leave.global_position = leave.position
	viewport.push_input(leave,true)

func _input(event: InputEvent) -> void:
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
	if touch and hud.graphics_button:
		hud.graphics_button.stop_preview()
	for button in ui.get_children() + options.get_children():
		if button is BaseButton: apply_pointer_mode(button)

func _unhandled_input(event: InputEvent) -> void:
	if warming_up: return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if options.visible: options.dismiss()
		elif state != State.MENU: menu()
		elif not view.travelling: quit_game()
	if view.travelling: return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# Active buttons already consumed their clicks in the GUI.
		if state == State.RESULT:
			get_viewport().set_input_as_handled()
			throw_pressed()
		elif candle.flame_rect().has_point(event.position):
			candle.dark = not candle.dark
			candle.update_candle()

var fading_pieces := false

func clear_exit_pieces() -> void:
	physics.clear_bodies(physics.dice)
	physics.clear_bodies(physics.coins)
	if fading_pieces:
		shadows.sync([],[],false)
		art.set_piece_opacity(1.0)
		fading_pieces = false

func menu() -> void:
	if state != State.MENU: view.begin_travel()
	generation += 1
	state = State.MENU
	rolling_who = -1
	rolling_indices.clear()
	if view.travelling and not render_classic and not fading_pieces:
		# Reclaim coins that have not appeared yet before fading the visible ones.
		for coin in physics.pending_drops.keys():
			physics.coins.erase(coin)
			physics.recycle(coin,physics.spare_coins)
		for body in physics.dice + physics.coins:
			if not body.is_inside_tree(): continue
			var surface = body.surface
			surface.material_override = art.fade_materials[surface.material_override]
			fading_pieces = true
	if not fading_pieces: clear_exit_pieces()
	physics.next_drop = clock
	refresh()

func new_game() -> void:
	if state == State.MENU: view.begin_travel()
	generation += 1
	for player in players: player.reset_match()
	next_round()

func next_round() -> void:
	clear_exit_pieces()
	physics.next_drop = clock
	for player in players: player.reset_hand()
	selected.clear()
	state = State.BET
	refresh()

func pay(who: int, amount: int) -> void:
	players[who].money -= amount
	players[who].bet += amount
	for i in range(amount): physics.add_coin()

func bet() -> void:
	if state == State.BET and players[HUMAN].money>0 and players[HUMAN].bet < MAX_BET:
		pay(HUMAN,1)
		hud.update_counters(HUMAN)
		if transition.active: transition.sync_hud()

func swap(i: int) -> void:
	if state != State.SWAP: return
	var was_selected = i in selected
	if was_selected:
		selected.erase(i)
		players[HUMAN].money += 1
		players[HUMAN].bet -= 1
		if not physics.coins.is_empty(): physics.recycle(physics.coins.pop_back(),physics.spare_coins)
	elif players[HUMAN].money>0:
		selected.append(i)
		pay(HUMAN,1)
	if not render_classic and was_selected != (i in selected) and not hud.lifts.has(i):
		hud.lifts[i] = float(was_selected)
	refresh()

func throw_pressed() -> void:
	var token = generation
	if state == State.BET:
		state = State.ROLLING
		pay(CPU,mini(players[CPU].money,players[HUMAN].bet))
		await physics.roll(HUMAN,range(Player.HAND_SIZE),token)
		if token != generation: return
		await get_tree().create_timer(0.45,false).timeout
		if token != generation: return
		await physics.roll(CPU,range(Player.HAND_SIZE),token)
		if token != generation: return
		physics.clear_bodies(physics.dice)
		state = State.SWAP
		refresh()
	elif state == State.SWAP:
		state = State.ROLLING
		await physics.roll(HUMAN,selected.duplicate(),token)
		if token != generation: return
		selected.clear()
		var ai = Rules.ai_swap(players[CPU].hand,players[CPU].money)
		pay(CPU,ai.size())
		await physics.roll(CPU,ai,token)
		if token != generation: return
		finish()
	elif state == State.RESULT:
		if players[HUMAN].money==0 or players[CPU].money==0: menu()
		else: next_round()

func finish() -> void:
	var a = Rules.score(players[HUMAN].hand)
	var b = Rules.score(players[CPU].hand)
	var winner = -1
	if a.x>b.x or (a.x==b.x and a.y>b.y): winner = HUMAN
	elif b.x>a.x or (a.x==b.x and b.y>a.y): winner = CPU
	if winner == -1:
		players[HUMAN].money+=players[HUMAN].bet
		players[CPU].money+=players[CPU].bet
	else: players[winner].money+=players[HUMAN].bet+players[CPU].bet
	for player in players: player.bet = 0
	physics.clear_bodies(physics.coins)
	physics.next_drop = clock
	result_index = 0 if winner==-1 else (1 if winner==HUMAN else 2)
	result_combos = [a.x,b.x]
	state = State.RESULT
	refresh()

func tex(file: String) -> Texture2D:
	# Retain textures across screens.
	if not textures.has(file):
		var texture: Texture2D = load(A+file)
		match file:
			"rate.png": texture = hud.Sprites.padded(texture, Vector2i(0,24), 128)
			"final_texture_1.png": texture = hud.Sprites.padded(texture, Vector2i(24,4), 512)
			"final_texture_hd.png": texture = hud.Sprites.padded(texture, Vector2i(16,0), 1254)
		textures[file] = texture
	return textures[file]

func toggle_graphics() -> void:
	if view.travelling or warming_up: return
	classic = not classic
	save_settings()
	if not transition.active:
		transition.begin(render_classic)
		if render_classic: apply_style(false)
	refresh()
	transition.sync_view(0.0)

func finish_graphics_transition() -> void:
	transition.stop()
	if classic:
		var elapsed = candle.flicker_elapsed
		apply_style(true)
		candle.flicker_elapsed = elapsed
		candle_light.position = transition.light.position
		candle.animate_classic(0.0,candle_light,candle.classic_fire,art.shadow_material,flame.position)
	refresh()

func refresh() -> void:
	hud.refresh_layout()
	if transition.active: transition.sync_hud()
