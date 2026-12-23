extends RefCounted

var game
var halo: Node3D
var hd_fire: MeshInstance3D
var classic_fire: Sprite3D

func _init(owner_game):
	game = owner_game

const CLASSIC_FPS := 13.0
const FLICKER_INTERVAL := 3.0 / CLASSIC_FPS
const EXTINGUISH_SECONDS := 0.24
const IGNITE_SECONDS := 0.36
const MIN_TAP_SIZE := 48.0
var flicker_elapsed := 0.0
var flicker_rng = RandomNumberGenerator.new()
var dark := false
var flame_level := 1.0
var melt := 1.0
var wax_heat := 1.0
var wick_heat := 1.0
const EMBER_SECONDS = 2.2
const COOL_SECONDS = 16.0
const SET_SECONDS = 5.0
var fire_frames = preload("res://scripts/sprites.gd").fire_frames()

func update_candle() -> void:
	if not classic_fire:
		halo = game.get_node("Flame/Halo")
		hd_fire = game.get_node("Flame/Fire")
		classic_fire = game.get_node("Flame/ClassicFire")
	classic_fire.visible = game.render_classic
	hd_fire.visible = not game.render_classic
	halo.visible = not game.render_classic
	if game.render_classic:
		flame_level = 0.0 if dark else 1.0
		game.flame.visible = not dark
		classic_fire.texture = fire_frames[int(game.clock*CLASSIC_FPS)%fire_frames.size()]
		flicker_elapsed = 0.0
		game.get_node("CandleLight").visible = false
	else:
		update_flame(0.0,true)
	if game.render_classic:
		game.art.set_classic_light(game.candle_light.position,not dark)
		game.art.set_contact_level(flame_level)
	game.get_node("ClassicLight").visible = not dark and game.render_classic
	if game.render_classic: game.art.shadow_material.set_shader_parameter("source_position",game.candle_light.position)
	game.get_node("Candle/MeshInstance3D/Projection").visible = game.render_classic and not dark
	for body in game.physics.dice + game.physics.coins:
		body.projection.visible = game.render_classic and not dark

# Match the original light jitter without consuming random numbers for rolls.

func light_offset() -> float:
	var sign_value = 1 if flicker_rng.randi_range(0,1) else -1
	return sign_value * flicker_rng.randi_range(0,9) / 5000.0

# All HD receivers share the moving source. Update the fading and cooling
# uniforms only while their corresponding values change.
var hd_flame := Vector4.ZERO
var last_ember := -1.0
var last_melt := -1.0

func update_flame(delta: float, force := false) -> void:
	flame_level = move_toward(flame_level,0.0 if dark else 1.0,delta/(EXTINGUISH_SECONDS if dark else IGNITE_SECONDS))
	if game.render_suspended and not force: return
	var level := smoothstep(0.0,1.0,flame_level)
	if force or wick_heat != last_ember:
		last_ember = wick_heat
		game.wax.set_shader_parameter("ember",wick_heat)
	if force or melt != last_melt:
		last_melt = melt
		game.wax.set_shader_parameter("melt",melt)
	var active := level > 0.0
	if not force and not active and hd_flame.w == 0.0: return
	if force or level != hd_flame.w:
		game.art.set_contact_level(level)
		game.die_faces.set_light(level)
		hd_fire.mesh.material.set_shader_parameter("level",level)
	if force or active != (hd_flame.w > 0.0):
		game.shadows.set_fire(active)
		game.flame.visible = active
		game.candle_light.visible = active
	var intensity := level * (1.0 + 0.018*sin(game.clock*8.5) + 0.007*sin(game.clock*15.5))
	game.candle_light.light_energy = game.flame_energy*intensity
	# The center of the flame moves less than its tip, along the same curve.
	var wind = Vector2(sin(game.clock*3.2)+0.25*sin(game.clock*6.7)+0.08*sin(game.clock*10.1),cos(game.clock*3.7))
	var drift = wind*0.095*level
	game.candle_light.position = game.flame.position + Vector3(drift.x,0.0,drift.y)*0.08
	var pos = game.candle_light.position
	hd_flame = Vector4(pos.x,pos.y,pos.z,level)
	RenderingServer.global_shader_parameter_set("hd_flame",hd_flame)
	hd_fire.mesh.material.set_shader_parameter("drift",drift)
	RenderingServer.global_shader_parameter_set("candle_time",game.clock)
	halo.scale = Vector3.ONE * maxf(0.001,intensity)
	game.wax.set_shader_parameter("heat",intensity)

