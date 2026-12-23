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

		var previous_fps = Engine.max_fps
		var previous_rendering = RenderingServer.is_render_loop_enabled()
		var previous_clock = game.clock
		game.on_web_visibility([{"detail":true}])
		game._process(0.1)
		if not game.render_suspended or RenderingServer.is_render_loop_enabled() or paused or game.clock <= previous_clock:
			return fail("Hidden tab should skip draws and advance the clock")
		game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		game.on_web_visibility([{"detail":false}])
		if not game.render_suspended: return fail("App is still in the background")
		game.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		if game.render_suspended or Engine.max_fps != previous_fps or RenderingServer.is_render_loop_enabled() != previous_rendering:
			return fail("Returning to foreground did not restore the render loop")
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
			if game.physics.spare_coins.size() != 40 or game.physics.spare_dice.size() != 5:
				return fail("Rendering warmup borrowed a gameplay body")
			for body in game.physics.spare_coins + game.physics.spare_dice:
				if body.is_inside_tree(): return fail("Pooled body entered the scene during warmup")
		if game.warming_up or game.classic != classic or game.state != game.State.MENU or randi() != expected:
			return fail("Warmup changed style, menu or roll sequence")
		if [game.players[0].hand, game.players[1].hand] != [[],[]] or game.shadows.active or game.shadows.batches[0].visible_instance_count != 0:
			return fail("Preview pieces survived startup")
		if game.hud.buttons.size() != 10 or game.candle.fire_frames.size() != 25:
			return fail("Incomplete sprite sheets")
		if game.transition.copies.is_empty(): return fail("Transition HUD was not warmed")
		for file in ["buttons.png","classic_fire.png","final_texture_hd.png"]:
			if not game.textures.has(file) or game.tex(file) == null:
				return fail("Missing cached texture "+file)
		game.new_game()
		game.view.update_travel(10)
		for who in 2:
			if game.hud.controls["Money"+str(who)].text != "x20" or game.hud.controls["Bet"+str(who)].text != "x0":
				return fail("Missing multiplier on balance or bet")
		var transition = game.transition
		if transition.msaa_3d != Viewport.MSAA_DISABLED:
			return fail("Classic transition allocated a multisample buffer")
		var warmed = transition.hud.get_children()
		var money = game.hud.balance_labels[0]
		if transition.meshes.size() != 45 or not transition.copies.has(money):
			return fail("Incomplete transition cache")
		for amount in [7,20]:
			game.players[0].money = amount
			game.hud.update_counters(0)
			transition.begin(classic)
			transition.sync_hud()
			var copy = transition.copies[money]
			if copy.text != money.text or copy.get_rect() != money.get_rect():
				return fail("Mirrored counter shifted when its width changed")
			transition.stop()
			if transition.hud.visible or transition.hud.get_children() != warmed:
				return fail("Stopping a transition discarded the warmed controls")
		var widgets = game.ui.get_children()
		var first_coin = game.physics.spare_coins.back()
		game.hud.controls.Throw.grab_focus()
		press(KEY_SPACE)
		press(KEY_SPACE,true)
		press(KEY_1)
		if game.state != game.State.BET or not game.selected.is_empty(): return fail("Bet shortcuts leaked into other actions")
		if game.ui.get_children() != widgets or game.physics.coins.front() != first_coin or game.hud.controls.Money0.text != "x19" or game.hud.controls.Bet0.text != "x1":
			return fail("Bet rebuilt controls, missed balance update or allocated a coin")
		for frame in 5: await process_frame
		if game.physics.coins.size() != 1 or game.shadows.active == classic:
			return fail("Incorrect first bet after warmup")
		game.physics.next_drop = game.clock+0.1
		game.physics.add_coin()
		var delayed = game.physics.coins.back()
		game.physics.recycle(game.physics.coins.pop_back(),game.physics.spare_coins)
		game.physics.next_drop = game.clock+0.5
		game.physics.add_coin()
		await create_timer(0.25).timeout
		if delayed != game.physics.coins.back() or delayed.is_inside_tree():
			return fail("Cancelled timer activated a reused coin")
		await create_timer(0.35).timeout
		if not delayed.is_inside_tree(): return fail("Reused coin never dropped")
		transition.begin(classic)
		transition.sync_pieces()
		var mirror = transition.meshes[delayed]
		if not mirror.visible: return fail("Missing coin during transition")
		game.physics.recycle(game.physics.coins.pop_back(),game.physics.spare_coins)
		if mirror.visible: return fail("Recycled coin left a visible copy")
		game.physics.next_drop = game.clock
		game.physics.add_coin()
		transition.sync_pieces()
		if not mirror.visible: return fail("Reused coin lost its copy")
		transition.stop()
		for i in 12: press(KEY_SPACE)
		if game.players[0].bet != 10: return fail("Space bypassed the bet limit")
		press(KEY_ENTER)
		if game.state != game.State.ROLLING: return fail("Enter did not start the throw")
		game.menu()
		if not game.physics.pending_drops.is_empty(): return fail("Menu kept queued drops")
		if classic:
			if game.fading_pieces or not game.physics.dice.is_empty() or not game.physics.coins.is_empty():
				return fail("Classic exit should clear the table immediately")
		else:
			game.view.update_travel(game.view.travel_duration*0.25)
			if not game.fading_pieces or game.physics.dice.is_empty() or game.physics.coins.is_empty():
				return fail("HD pieces disappeared before the UI faded")
			for body in game.physics.dice + game.physics.coins:
				var surface = body.get_node("Surface").material_override
				var contact = body.get_node("Contact").mesh.material
				for material in [surface,contact,game.art.materials.table,game.wax]:
					if not is_equal_approx(material.get_shader_parameter("piece_opacity"),game.ui.modulate.a):
						return fail("Piece or shadow opacity diverged from UI")
			game.view.update_travel(game.view.travel_duration*0.25)
			if game.fading_pieces or game.shadows.active or game.physics.spare_dice.size()!=5 or game.physics.spare_coins.size()!=40:
				return fail("Pieces or shadows survived the fade")
		await create_timer(2.5).timeout
		if game.physics.spare_coins.size() != 40 or not game.physics.pending_drops.is_empty():
			return fail("Cancelled keyboard bets left coins waiting to drop")
		game.queue_free()
		await process_frame
	print("Startup and music OK")
	quit()

func fail(message):
	push_error(message)
	quit(1)
