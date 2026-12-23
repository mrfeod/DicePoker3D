extends SceneTree

# Exercise real settings actions without changing the player's settings file.
class TestSettings:
	var values = ConfigFile.new()
	func set_value(section, key, value): values.set_value(section,key,value)
	func get_value(section, key): return values.get_value(section,key)
	func save(_path: String) -> Error:
		return OK

func _initialize():
	run.call_deferred()

func run():
	var game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	game.music.stop()
	if game.ui.has_node("FullscreenButton") or not game.options.fullscreen.visible:
		return fail("Fullscreen must only appear inside settings on desktop")
	game.set_classic(true)
	game.refresh()
	var classic_pose = game.camera.transform
	game.new_game()
	if game.view.travelling or game.view.showing_menu or game.ui.modulate.a != 1.0 or not fits(game):
		return fail("Classic game must appear immediately")
	game.menu()
	if game.view.travelling or not game.view.showing_menu or game.ui.modulate.a != 1.0 or not game.camera.transform.is_equal_approx(classic_pose):
		return fail("Classic menu must appear immediately")
	game.set_classic(false)
	game.refresh()
	var menu_pose = game.camera.transform
	game.new_game()
	if game.view.travel_duration != game.view.TRAVEL_TIME or not game.camera.transform.is_equal_approx(menu_pose):
		return fail("Starting the game jumped the camera")
	game.view.update_travel(game.view.TRAVEL_TIME*0.25)
	if game.camera.transform.is_equal_approx(menu_pose) or not game.view.showing_menu or not is_equal_approx(game.ui.modulate.a,0.5):
		return fail("Menu did not fade during camera departure")
	game.view.update_travel(game.view.TRAVEL_TIME*0.25)
	if game.ui.modulate.a != 0.0 or game.view.showing_menu:
		return fail("Visible interface swap")
	game.view.update_travel(game.view.TRAVEL_TIME*0.25)
	if not is_equal_approx(game.ui.modulate.a,0.5):
		return fail("Game controls did not fade in")
	game.view.update_travel(game.view.TRAVEL_TIME)
	if game.view.travelling or game.ui.modulate.a != 1.0 or not fits(game):
		return fail("Camera failed to arrive at the table")
	seed(12)
	for i in range(10): game.physics.add_coin()
	await create_timer(4.0).timeout
	game.physics.roll(0,range(5),game.generation)
	var bodies = game.physics.dice.duplicate()
	for size in [Vector2i(960,540),Vector2i(360,780),Vector2i(1280,360),Vector2i(640,640),Vector2i(650,640),Vector2i(360,780)]:
		root.size = size
		await process_frame
		if game.physics.dice != bodies or game.rolling_who != 0:
			return fail("Resize interrupted the roll")
		if not fits(game):
			return fail("Table outside play area at %s" % size)
	while game.rolling_who != -1:
		await process_frame
		if not fits(game): return fail("Clipped die during roll")
	game.players[0].hand = [1,2,3,4,5]
	game.players[1].hand = [6,5,4,3,2]
	game.selected = [1,3]
	var toolbar_rects = {}
	for state in [game.State.SWAP,game.State.RESULT,game.State.MENU]:
		game.state = state
		game.refresh()
		for size in [Vector2i(320,568),Vector2i(390,844),Vector2i(540,600),Vector2i(768,768),Vector2i(800,600),Vector2i(840,600),Vector2i(800,480),Vector2i(1920,1080),Vector2i(3840,2160),Vector2i(1280,360)]:
			root.size = size
			await process_frame
			if root.get_visible_rect().size != Vector2(size):
				return fail("Viewport did not resize to %s" % size)
			if game.ui.has_node("FullscreenButton") or not game.options.fullscreen.visible:
				return fail("Fullscreen must only appear inside settings")
			var hd_rects = {}
			for child in game.ui.get_children():
				if child.visible: hd_rects[child.name] = child.get_global_rect()
			game.set_classic(true)
			game.refresh()
			for key in hd_rects:
				var node = game.ui.get_node(NodePath(key))
				if not node.visible or not node.get_global_rect().is_equal_approx(hd_rects[key]):
					return fail("Style moved %s at %s in %s" % [key,size,state])
			game.set_classic(false)
			game.refresh()
			if state == game.State.SWAP:
				var hand = game.hud.controls.frame0.get_global_rect()
				if size.y >= 1.7*size.x:
					if not is_equal_approx(hand.end.y,float(size.y)):
						return fail("Portrait hand not anchored to bottom")
				for who in 2:
					var panel = game.hud.controls["frame"+str(who)].get_global_rect()
					for key in ["Money","Bet","balance_icon","bet_icon"]:
						var counter = game.hud.controls[key+str(who)].get_global_rect()
						if counter.position.x < panel.end.x or absf(counter.get_center().y-panel.get_center().y) > panel.size.y/2:
							return fail("Counter must stay beside its hand: " + key)
				if size.x >= 1920 and size.y >= 1080 and hand.size.y < 180.0:
					return fail("Desktop hand too small at %s" % size)
				var rate = game.hud.controls.Rate.get_global_rect()
				var roll = game.hud.controls.Throw.get_global_rect()
				if hand.size.y > 216.1 or hand.intersects(rate) or hand.intersects(roll):
					return fail("Hand size or action placement at %s" % size)
			if state == game.State.RESULT:
				var scroll = game.hud.controls.ResultScroll
				var area = scroll.get_global_rect()
				var panel_height = game.hud.controls.frame0.size.y
				if scroll.stretch_mode != TextureButton.STRETCH_SCALE or not is_equal_approx(area.size.aspect(),4.0/3.0):
					return fail("Result artwork stretched at %s" % size)
				if size.x >= 1.5*size.y and absf(area.size.y-(size.y-2.0*panel_height)) > 0.1:
					return fail("Scroll left unused space between hands at %s" % size)
				if size.y >= 1.7*size.x and absf(area.size.x-size.x) > 0.1:
					return fail("Portrait scroll did not fill the available width at %s" % size)
			var toolbar = []
			var side = game.ui.get_node("GraphicsButton").size.x
			for child in game.ui.get_children():
				if not child.visible: continue
				var rect = child.get_rect()
				if child is TextureButton and rect.size == Vector2.ONE*side and rect.position.y < 2*side:
					if rect.end.x != size.x or rect.position.y not in [0.0,side]:
						return fail("Settings must stack at the upper right")
					toolbar.append(rect)
				elif rect.position.y < side and rect.end.x > size.x-side:
					return fail("Control overlaps the top settings button")
			if toolbar.size() != 2 or toolbar != toolbar_rects.get(size, toolbar):
				return fail("Toolbar moved at %s in %s" % [size,state])
			toolbar_rects[size] = toolbar
			var buttons = []
			for child in game.ui.get_children():
				if not child.visible: continue
				var rect = child.get_rect()
				if not root.get_visible_rect().grow(0.1).encloses(rect):
					return fail("Clipped control at %s in %s" % [size,state])
				if child is BaseButton:
					for other in buttons:
						if rect.grow(-0.1).intersects(other):
							return fail("Buttons overlap at %s in %s" % [size,state])
					buttons.append(rect)
			if state == game.State.SWAP and (game.selected != [1,3] or not fits(game)):
				return fail("Invalid hand or framing at %s" % size)
			var hit = game.candle.flame_rect()
			var wick = game.camera.unproject_position(game.get_node("Flame/Fire").global_position)
			if hit.size.x < 48.0 or hit.size.y < 48.0 or not hit.has_point(wick):
				return fail("Flame target misses the wick at %s" % size)
			if state == game.State.SWAP:
				var click = InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = true
				click.position = game.camera.unproject_position(game.flame.position)
				var was_dark = game.candle.dark
				game._unhandled_input(click)
				if was_dark == game.candle.dark: return fail("Candle missed at %s" % size)
	game.config = TestSettings.new()
	game.state = game.State.SWAP
	game.refresh()
	var slot = game.hud.controls.Hand0Slot1
	var raised = slot.get_node("RaisedFace")
	game.toggle_graphics()
	if not raised.visible or raised.position.y >= 0.0:
		return fail("Selected die snapped down before the return animation")
	game.transition.advance(0.05)
	if game.transition.phase != 0.0:
		return fail("Classic appeared before selected dice returned to their slots")
	for frame in 180:
		await process_frame
		if game.transition.phase > 0.0 and (raised.visible or slot.self_modulate.a != 1.0):
			return fail("A raised die remained visible during the Classic blend")
		if not game.transition.active: break
	if not game.render_classic or game.selected != [1,3] or not raised.position.is_zero_approx():
		return fail("Returning dice changed the hand or left the artwork offset")
	game.toggle_graphics()
	var saw_partial_lift = false
	for frame in 180:
		await process_frame
		if game.transition.active:
			if raised.visible: return fail("Die lifted before HD was visible")
			continue
		if raised.visible and raised.scale.x > 1.0 and raised.scale.x < 1.115:
			saw_partial_lift = true
		if game.hud.lift_tweens.is_empty(): break
	if not saw_partial_lift or not raised.visible or not is_equal_approx(raised.scale.x,1.115) or game.selected != [1,3]:
		return fail("Selected dice did not lift smoothly after returning to HD")
	game.state = game.State.RESULT
	game.refresh()
	var previous_style = game.classic
	await tap(game.hud.controls.GraphicsButton)
	if game.state != game.State.RESULT or game.classic == previous_style:
		return fail("Graphics tap must only switch graphics")
	if not game.transition.active or game.transition.diagonal or not game.transition.hud:
		return fail("The result screen needs a live full-frame blend")
	await tap(game.hud.controls.GraphicsButton)
	var candle_before = game.candle.dark
	for point in [Vector2(3,root.size.y/2),game.hud.controls.ResultScroll.get_global_rect().get_center(),game.hud.controls.Rate.get_global_rect().get_center(),game.candle.flame_rect().get_center()]:
		game.state = game.State.RESULT
		game.refresh()
		await click_at(point)
		if game.state != game.State.BET or game.candle.dark != candle_before:
			return fail("Result click failed at %s" % point)
	game.state = game.State.RESULT
	game.refresh()
	await tap(game.hud.controls.Throw)
	if game.state != game.State.BET: return fail("Tap on disabled throw must only dismiss")
	game.state = game.State.RESULT
	game.refresh()
	# All menu, gameplay, result and settings controls have now been created.
	var buttons = game.ui.get_children() + game.options.get_children()
	game._input(InputEventScreenTouch.new())
	await process_frame
	for b in buttons:
		if b is TextureButton and b.texture_hover != null:
			return fail("Touch sprite hover: " + str(b.name))
		if b is Button and (b.get_theme_color("font_hover_color") != Color.WHITE or b.get_theme_color("font_focus_color") != Color.WHITE):
			return fail("Touch text highlight: " + str(b.name))
	game._input(InputEventMouseMotion.new())
	for b in buttons:
		if b is TextureButton and b.texture_hover != b.texture_pressed:
			return fail("Missing mouse sprite hover: " + str(b.name))
		if b is Button and not b.toggle_mode and b.get_theme_color("font_hover_color") == Color.WHITE:
			return fail("Missing mouse text hover: " + str(b.name))
	var letter = InputEventKey.new()
	letter.keycode = KEY_A
	letter.pressed = true
	root.push_input(letter)
	if game.state != game.State.BET: return fail("Any key should dismiss the result")
	game.state = game.State.MENU
	game.refresh()
	game.new_game()
	game.view.update_travel(game.view.TRAVEL_TIME*0.7)
	var midway = game.camera.transform
	var mode = root.mode
	var escape = InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	game._unhandled_input(escape)
	if game.state != game.State.MENU or game.quitting or root.mode != mode:
		return fail("Escape must return to menu without changing window mode")
	if not game.camera.transform.is_equal_approx(midway):
		return fail("Reversing the transition jumped the camera")
	game.view.update_travel(game.view.TRAVEL_TIME*0.45)
	if not game.view.showing_menu or not is_equal_approx(game.ui.modulate.a,0.5):
		return fail("Return to menu did not fade in")
	game.view.update_travel(game.view.TRAVEL_TIME)
	if game.view.travelling or game.view.travel != 0.0 or game.ui.modulate.a != 1.0:
		return fail("Menu transition did not finish")
	# A rear view needs more time. Bound the visible yaw on both legs.
	game.view.orbit = PI
	game.refresh()
	var rear = game.camera.basis
	for entering in [true,false]:
		if entering: game.new_game()
		else: game.menu()
		if game.view.travel_duration <= game.view.TRAVEL_TIME:
			return fail("Rear view needs a slower orbit")
		var previous = game.camera.basis.z
		for frame in 300:
			game.view.update_travel(1.0/60.0)
			var current = game.camera.basis.z
			var yaw = Vector2(previous.x,previous.z).angle_to(Vector2(current.x,current.z))
			if absf(yaw)*60 > game.view.MAX_TURN_RATE+0.001:
				return fail("Camera turn exceeded its speed limit")
			previous = current
			if not game.view.travelling: break
		if game.view.travelling or (entering and not fits(game)):
			return fail("Long transition missed its destination")
	if not game.camera.basis.is_equal_approx(rear):
		return fail("Return lost the menu angle")
	game.config = TestSettings.new()
	var graphics = game.hud.controls.GraphicsButton
	for sprite in [graphics.texture_normal,graphics.material.get_shader_parameter("hd")]:
		if not sprite.get_image().has_mipmaps(): return fail("Missing graphics button mipmaps")
	if graphics.is_processing(): return fail("Die should be still before hover")
	graphics.mouse_entered.emit()
	if not graphics.is_processing(): return fail("Die did not animate on hover")
	game._input(InputEventScreenTouch.new())
	if graphics.is_processing(): return fail("Touch kept cursor preview active")
	game._input(InputEventMouseMotion.new())
	graphics.mouse_exited.emit()
	if graphics.is_processing() or graphics.phase != 0.0: return fail("Hover left a moving die")
	var style = game.classic
	var hotkey = InputEventKey.new()
	hotkey.pressed = true
	hotkey.physical_keycode = KEY_G
	root.push_input(hotkey)
	if style == game.classic: return fail("Physical G failed to switch graphics")
	var mix = game.transition
	if not mix.active or not mix.diagonal or mix.world_3d == game.get_world_3d():
		return fail("Menu transition requires a separate classic view and diagonal wipe")
	game._process(mix.MENU_SECONDS * 0.5)
	if not is_equal_approx(mix.phase,0.5): return fail("Menu wipe missed midpoint")
	root.push_input(hotkey)
	if not is_equal_approx(mix.phase,0.5) or game.classic != style:
		return fail("Reversing the wipe caused a jump")
	game._process(mix.MENU_SECONDS)
	if mix.active or mix.overlay.visible or mix.render_target_update_mode != SubViewport.UPDATE_DISABLED:
		return fail("Classic viewport still rendering after transition")
	await tap(graphics)
	if graphics.material.get_shader_parameter("classic") != game.classic: return fail("Die split did not follow graphics mode")
	if graphics.is_processing(): return fail("Touch left the die animating")
	await tap(graphics)
	if graphics.material.get_shader_parameter("classic") != game.classic: return fail("Die split did not follow graphics mode")
	var hover = InputEventMouseMotion.new()
	hover.position = graphics.get_global_rect().get_center()
	hover.global_position = hover.position
	root.push_input(hover,true)
	if not graphics.is_processing(): return fail("Mouse did not restart die animation after touch")
	var audio = game.music_enabled
	await tap(game.hud.controls.MenuSettings)
	if not game.options.visible or game.ui.visible or game.music_enabled != audio:
		return fail("Notes must open settings without toggling music")
	var back = game.options.back
	var cursor = InputEventMouseMotion.new()
	for item in [game.options.music,game.options.fullscreen,back]:
		cursor.position = item.get_global_rect().get_center()
		cursor.global_position = cursor.position
		root.push_input(cursor,true)
		if not game.options.highlighted(item): return fail("Missing settings hover")
		if item.toggle_mode:
			var checked = item.button_pressed
			for enabled in [false,true]:
				item.set_pressed_no_signal(enabled)
				item.queue_redraw()
				await process_frame
				await process_frame
				if item.self_modulate != game.options.RED: return fail("Switch row missing hover")
				for state in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color","font_focus_color"]:
					if item.get_theme_color(state) != Color.WHITE: return fail("Separate switch caption tint")
			item.set_pressed_no_signal(checked)
	var hover_color = back.get_theme_color("font_hover_color")
	game._input(InputEventScreenTouch.new())
	if back.get_theme_color("font_hover_color") != Color.WHITE:
		return fail("Touch left settings highlighted")
	game._input(InputEventMouseMotion.new())
	if back.get_theme_color("font_hover_color") != hover_color:
		return fail("Mouse hover did not return")
	var was_dark = game.candle.dark
	await click_at(game.candle.flame_rect().get_center())
	if game.candle.dark == was_dark or not game.options.visible:
		return fail("Settings blocked the candle")
	await click_at(game.candle.flame_rect().get_center())
	if game.candle.dark != was_dark: return fail("Cannot relight candle in settings")
	var menu_pixels = game.hud.controls.Menu0.get_theme_font_size("font_size")
	var top = back.get_theme_font("font").spacing_top
	var settings_pixels = back.get_theme_font_size("font_size")
	var language = game.lang
	var change = InputEventKey.new()
	change.keycode = KEY_L
	change.pressed = true
	root.push_input(change)
	if top != back.get_theme_font("font").spacing_top: return fail("Language moved the baseline")
	if menu_pixels != game.hud.controls.Menu0.get_theme_font_size("font_size") or settings_pixels != back.get_theme_font_size("font_size"):
		return fail("Language changed menu font size")
	if game.lang == language or not game.options.visible:
		return fail("Language shortcut dismissed settings or did not switch")
	await tap(game.options.flags[0 if language == "ru" else 1])
	if game.lang != language or game.config.get_value("game","language") != language:
		return fail("Language flag failed to restore the original language")
	await tap(game.options.music)
	if game.options.music.self_modulate != Color.WHITE: return fail("Switch stayed red after touch")
	if game.music_enabled == audio or game.options.music.button_pressed != game.music_enabled:
		return fail("Music checkbox out of sync")
	hotkey.physical_keycode = KEY_M
	root.push_input(hotkey)
	if game.music_enabled != audio or game.options.music.button_pressed != audio:
		return fail("Music shortcut left checkbox out of sync")
	game.music.stop()
	await tap(game.options.back)
	if game.options.visible or not game.ui.visible: return fail("Back click ignored")
	await tap(game.hud.controls.Menu0)
	if game.state != game.State.BET: return fail("New game click ignored")
	game.view.update_travel(10)
	game.menu()
	game.view.update_travel(10)
	await tap(game.hud.controls.MenuSettings)
	if not game.options.visible: return fail("Could not reopen settings")
	game._unhandled_input(escape)
	if game.options.visible or not game.ui.visible or game.quitting:
		return fail("Escape must dismiss settings before quitting")
	escape.echo = true
	game._unhandled_input(escape)
	if game.quitting: return fail("Holding Escape quit the game")
	escape.echo = false
	game._unhandled_input(escape)
	if not game.quitting: return fail("Escape in menu did not quit")
	print("Resize and Escape OK")

