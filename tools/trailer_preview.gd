# Release trailer for Godot 4.5.1. Run from the project root.
# Preview: godot --windowed --resolution 1280x720 --max-fps 60 --script tools/trailer_preview.gd
# Capture: godot --windowed --resolution 1920x1080 --fixed-fps 60 --quit-after 1820 --write-movie /tmp/dice.avi --script tools/trailer_preview.gd
# Keep frames [10, 1810) at 60 fps to skip shader warmup and retain one loop.
# The final mix replaces the captured audio with a separate 30-second music loop.
extends SceneTree

const HZ = 120
const PERIOD = 30 * HZ
const ORBIT = -0.42
var game
const FLAME_PERIOD = 25.0 / 13.0
var return_tick := -1
var return_error := 0.0
var tick := 0
var pointer := Sprite2D.new()
var last_press := -100
var presses = {}
var picks = []
var relight_tick := -1

class PreviewGame extends "res://scripts/game.gd":
	# Hold the last throw on the table until the scripted Exit click.
	var clock_offset := 0.0
	func classic_clock() -> float:
		return clock + clock_offset

	var settled := false
	func finish() -> void:
		settled = true
		print("Last throw settled ", clock, " dice ", physics.dice.size(), " coins ", physics.coins.size())

class TemporarySettings:
	func set_value(_section, _key, _value): pass
	func save(_path): return OK

func _initialize():
	start.call_deferred()

func start():
	if DisplayServer.get_name() == "headless":
		root.content_scale_size = Vector2i(1280,720)
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	# Substitute the root script before instantiation, only in this preview.
	var scene = load("res://Main.tscn").duplicate()
	var data = scene._bundled
	var scripts = data.variants
	var index = scripts.find(preload("res://scripts/game.gd"))
	assert(index >= 0)
	scripts[index] = PreviewGame
	data.variants = scripts
	scene._bundled = data
	game = scene.instantiate()
	root.add_child(game)
	game.config = TemporarySettings.new()
	game.lang = "en"
	game.music_enabled = true
	game.sync_music()
	game.clock = FLAME_PERIOD
	game.view.orbit = ORBIT
	game.candle.flicker_rng.seed = 31
	game.set_classic(true)
	game.refresh()
	game.set_process(false)
	if DisplayServer.get_name() != "headless":
		await warm_preview()
	root.title = "Dice Poker 3D · 30s preview"
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var layer = CanvasLayer.new()
	layer.layer = 120
	root.add_child(layer)
	layer.add_child(pointer)
	pointer.texture = preload("res://assets/hook.png")
	pointer.centered = false
	pointer.offset = Vector2(-1, -5)
	presses = {240:"GraphicsButton", 480:"Menu0", 960:"Throw", 1560:"GraphicsButton",
		2160:"fire", 2400:"Throw", 2640:"GraphicsButton", 3264:"Exit", 3450:"GraphicsButton"}
	for i in 10: presses[720+18*i] = "Rate"
	physics_frame.connect(step)

func target(key: String) -> Vector2:
	var size = Vector2(root.size)
	if key == "fire":
		var rect = game.candle.flame_rect()
		if not game.classic:
			var wick = game.camera.unproject_position(game.get_node("Flame/Fire").global_position)
			return wick.clamp(rect.position+Vector2.ONE,rect.end-Vector2.ONE)
		return rect.get_center()
	if key == "rest": return size*Vector2(0.79,0.41)
	if key == "side": return size*Vector2(0.88,0.67)
	if key in ["pick0","pick1"]:
		if picks.is_empty(): return target("side")
		key = "Hand0Slot%d" % picks[mini(int(key.right(1)),picks.size()-1)]
	if game.hud.controls.has(key): return game.hud.controls[key].get_global_rect().get_center()
	return pointer.position

func move_cursor():
	var p = target("rest")
	for cue in [[82,190,"GraphicsButton"], [325,455,"Menu0"],
			[570,685,"Rate"], [900,946,"Throw"], [1010,1120,"side"],
			[1370,1520,"GraphicsButton"], [1740,1870,"pick0"],
			[1920,1970,"pick1"], [2000,2130,"fire"], [2170,2360,"Throw"],
			[2420,2605,"GraphicsButton"], [2820,3010,"fire"],
			[3110,3240,"Exit"], [3390,3434,"GraphicsButton"], [3470,3588,"rest"]]:
		if tick < cue[0]: break
		var dest = target(cue[2])
		if tick < cue[1]:
			var t = smoothstep(cue[0],cue[1],tick)
			p = p.lerp(dest,t)+(dest-p).orthogonal()*0.32*t*(1-t)
			break
		p = dest
	var opacity = smoothstep(42,82,tick)*(1.0-smoothstep(3510,3580,tick))
	pointer.modulate.a = opacity
	pointer.position = p
	pointer.scale = Vector2.ONE*clampf(root.size.y/720.0,0.8,2.0)
	if mouse_down_at(tick): last_press = tick
	pointer.scale *= 1.0-0.16*sin(PI*clampf((tick-last_press)/14.0,0.0,1.0))
	var motion = InputEventMouseMotion.new()
	motion.position = p
	motion.global_position = p
	root.push_input(motion,true)

