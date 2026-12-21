extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	game.music.stop()
	if not game.ui.has_node("FullscreenButton"):
		return fail("Missing fullscreen control on desktop")
	game.set_classic(true)
	game.refresh()
	var classic_pose = game.camera.transform
	game.new_game()
	if game.travelling or game.showing_menu or game.ui.modulate.a != 1.0 or not fits(game):
		return fail("Classic game must appear immediately")
	game.menu()
	if game.travelling or not game.showing_menu or game.ui.modulate.a != 1.0 or not game.camera.transform.is_equal_approx(classic_pose):
		return fail("Classic menu must appear immediately")
	game.set_classic(false)
	game.refresh()
	var menu_pose = game.camera.transform
	game.new_game()
	if game.travel_duration != game.TRAVEL_TIME or not game.camera.transform.is_equal_approx(menu_pose):
		return fail("Starting the game jumped the camera")
	game.update_travel(game.TRAVEL_TIME*0.25)
	if game.camera.transform.is_equal_approx(menu_pose) or not game.showing_menu or not is_equal_approx(game.ui.modulate.a,0.5):
		return fail("Menu did not fade during camera departure")
	game.update_travel(game.TRAVEL_TIME*0.25)
	if game.ui.modulate.a != 0.0 or game.showing_menu:
		return fail("Visible interface swap")
	game.update_travel(game.TRAVEL_TIME*0.25)
	if not is_equal_approx(game.ui.modulate.a,0.5):
		return fail("Game controls did not fade in")
	game.update_travel(game.TRAVEL_TIME)
	if game.travelling or game.ui.modulate.a != 1.0 or not fits(game):
		return fail("Camera failed to arrive at the table")
	seed(12)
	for i in range(10): game.add_coin()
	await create_timer(4.0).timeout
	game.roll(0,range(5),game.generation)
	var bodies = game.dice.duplicate()
	for size in [Vector2i(960,540),Vector2i(360,780),Vector2i(1280,360),Vector2i(640,640),Vector2i(650,640),Vector2i(360,780)]:
		root.size = size
		await process_frame
		if game.dice != bodies or game.rolling_who != 0:
			return fail("Resize interrupted the roll")
		if not fits(game):
			return fail("Table outside play area at %s" % size)
	while game.rolling_who != -1:
		await process_frame
		if not fits(game): return fail("Clipped die during roll")
	game.hands = [[1,2,3,4,5],[6,5,4,3,2]]
	game.selected = [1,3]
	var toolbar_rects = {}
	for state in ["swap","result","menu"]:
		game.state = state
		game.refresh()
		for size in [Vector2i(320,568),Vector2i(390,844),Vector2i(540,600),Vector2i(768,768),Vector2i(800,600),Vector2i(840,600),Vector2i(1920,1080),Vector2i(1280,360)]:
			root.size = size
			await process_frame
			if root.get_visible_rect().size != Vector2(size):
				return fail("Viewport did not resize to %s" % size)
			if not game.ui.has_node("FullscreenButton"):
				return fail("Missing fullscreen control")
			var toolbar = []
			var side = game.ui.get_node("GraphicsButton").size.x
			for child in game.ui.get_children():
				if not child.visible: continue
				var rect = child.get_rect()
				if child is TextureButton and rect.size == Vector2.ONE*side and rect.position.y < 3*side:
					if rect.end.x != size.x or rect.position.y not in [0.0,side,2*side]:
						return fail("Settings must stack at the upper right")
					toolbar.append(rect)
				elif rect.position.y < side and rect.end.x > size.x-side:
					return fail("Control overlaps the top settings button")
			if toolbar.size() != 3 or toolbar != toolbar_rects.get(size, toolbar):
				return fail("Toolbar moved at %s in %s" % [size,state])
			toolbar_rects[size] = toolbar
			var buttons = []
			for child in game.ui.get_children():
				if not child.visible: continue
				var rect = child.get_rect()
				if not root.get_visible_rect().grow(0.1).encloses(rect):
					return fail("Clipped control at %s in %s" % [size,state])
				if child is TextureButton:
					for other in buttons:
						if rect.grow(-0.1).intersects(other):
							return fail("Buttons overlap at %s in %s" % [size,state])
					buttons.append(rect)
			if state == "swap" and (game.selected != [1,3] or not fits(game)):
				return fail("Invalid hand or framing at %s" % size)
			var hit = game.flame_rect()
			var wick = game.camera.unproject_position(game.get_node("Flame/Fire").global_position)
			if hit.size.x < 48.0 or hit.size.y < 48.0 or not hit.has_point(wick):
				return fail("Flame target misses the wick at %s" % size)
			if state == "swap":
				var click = InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = true
				click.position = game.camera.unproject_position(game.flame.position)
				var was_dark = game.dark
				game._unhandled_input(click)
				if was_dark == game.dark: return fail("Candle missed at %s" % size)
	game.new_game()
	game.update_travel(game.TRAVEL_TIME*0.7)
	var midway = game.camera.transform
	var mode = root.mode
	var escape = InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	game._unhandled_input(escape)
	if game.state != "menu" or game.quitting or root.mode != mode:
		return fail("Escape must return to menu without changing window mode")
	if not game.camera.transform.is_equal_approx(midway):
		return fail("Reversing the transition jumped the camera")
	game.update_travel(game.TRAVEL_TIME*0.45)
	if not game.showing_menu or not is_equal_approx(game.ui.modulate.a,0.5):
		return fail("Return to menu did not fade in")
	game.update_travel(game.TRAVEL_TIME)
	if game.travelling or game.travel != 0.0 or game.ui.modulate.a != 1.0:
		return fail("Menu transition did not finish")
	# A rear view needs more time. Bound the visible yaw on both legs.
	game.orbit = PI
	game.refresh()
	var rear = game.camera.basis
	for entering in [true,false]:
		if entering: game.new_game()
		else: game.menu()
		if game.travel_duration <= game.TRAVEL_TIME:
			return fail("Rear view needs a slower orbit")
		var previous = game.camera.basis.z
		for frame in 300:
			game.update_travel(1.0/60.0)
			var current = game.camera.basis.z
			var yaw = Vector2(previous.x,previous.z).angle_to(Vector2(current.x,current.z))
			if absf(yaw)*60 > game.MAX_TURN_RATE+0.001:
				return fail("Camera turn exceeded its speed limit")
			previous = current
			if not game.travelling: break
		if game.travelling or (entering and not fits(game)):
			return fail("Long transition missed its destination")
	if not game.camera.basis.is_equal_approx(rear):
		return fail("Return lost the menu angle")
	escape.echo = true
	game._unhandled_input(escape)
	if game.quitting: return fail("Holding Escape quit the game")
	escape.echo = false
	game._unhandled_input(escape)
	if not game.quitting: return fail("Escape in menu did not quit")
	print("Resize and Escape OK")

func fits(game):
	var expected = Transform3D(Basis.IDENTITY, Vector3(18,12,8)).looking_at(Vector3(0,0,4))
	var frame = root.get_visible_rect()
	if frame.size.x >= frame.size.y*1.5 and not game.camera.global_transform.is_equal_approx(expected):
		return false
	if game.camera.fov != 30.0 or game.camera.get_viewport() != root: return false
	if not frame.has_point(game.camera.unproject_position(game.flame.position)): return false
	var rim = Vector3(5,3.9,-0.5)+game.camera.basis.x*0.8
	if not frame.has_point(game.camera.unproject_position(rim)): return false
	if frame.size.x <= frame.size.y:
		for coin in game.coins:
			if not frame.has_point(game.camera.unproject_position(coin.position)): return false
	for die in game.dice:
		for i in range(8):
			var corner = AABB(-Vector3.ONE*0.5,Vector3.ONE).get_endpoint(i)
			var point = game.camera.unproject_position(die.global_transform*corner)
			if not frame.has_point(point): return false
	return true

func fail(message):
	push_error(message)
	quit(1)
