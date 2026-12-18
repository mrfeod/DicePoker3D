extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	game.music.stop()
	game.new_game()
	seed(42)
	for i in range(30):
		game.add_coin()
		var spawn = game.coins.back().position
		if spawn.x < -7 or spawn.x > -5 or spawn.z < -3 or spawn.z > -1 or not is_equal_approx(spawn.y,4+i*0.22):
			return fail("Unexpected coin spawn")
	for i in range(420):
		await process_frame
	for coin in game.coins:
		if not coin.sleeping or coin.position.y < 0 or coin.position.y > 3:
			return fail(str([coin.position,coin.linear_velocity,coin.angular_velocity]))
	var woke = false
	var positions = game.coins.map(func(c): return c.position)
	for i in range(20):
		game.roll(0,range(5-i%5),game.generation)
		for index in range(game.dice.size()):
			var die = game.dice[index]
			if not is_equal_approx(die.position.y,4.0+0.2*index):
				return fail("Unexpected release height")
			if die.angular_velocity.length() > 11.01 or die.linear_velocity.length() > 9.1:
				return fail("Excessive launch speed")
		var ticks = 0
		while game.rolling_who != -1:
			await process_frame
			ticks += 1
			woke = woke or game.coins.any(func(c): return not c.sleeping)
			for die in game.dice:
				var p = die.position
				if p.x < -8 or p.x > 3 or p.z < -4 or p.z > 10 or p.y < 0 or p.y > 6:
					return fail(str(p))
				for corner in range(8):
					var local = AABB(-Vector3.ONE*0.5,Vector3.ONE).get_endpoint(corner)
					var screen = game.camera.unproject_position(die.global_transform * local)
					if not root.get_visible_rect().has_point(screen):
						return fail(str(screen))
		if ticks > 240:
			return fail("Slow roll %d" % ticks)
	if not woke or positions == game.coins.map(func(c): return c.position):
		return fail("No impact")
	for i in range(180):
		await process_frame
	if game.coins.any(func(c): return not c.sleeping):
		return fail("Coins still moving after impact")
	game.state = "swap"
	game.hands = [[1,2,3,4,5],[6,5,4,3,2]]
	var normal = []
	for selection in [[],[0,1,2,3,4]]:
		game.selected = selection
		game.refresh()
		var count = 0
		for child in game.ui.get_children():
			if child is TextureButton and child.texture_normal is AtlasTexture:
				var face = child.texture_normal
				var rect = child.get_rect()
				if not is_equal_approx(rect.size.x,rect.size.y) or not Rect2(Vector2.ZERO,face.atlas.get_size()).encloses(face.region):
					return fail(str([rect,face.region,face.atlas.get_size()]))
				if selection.is_empty():
					normal.append([rect,face.region])
				elif normal[count] != [rect,face.region]:
					return fail("Face moved on selection")
				count += 1
		if count != 10:
			return fail("Missing dice buttons")
	game.state = "result"
	game.money = [0,40]
	for language in ["ru","en"]:
		game.lang = language
		game.refresh()
		var labels = []
		for child in game.ui.get_children():
			if child is TextureRect and "/labels/" in child.texture.resource_path:
				var rect = child.get_rect()
				if not root.get_visible_rect().encloses(rect):
					return fail("Label outside viewport")
				for other in labels:
					if rect.intersects(other):
						return fail("Overlapping labels")
				labels.append(rect)
		if labels.size() != 10:
			return fail("Missing labels")
	game.queue_free()
	await process_frame
	print("Table OK")
	quit()

func fail(message):
	push_error(message)
	quit(1)