func mouse_down_at(t: int) -> bool:
	return presses.get(t) == "fire" or (presses.has(t+8) and presses[t+8] != "fire")

func step():
	if tick == 0:
		game.settled = false
		picks.clear()
		if relight_tick >= 0: presses.erase(relight_tick)
		relight_tick = -1
		presses.erase(1890)
		presses.erase(1990)
		hits.clear()
		return_tick = -1
	if tick == 710: seed(185)
	if tick == 2380: seed(1)
	if tick == 1740 and game.players[0].hand.size() == 5:
		picks = game.Rules.ai_swap(game.players[0].hand,10)
		if picks.size() > 0: presses[1890] = "pick0"
		if picks.size() > 1: presses[1990] = "pick1"
	if (game.settled or tick == 3030) and relight_tick < 0:
		relight_tick = maxi(3048,tick+36)
		presses[relight_tick] = "fire"
	if tick == 3264:
		print("Table before exit ",game.physics.dice.size()," dice, ",game.physics.coins.size()," coins, scroll ",game.hud.result_visible)
		game.view.orbit = ORBIT-0.18
	if tick in [1560,2160,2400,2640,3048,3150,3420,3450,3599]:
		print(tick," who ",game.rolling_who," ",game.state," classic ",game.classic," dark ",game.candle.dark," travelling ",game.view.travelling," light ",game.candle.flame_level)
	if tick == 1889: print("First hand ",game.state," ",[game.players[0].hand, game.players[1].hand],[game.players[0].bet, game.players[1].bet]," picks ",picks," contacts ",hits.size())
	if tick == 3450:
		# Align only the incoming fire sprite with the first frame of the loop.
		game.clock_offset = FLAME_PERIOD - float(PERIOD-tick)/HZ - game.clock
		game.candle.flicker_rng.seed = 31
	if tick == 3599:
		game.clock = FLAME_PERIOD - 1.0/HZ
		game.clock_offset = 0.0
	drops(game)
	for die in game.physics.dice:
		for body in die.get_colliding_bodies():
			if body in game.physics.coins: hits[body] = true
	# Travel duration depends on the camera angle. Ease out any residual
	# offset during the return shot, keeping normal angular speed at the seam.
	if tick > 3264 and game.state == game.State.MENU and not game.view.travelling:
		var expected = ORBIT - (PERIOD-tick)*0.1/HZ
		if return_tick < 0:
			return_tick = tick
			return_error = game.view.orbit - expected
		game.view.orbit = expected + return_error*(1.0-smoothstep(return_tick,PERIOD-12,tick))
	game._process(1.0/HZ)
	move_cursor()
	# Buttons activate on release. The wick listens for the down event.
	var down = mouse_down_at(tick)
	if down or mouse_down_at(tick-8):
		var click = InputEventMouseButton.new()
		click.position = pointer.position
		click.global_position = pointer.position
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if click.pressed else 0
		root.push_input(click, true)
		if down:
			print("Click ", tick, " ", presses.get(tick,presses.get(tick+8)), " ", root.gui_get_hovered_control())
	tick = (tick+1)%PERIOD

var hits = {}
# Keep queued coin releases on the same physics ticks at different render rates.
var schedule={}
func drops(g):
	for c in g.physics.pending_drops.keys():
		var timer=g.physics.pending_drops[c]
		if not schedule.has(timer):
			schedule[timer]=roundi(timer.time_left*120)
			timer.time_left=2.0
		schedule[timer]-=1
		if schedule[timer]<=0:
			timer.timeout.emit()
			timer.time_left=0.0
			schedule.erase(timer)

# Render lighting variants behind a live classic frame before the timeline starts.
func warm_preview():
	game.transition.begin(true)
	game.transition.sync_view(0.0)
	await RenderingServer.frame_post_draw
	game.apply_style(false)
	game.state = game.State.BET
	game.refresh()
	var startup = game.get_node("Startup")
	var die = startup.preview_piece(game,"dice",Vector3(-3,0.5,2))
	var coin = startup.preview_piece(game,"coin",Vector3(1,0.05,3))
	game.shadows.sync([die],[coin],true)
	for unlit in [false,true]:
		game.candle.dark = unlit
		game.candle.flame_level = float(not unlit)
		game.candle.update_candle()
		await RenderingServer.frame_post_draw
		game.shadows.filter_table()
		await RenderingServer.frame_post_draw
	game.candle.dark = false
	game.candle.flame_level = 1.0
	game.candle.update_candle()
	for body in [die,coin]:
		var mesh = body.surface
		mesh.material_override = game.art.fade_materials[mesh.material_override]
	await RenderingServer.frame_post_draw
	# The classic shader also compiles a separate variant without the light.
	game.candle.dark = true
	game.apply_style(true)
	game.refresh()
	for body in [die,coin]:
		body.surface.material_override = game.art.classic_materials.dice if body == die else game.art.classic_materials.coin
		body.contact.hide()
	await RenderingServer.frame_post_draw
	die.free()
	coin.free()
	game.state = game.State.MENU
	game.candle.dark = false
	game.candle.update_candle()
	game.refresh()
	game.transition.stop()