# A real click spans frames. Calling pressed.emit() misses focus-loss bugs.
func tap(button: BaseButton):
	var point = button.get_global_rect().get_center()
	for down in [true,false]:
		var touch = InputEventScreenTouch.new()
		touch.position = point
		touch.pressed = down
		if down: root.push_input(touch,true)
		if down:
			var move = InputEventMouseMotion.new()
			move.position = point
			move.global_position = point
			move.device = InputEvent.DEVICE_ID_EMULATION
			root.push_input(move,true)
		var mouse = InputEventMouseButton.new()
		mouse.device = InputEvent.DEVICE_ID_EMULATION
		mouse.position = point
		mouse.global_position = point
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		root.push_input(mouse,true)
		if down and button.name == "GraphicsButton" and not button.is_processing():
			fail("Missing die press animation")
		if down and button is Button and button.toggle_mode and not button.get_parent().highlighted(button):
			fail("Missing switch press highlight")
		if not down: root.push_input(touch,true)
		await process_frame
		await process_frame
	if button.has_focus() or button.is_hovered() or root.gui_get_hovered_control() is BaseButton:
		fail("Tap retained focus or hover on " + str(button.name))

func click(button: BaseButton):
	await click_at(button.get_global_rect().get_center())

func click_at(point: Vector2):
	var motion = InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion,true)
	for down in [true,false]:
		var event = InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)
		await process_frame
		await process_frame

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
		for coin in game.physics.coins:
			if not frame.has_point(game.camera.unproject_position(coin.position)): return false
	for die in game.physics.dice:
		for i in range(8):
			var corner = AABB(-Vector3.ONE*0.5,Vector3.ONE).get_endpoint(i)
			var point = game.camera.unproject_position(die.global_transform*corner)
			if not frame.has_point(point): return false
	return true

func fail(message):
	push_error(message)
	quit(1)