var last_camera: Vector3
var last_origin: Vector3
var last_sprite: Sprite3D

func animate_classic(delta: float, light: OmniLight3D, sprite: Sprite3D, projection: ShaderMaterial, origin: Vector3) -> void:
	position_sprite(sprite, origin)
	if not light.visible:
		game.art.set_classic_light(light.position,false)
		return
	flicker_elapsed += delta
	var moved = flicker_elapsed >= FLICKER_INTERVAL
	while flicker_elapsed >= FLICKER_INTERVAL:
		flicker_elapsed -= FLICKER_INTERVAL
		light.position = origin + Vector3(light_offset(),light_offset(),light_offset())
	if moved or delta == 0.0:
		projection.set_shader_parameter("source_position",light.position)
		game.art.set_classic_light(light.position,true)
	var t = game.classic_clock()
	var frame = fire_frames[int(t*CLASSIC_FPS)%fire_frames.size()]
	if sprite.texture != frame: sprite.texture = frame

func position_sprite(sprite: Sprite3D, origin: Vector3) -> void:
	if game.camera.position == last_camera and origin == last_origin and last_sprite == sprite:
		return
	last_camera = game.camera.position
	last_origin = origin
	last_sprite = sprite
	var toward = last_camera - origin
	toward.y = 0.0
	# Premium positions the menu sprite just in front of the wick.
	var offset := Vector3.ZERO
	if game.view.showing_menu:
		offset = Vector3(-0.06,0,-0.03) + toward.normalized()*0.1
	sprite.global_position = origin + offset

# A full-size target remains available while the flame is out.

func flame_rect() -> Rect2:
	var base: Vector3
	var size: Vector2
	if game.classic:
		var sprite = classic_fire
		size = sprite.texture.get_size() * sprite.pixel_size * Vector2(sprite.scale.x,sprite.scale.y)
		base = sprite.global_position - Vector3.UP*size.y*0.5
	else:
		base = hd_fire.global_position
		size = hd_fire.mesh.size
		# Exclude the transparent sides of the quad, allowing for the leaning tip.
		size.x *= 0.58
	var right = game.camera.global_basis.x * size.x * 0.5
	var rect = Rect2(game.camera.unproject_position(base),Vector2.ZERO)
	for end in [base,base+Vector3.UP*size.y]:
		rect = rect.expand(game.camera.unproject_position(end-right))
		rect = rect.expand(game.camera.unproject_position(end+right))
	var scale_factor := 1.0
	if OS.has_feature("web"):
		var css_width = JavaScriptBridge.eval("document.getElementById('canvas').clientWidth")
		if css_width > 0: scale_factor = game.ui.size.x/css_width
	elif OS.has_feature("mobile"):
		scale_factor = DisplayServer.screen_get_dpi()/160.0
	var target = rect.size.max(Vector2.ONE*MIN_TAP_SIZE*maxf(scale_factor,1.0))
	return Rect2(rect.get_center()-target*0.5,target).grow(0.5)

func tick(delta: float) -> void:
	# The pool loses heat before it starts to set. Relighting reverses the same curve.
	wax_heat = move_toward(wax_heat,0.0 if dark else 1.0,delta/COOL_SECONDS if dark else delta*1.5)
	melt = 0.1*wax_heat + 0.9*smoothstep(0.0,SET_SECONDS/COOL_SECONDS,wax_heat)
	wick_heat = move_toward(wick_heat,0.0 if dark else 1.0,delta/EMBER_SECONDS if dark else delta*3.0)
	if not game.render_classic: update_flame(delta)
