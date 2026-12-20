extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	game.music.stop()
	if not game.ui.has_node("FullscreenButton"):
		return fail("Missing fullscreen control on desktop")
	game.new_game()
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
		for size in [Vector2i(320,568),Vector2i(390,844),Vector2i(540,600),Vector2i(768,768),Vector2i(800,600),Vector2i(1920,1080),Vector2i(1280,360)]:
			root.size = size
			await process_frame
			if root.get_visible_rect().size != Vector2(size):
				return fail("Viewport did not resize to %s" % size)
			if not game.ui.has_node("FullscreenButton"):
				return fail("Missing fullscreen control")
			var toolbar = []
			var row = game.ui.get_node("GraphicsButton").position.y
			if state != "menu" and size.x < size.y*1.1:
				var panel_bottom = -1.0
				for child in game.ui.get_children():
					if child is TextureRect and (child.texture == game.tex("frame_texture_1.png") or child.material == preload("res://assets/frame_texture_hd.tres")) and child.position.y < size.y/2:
						panel_bottom = child.get_rect().end.y
				if row != ceilf(panel_bottom):
					return fail("Toolbar must sit below the opponent panel")
			elif row != 0:
				return fail("Toolbar must sit at the top edge")
			for child in game.ui.get_children():
				if child is TextureButton and child.position.y == row and child.position.x > size.x/2:
					toolbar.append([child.position.x,child.size])
			if toolbar.size() != 3 or toolbar != toolbar_rects.get(size, toolbar):
				return fail("Toolbar moved at %s in %s" % [size,state])
			toolbar_rects[size] = toolbar
			var buttons = []
			for child in game.ui.get_children():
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
			if state == "swap":
				var click = InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = true
				click.position = game.camera.unproject_position(game.flame.position)
				var was_dark = game.dark
				game._unhandled_input(click)
				if was_dark == game.dark: return fail("Candle missed at %s" % size)
	game.new_game()
	var mode = root.mode
	var escape = InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	game._unhandled_input(escape)
	if game.state != "menu" or game.quitting or root.mode != mode:
		return fail("Escape must return to menu without changing window mode")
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
	if frame.size.x >= frame.size.y*4.0/3.0 and not game.camera.global_transform.is_equal_approx(expected):
		return false
	if game.camera.fov != 30.0 or game.camera.get_viewport() != root: return false
	if not frame.has_point(game.camera.unproject_position(game.flame.position)): return false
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
