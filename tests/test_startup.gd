extends SceneTree

func _initialize():
	run.call_deferred()

func press(key: Key, repeat := false):
	var event = InputEventKey.new()
	event.keycode = key
	event.pressed = true
	event.echo = repeat
	root.push_input(event)

func run():
	for classic in [true,false]:
		var game = load("res://Main.tscn").instantiate()
		root.add_child(game)
		game.set_classic(classic)
		game.refresh()
		game.music_enabled = true
		game.sync_music()
		var playback = game.music.get_stream_playback()
		for enabled in [false,true]:
			game.music_enabled = enabled
			game.sync_music()
			var volume = game.music_volume if enabled else 0.0
			if not is_equal_approx(game.music.volume_linear,volume) or not game.music.playing or game.music.get_stream_playback() != playback:
				return fail("Mute must preserve playback and restore the original volume")
		game.music.stop()

		seed(111)
		var expected = randi()
		seed(111)
		game.get_node("Startup").prepare(game)
		for frame in 200:
			if not game.warming_up: break
			# Headless runs have no automatic render loop.
			if DisplayServer.get_name() == "headless":
				RenderingServer.frame_post_draw.emit()
			else:
				await RenderingServer.frame_post_draw
			if game.spare_coins.size() != 40 or game.spare_dice.size() != 5:
				return fail("Rendering warmup borrowed a gameplay body")
			for body in game.spare_coins + game.spare_dice:
				if body.is_inside_tree(): return fail("Pooled body entered the scene during warmup")
		if game.warming_up or game.classic != classic or game.state != "menu" or randi() != expected:
			return fail("Warmup changed style, menu or roll sequence")
		if game.hands != [[],[]] or game.shadows.active or game.shadows.batches[0].visible_instance_count != 0:
			return fail("Preview pieces survived startup")
		for file in ["button_rate_1.png","fire1_25.png","final_texture_hd.png"]:
			if not game.textures.has(file) or game.tex(file) == null:
				return fail("Missing cached texture "+file)
		game.new_game()
		game.update_travel(10)
		for who in 2:
			if game.controls["Money"+str(who)].text != "x20" or game.controls["Bet"+str(who)].text != "x0":
				return fail("Missing multiplier on balance or bet")
		var widgets = game.ui.get_children()
		var first_coin = game.spare_coins.back()
		game.controls.Throw.grab_focus()
		press(KEY_SPACE)
		press(KEY_SPACE,true)
		press(KEY_1)
		if game.state != "bet" or not game.selected.is_empty(): return fail("Bet shortcuts leaked into other actions")
		if game.ui.get_children() != widgets or game.coins.front() != first_coin or game.controls.Money0.text != "x19" or game.controls.Bet0.text != "x1":
			return fail("Bet rebuilt controls, missed balance update or allocated a coin")
		for frame in 5: await process_frame
		if game.coins.size() != 1 or game.shadows.active == classic:
			return fail("Incorrect first bet after warmup")
		game.next_drop = game.clock+0.1
		game.add_coin()
		var delayed = game.coins.back()
		game.recycle(game.coins.pop_back(),game.spare_coins)
		game.next_drop = game.clock+0.5
		game.add_coin()
		await create_timer(0.25).timeout
		if delayed != game.coins.back() or delayed.is_inside_tree():
			return fail("Cancelled timer activated a reused coin")
		await create_timer(0.35).timeout
		if not delayed.is_inside_tree(): return fail("Reused coin never dropped")
		for i in 12: press(KEY_SPACE)
		if game.bets[0] != 10: return fail("Space bypassed the bet limit")
		press(KEY_ENTER)
		if game.state != "rolling": return fail("Enter did not start the throw")
		game.menu()
		if not game.pending_drops.is_empty(): return fail("Menu kept queued drops")
		if classic:
			if game.fading_pieces or not game.dice.is_empty() or not game.coins.is_empty():
				return fail("Classic exit should clear the table immediately")
		else:
			game.update_travel(game.travel_duration*0.25)
			if not game.fading_pieces or game.dice.is_empty() or game.coins.is_empty():
				return fail("HD pieces disappeared before the UI faded")
			for body in game.dice + game.coins:
				var surface = body.get_node("Surface").material_override
				var contact = body.get_node("Contact").mesh.material
				for material in [surface,contact,game.materials.table,game.wax]:
					if not is_equal_approx(material.get_shader_parameter("piece_opacity"),game.ui.modulate.a):
						return fail("Piece or shadow opacity diverged from UI")
			game.update_travel(game.travel_duration*0.25)
			if game.fading_pieces or game.shadows.active or game.spare_dice.size()!=5 or game.spare_coins.size()!=40:
				return fail("Pieces or shadows survived the fade")
		await create_timer(2.5).timeout
		if game.spare_coins.size() != 40 or not game.pending_drops.is_empty():
			return fail("Cancelled keyboard bets left coins waiting to drop")
		game.queue_free()
		await process_frame
	print("Startup and music OK")
	quit()

func fail(message):
	push_error(message)
	quit(1)
