extends SceneTree

func _initialize():
	run.call_deferred()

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
		for file in ["labels/count40.png","button_rate_1.png","fire1_25.png","final_texture_hd.png"]:
			if not game.textures.has(file) or game.tex(file) == null:
				return fail("Missing cached texture "+file)
		game.new_game()
		game.update_travel(10)
		var widgets = game.ui.get_children()
		var first_coin = game.spare_coins.back()
		game.bet()
		if game.ui.get_children() != widgets or game.coins.front() != first_coin or game.controls.Money0.texture != game.tex("labels/count19.png"):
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
		game.queue_free()
		await process_frame
	print("Startup and music OK")
	quit()

func fail(message):
	push_error(message)
	quit(1)
