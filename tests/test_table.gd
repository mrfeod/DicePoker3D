extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	game.music.stop()
	game.set_classic(false)
	game.refresh()
	await process_frame
	var fire = game.get_node("Flame/Fire")
	var candle = game.get_node("Candle/MeshInstance3D")
	var original = preload("res://models/candle.obj")
	var modern = preload("res://models/candle_modern.obj")
	if candle.mesh != modern or candle.get_node("Projection").mesh != original:
		return fail("Candle mesh or classic shadow silhouette is wrong")
	var tip_local = Vector3.DOWN
	for vertex in modern.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if vertex.y > tip_local.y:
			tip_local = vertex
	var tip = candle.to_global(tip_local)
	if tip.distance_to(fire.global_position) > 0.06:
		return fail("Wick tip outside the flame base")
	if game.materials.table.get_shader_parameter("surface") != game.tex("table_texture_hd.png"):
		return fail("Modern table must use the HD boards")
	if game.classic_materials.table.get_shader_parameter("wood") != game.tex("table_texture_1.png"):
		return fail("Classic table must keep the original boards")
	if game.classic_materials.candle.albedo_texture != game.tex("wax_texture_1.png"):
		return fail("Classic candle must keep the original wax")
	if game.materials.candle.shader != preload("res://shaders/wax.gdshader"):
		return fail("Modern candle must use solid wax")
	for material in [game.materials.table, game.materials.dice, game.materials.coin]:
		var relief = material.get_shader_parameter("relief_map")
		var expected = material.get_shader_parameter("surface").get_size()
		if material == game.materials.table:
			expected *= 0.5
		if not relief or relief.get_size() != expected:
			return fail("Missing or mismatched relief map")
	if not game.candle_light.shadow_enabled or not (game.candle_light.shadow_caster_mask & candle.layers) or candle.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		return fail("Candle must cast its own shadow")
	for lit in [false,true]:
		var click = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = game.camera.unproject_position(game.flame.position)
		game._unhandled_input(click)
		game._process(0.1)
		if game.flame_level <= 0.0 or game.flame_level >= 1.0:
			return fail("Missing flame transition")
		if not lit:
			var fading = game.flame_level
			click.position = game.camera.unproject_position(game.flame.position)
			game._unhandled_input(click)
			game._process(0.04)
			if game.flame_level <= fading or game.flame_level >= 1.0:
				return fail("Relighting interrupted the fade abruptly")
			click.position = game.camera.unproject_position(game.flame.position)
			game._unhandled_input(click)
		game._process(0.4)
		if not lit:
			if game.melt <= 0.0 or game.melt >= 1.0:
				return fail("Missing residual wax heat")
			game._process(game.COOL_SECONDS)
			if game.wax.get_shader_parameter("melt") != 0.0:
				return fail("Wax did not solidify")
		await process_frame
		if fire.emitting != lit or game.flame.visible != lit or game.candle_light.visible != lit:
			return fail("Flame and light out of sync")
		if not game.get_node("WindowLight").visible or game.get_node("WindowLight").light_energy <= 0.0:
			return fail("Window light must stay on in HD")
		if game.die_faces.faces[0].atlas != (game.die_faces.LIT if lit else game.die_faces.UNLIT):
			return fail("Hand lighting out of sync")
		if (game.wax.get_shader_parameter("heat") > 0.0) != lit:
			return fail("Wax glow out of sync")
		if (game.materials.table.get_shader_parameter("heat") > 0.0) != lit:
			return fail("Table glow out of sync")
		if not lit:
			game.set_classic(true)
			if candle.mesh != original:
				return fail("Classic candle mesh not restored")
			if game.candle_light.visible or game.flame.visible:
				return fail("Style switch relit the candle")
			game.set_classic(false)
			if candle.mesh != modern:
				return fail("Modern candle mesh not restored")
	game.new_game()
	seed(42)
	for i in range(30):
		game.add_coin()
		var spawn = game.coins.back().position
		if spawn.x < -7 or spawn.x > -5 or spawn.z < -3 or spawn.z > -1 or not is_equal_approx(spawn.y,4+i*0.22):
			return fail("Unexpected coin spawn")
	game.set_classic(true)
	await create_timer(0.3).timeout
	if not game.coins[1].get_node("Surface").material_override is StandardMaterial3D:
		return fail("Delayed coin did not use classic material")
	var coin_shadow = game.coins[1].get_node("Surface/Projection")
	if not coin_shadow.visible or coin_shadow.mesh != game.meshes.coin:
		return fail("Delayed coin has no classic projection")
	if game.shadow_material.get_shader_parameter("source_position") != game.candle_light.position:
		return fail("Projection did not follow flame flicker")
	game.set_classic(false)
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
		if i == 0:
			var die = game.dice[0]
			var speed = die.linear_velocity
			game.set_classic(true)
			game.refresh()
			if game.rolling_who != 0 or die != game.dice[0] or speed != die.linear_velocity:
				return fail("Style switch interrupted throw")
			if die.get_node("Contact").visible or die.get_node("Surface").material_override != game.classic_materials.dice:
				return fail("In-flight die did not switch to classic graphics")
			var shadows = [coin_shadow,die.get_node("Surface/Projection"),candle.get_node("Projection")]
			for lit in [true,false,true]:
				game.dark = not lit
				game.update_candle()
				if die.get_node("Contact").mesh.material.get_shader_parameter("lit") != lit:
					return fail("Die shadow out of sync with flame")
				for shadow in shadows:
					if shadow.visible != lit or shadow.material_override != game.shadow_material:
						return fail("Classic projection out of sync with flame")
			game.set_classic(false)
			if shadows.any(func(shadow): return shadow.visible):
				return fail("Classic projections remained visible in modern mode")
			game.refresh()
			if not die.get_node("Contact").visible or die.get_node("Surface").material_override != game.materials.dice:
				return fail("Modern die material not restored")
		var ticks = 0
		while game.rolling_who != -1:
			if ticks > 240: return fail("Roll did not settle")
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
		if not game.roll_settled():
			return fail("Scored before the dice settled")
	if not woke or positions == game.coins.map(func(c): return c.position):
		return fail("No impact")
	for i in range(180):
		await process_frame
	if game.coins.any(func(c): return not c.sleeping):
		return fail("Coins still moving after impact")
	game.next_round()
	await process_frame
	# A slow, awake die used to pass the speed check and the 12 s timeout.
	game.roll(0,[0],game.generation)
	var balanced = game.dice[0]
	balanced.can_sleep = false
	balanced.position = Vector3(0,0.5,3)
	balanced.linear_velocity = Vector3.ZERO
	balanced.angular_velocity = Vector3.ZERO
	balanced.rotation = Vector3.ZERO
	await create_timer(12.5).timeout
	if game.rolling_who != 0 or not game.hands[0].is_empty():
		return fail("Timeout scored an awake die")
	balanced.can_sleep = true
	balanced.position = Vector3(0,0.67,3)
	balanced.rotation = Vector3(0,0,PI/4)
	await physics_frame
	balanced.sleeping = true
	var pose = balanced.transform
	await create_timer(0.18).timeout
	if game.rolling_who != 0 or not balanced.sleeping or not balanced.transform.is_equal_approx(pose):
		return fail("Moved or scored a resting die during the viewing pause")
	game.next_drop = game.clock+2.0
	game.add_coin()
	await create_timer(1.9).timeout
	if game.rolling_who != 0:
		return fail("Scored before the pending coin drop")
	await create_timer(4.0).timeout
	if game.rolling_who != -1 or game.hands[0].back() != game.top_value(balanced):
		return fail("Did not score the final resting face")
	game.next_round()
	await process_frame
	var previews = game.die_faces
	if previews.faces.size() != 6:
		return fail("Missing rendered faces")
	for i in range(6):
		var face = previews.faces[i]
		var tile = Vector2(i%3,floori(i/3.0)) * previews.TILE
		if face.atlas != previews.LIT or face.region.position != tile:
			return fail("Wrong 3D preview tile")
	game.state = "swap"
	game.hands = [[1,2,3,4,5],[6,5,4,3,2]]
	var normal = []
	for selection in [[],[0,1,2,3,4]]:
		game.selected = selection
		game.refresh()
		var count = 0
		var panel = Rect2()
		for child in game.ui.get_children():
			if child is TextureRect and child.texture == preload("res://assets/box_texture_hd.tres"):
				panel = child.get_rect()
			if child is TextureButton and child.texture_normal is AtlasTexture:
				var face = child.texture_normal
				var value = game.hands[floori(count/5.0)][count%5]
				if face != previews.faces[value-1]:
					return fail("Wrong face for hand value")
				var marked = count < 5 and count in selection
				if (child.self_modulate.r < 1.0) != marked:
					return fail("Incorrect selection tint")
				var rect = child.get_rect()
				if not is_equal_approx(rect.size.x,rect.size.y) or not Rect2(Vector2.ZERO,face.atlas.get_size()).encloses(face.region):
					return fail(str([rect,face.region,face.atlas.get_size()]))
				var center = panel.position + panel.size * Vector2(game.SLOT_X[count%5]/256.0,0.5)
				if not rect.get_center().is_equal_approx(center):
					return fail("HD die not centered")
				if selection.is_empty():
					normal.append([rect,face.region])
				elif normal[count] != [rect,face.region]:
					return fail("Face moved on selection")
				count += 1
		if count != 10:
			return fail("Missing dice buttons")
	for lit in [false,true]:
		var hand = game.hands.duplicate(true)
		game.dark = not lit
		game.update_candle()
		var atlas = previews.LIT if lit else previews.UNLIT
		if atlas.get_size() != Vector2(4,2)*previews.TILE:
			return fail("Unexpected hand atlas size")
		for row in range(2):
			var icon = [previews.coin,previews.pile][row]
			if icon.atlas != atlas or icon.region.position != Vector2(3,row)*previews.TILE:
				return fail("Money icon lighting or position changed")
			if game.ui.get_children().filter(func(c): return c is TextureRect and c.texture == icon).size() != 2:
				return fail("Money icon missing from a panel")
		var count = 0
		for child in game.ui.get_children():
			if child is TextureButton and child.texture_normal is AtlasTexture:
				var face = child.texture_normal
				if face.atlas != atlas or [child.get_rect(),face.region] != normal[count]:
					return fail("Candle changed hand geometry or used wrong atlas")
				if (child.self_modulate.r < 1.0) != (count < 5):
					return fail("Candle changed selection tint")
				count += 1
		if count != 10 or game.hands != hand: return fail("Candle changed hand")
	game.set_classic(true)
	game.refresh()
	var flat_count = 0
	for child in game.ui.get_children():
		if child is TextureButton and child.texture_normal is AtlasTexture:
			if child.get_rect() != normal[flat_count][0]:
				return fail("Switching graphics moved a die")
			var expected = "cube_texture_lock_1.png" if flat_count < 5 else "cube_texture_1.png"
			if child.texture_normal.atlas != game.tex(expected):
				return fail("Wrong classic face or selection")
			flat_count += 1
	if flat_count != 10 or not game.ui.has_node("GraphicsButton"):
		return fail("Incomplete classic interface")
	game.set_classic(false)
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
