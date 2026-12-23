# Run headless with --fixed-fps 60. Include the coin pile in every throw.
extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	game.music.stop()
	game.new_game()
	seed(113)
	for i in 15:
		game.physics.add_coin()
	var worst = 0.0
	for trial in 100:
		game.physics.roll(0,range(5),game.generation)
		for die in game.physics.dice:
			if not (die.collision_mask & game.physics.SIDE_WALL):
				push_error("Missing side walls at release")
				quit(1)
				return
		for frame in 600:
			await process_frame
			if game.rolling_who < 0: break
		if game.rolling_who >= 0:
			push_error("Roll %d did not settle" % trial)
			quit(1)
			return
		var visible_faces = []
		for die in game.physics.dice:
			visible_faces.append(game.physics.top_value(die))
			var normal = game.DieFaces.NORMALS[game.physics.top_value(die)-1]
			var angle = rad_to_deg(Vector3.UP.angle_to(die.global_basis*normal))
			worst = maxf(worst,angle)
			var contacts = die.get_colliding_bodies()
			var supported = contacts.any(func(body): return body in game.physics.coins or body in game.physics.dice)
			var unsupported = angle > game.physics.MAX_FACE_TILT and not supported
			if not die.sleeping or unsupported or (die.collision_mask & game.physics.SIDE_WALL) or die.center_of_mass_mode != RigidBody3D.CENTER_OF_MASS_MODE_AUTO:
				push_error("Roll %d scored an unstable die at %.2f degrees" % [trial,angle])
				quit(1)
				return
		visible_faces.sort()
		if visible_faces != game.players[0].hand:
			push_error("Roll %d scored different faces than shown" % trial)
			quit(1)
			return
	game.next_round()
	await process_frame
	for tilt in [-5.0,-0.2,0.0,0.2,5.0]:
		game.physics.next_drop = game.clock
		game.physics.add_coin()
		var edge = game.physics.coins.back()
		edge.position = Vector3(-5,0.73,0)
		edge.rotation = Vector3(0,0,deg_to_rad(90.0-tilt))
		for tick in 360:
			await physics_frame
			if tick == 65 and tilt == 0.0 and game.physics.bodies_at_rest():
				return fail_edge("Upright coin settled too early")
		if not edge.sleeping or absf(edge.global_basis.y.y) < 0.99:
			return fail_edge("Coin stayed on its edge at tilt %.2f" % tilt)
		game.physics.clear_bodies(game.physics.coins)
	for count in [1,3]:
		var support = game.physics.make_die(Vector3(-5,0.5,0))
		game.physics.dice.append(support)
		for i in count:
			game.physics.next_drop = game.clock
			game.physics.add_coin()
			var coin = game.physics.coins.back()
			coin.position = Vector3(-5,1.11+i*0.16,0)
			coin.rotation = Vector3.ZERO
		for tick in 360: await physics_frame
		if not game.physics.coins.all(func(c): return c.sleeping and c.position.y > 1.0):
			push_error("Expected sleeping coins on top of the die")
			quit(1)
			return
		if count == 1:
			game.physics.clear_bodies(game.physics.dice)
		else:
			game.physics.roll(0,[],game.generation)
		for tick in 360: await physics_frame
		if game.physics.coins.size() != count or not game.physics.coins.all(func(c): return c.sleeping and c.position.y > 0 and c.position.y < 0.5):
			push_error("Coins did not settle on the table after removing the die")
			quit(1)
			return
		game.physics.clear_bodies(game.physics.coins)
		await process_frame
	print("500 dice and sleeping coin stacks OK, maximum tilt %.2f degrees" % worst)
	quit()


func fail_edge(message: String):
	push_error(message)
	quit(1)
