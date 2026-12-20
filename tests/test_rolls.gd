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
		game.add_coin()
	var worst = 0.0
	for trial in 100:
		game.roll(0,range(5),game.generation)
		for frame in 600:
			await process_frame
			if game.rolling_who < 0: break
		if game.rolling_who >= 0:
			push_error("Roll %d did not settle" % trial)
			quit(1)
			return
		var visible_faces = []
		for die in game.dice:
			visible_faces.append(game.top_value(die))
			var normal = game.DieFaces.NORMALS[game.top_value(die)-1]
			var angle = rad_to_deg(Vector3.UP.angle_to(die.global_basis*normal))
			worst = maxf(worst,angle)
			if not die.sleeping:
				push_error("Roll %d scored an unstable die at %.2f degrees" % [trial,angle])
				quit(1)
				return
		visible_faces.sort()
		if visible_faces != game.hands[0]:
			push_error("Roll %d scored different faces than shown" % trial)
			quit(1)
			return
	print("500 dice OK, maximum tilt %.2f degrees" % worst)
	quit()
