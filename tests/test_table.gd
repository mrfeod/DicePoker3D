extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	game.music.stop()
	game.set_classic(true)
	var classic_die = game.physics.make_die(Vector3(0,0.5,0))
	var wax = game.get_node("Candle/MeshInstance3D")
	var cylinder = game.get_node("Candle/CollisionShape3D").shape
	if wax.scale != Vector3.ONE*4.0 or absf(wax.mesh.get_aabb().size.y-1.000062) > 0.00001 or not is_equal_approx(cylinder.radius,0.525) or cylinder.height != 4.0:
		return fail("Classic candle must match the original four-unit model and 1.05 diameter collider")
	if classic_die.surface.scale != Vector3.ONE or game.physics.dice_shape.size != Vector3.ONE:
		return fail("Original dice must retain their unit scale and collision size")
	var jitter = []
	for fps in [30,60,144]:
		game.candle.flicker_rng.seed = 417
		game.candle.flicker_elapsed = 0.0
		for tick in fps: game._process(1.0/fps)
		jitter.append(game.candle_light.position)
	if jitter[0] != jitter[1] or jitter[1] != jitter[2] or jitter[0] == game.flame.position:
		return fail("Classic flicker depends on rendering FPS")
	game.set_classic(false)
	if classic_die.get_node("Contact").mesh.material.get_shader_parameter("source_position") != game.flame.position:
		return fail("Contact shadow retained classic flame height")
	classic_die.free()
	game.refresh()
	await process_frame
	var fire = game.get_node("Flame/Fire")
	var candle = game.get_node("Candle/MeshInstance3D")
	var original = preload("res://models/candle.obj")
	var modern = preload("res://models/candle_modern.obj")
	if candle.mesh != modern or candle.get_node("Projection").mesh != original:
		return fail("Candle mesh or classic shadow silhouette is wrong")
	var tip_local = Vector3.DOWN
	var joint_ends = [false,false]
	var candle_arrays = modern.surface_get_arrays(0)
	for i in candle_arrays[Mesh.ARRAY_VERTEX].size():
		var uv = candle_arrays[Mesh.ARRAY_TEX_UV][i]
		var vertex = candle_arrays[Mesh.ARRAY_VERTEX][i]
		if vertex.y < -0.5:
			var point = candle.to_global(vertex)
			var joint_x = 50.0 - 40.0*2306/2048
			if absf(point.x-joint_x) < 0.02 and point.y < -0.17:
				joint_ends[int(point.z > candle.global_position.z)] = true
		if uv.x < 0.88 or uv.y < 0.87: continue
		if vertex.y > tip_local.y:
			tip_local = vertex
	if false in joint_ends:
		return fail("Wax must reach the bottom of the joint on both sides")
	var tip = candle.to_global(tip_local)
	# The flame starts below the tip, partway up the exposed wick.
	var offset = tip-fire.global_position
	if Vector2(offset.x,offset.z).length() > 0.06 or offset.y < 0.10 or offset.y > 0.18:
		return fail("Wick tip outside the flame base")
	if game.art.materials.table.get_shader_parameter("surface") != game.tex("table_texture_hd.png"):
		return fail("Modern table must use the HD boards")
	var table = game.get_node("Table/MeshInstance3D")
	var flat = preload("res://models/table.obj")
	if table.mesh != preload("res://models/table_hd.res"):
		return fail("Missing HD table geometry")
	var bounds = table.mesh.get_aabb()
	if absf(bounds.end.y) > 0.001 or bounds.position.y > -0.1:
		return fail("HD joints must recess below the play surface")
	var boards = table.mesh.surface_get_arrays(0)
	var vertices = boards[Mesh.ARRAY_VERTEX]
	var normals = boards[Mesh.ARRAY_NORMAL]
	var coords = boards[Mesh.ARRAY_TEX_UV]
	for i in vertices.size():
		if normals[i].y <= 0.0:
			return fail("Inverted HD board normal")
	# Adjacent strips may have different densities. Only the outer rim can
	# have an edge belonging to just one triangle.
	var indices = boards[Mesh.ARRAY_INDEX]
	var edges = {}
	for i in range(0,indices.size(),3):
		for j in 3:
			var a = indices[i+j]
			var b = indices[i+(j+1)%3]
			var edge = Vector2i(mini(a,b),maxi(a,b))
			edges[edge] = edges.get(edge,0)+1
	for edge in edges:
		if edges[edge] == 2:
			continue
		var mid = (vertices[edge.x]+vertices[edge.y])*0.5
		if edges[edge] != 1 or (absf(mid.x) < bounds.end.x and absf(mid.z) < bounds.end.z):
			return fail("Crack or overlapping triangles in the HD table")
	# Project the original OBJ corners onto the baked grid's UV mapping.
	var original_table = flat.surface_get_arrays(0)
	for i in original_table[Mesh.ARRAY_VERTEX].size():
		var corner = vertices.find(original_table[Mesh.ARRAY_VERTEX][i])
		if corner < 0 or coords[corner].distance_to(original_table[Mesh.ARRAY_TEX_UV][i]) > 0.001:
			return fail("HD table must preserve the original texture placement")
	if game.art.classic_materials.table.get_shader_parameter("wood") != game.tex("table_texture_1.png"):
		return fail("Classic must use the original Premium wood")
	if game.art.classic_materials.candle.get_shader_parameter("surface") != game.tex("wax_texture_1.png"):
		return fail("Classic candle must keep the original wax")
	if game.art.materials.candle.shader != preload("res://shaders/wax.gdshader"):
		return fail("Modern candle must use solid wax")
	for param in ["detail_map","transmission_map"]:
		var baked = game.wax.get_shader_parameter(param)
		if not baked or baked.get_size() != Vector2(512,512):
			return fail("Missing baked wax " + param)
	var window_map = game.wax.get_shader_parameter("window_map")
	if window_map != preload("res://assets/wax_window.png") or window_map.get_size() != Vector2(1024,1024):
		return fail("Missing 1K runtime candle lighting")
	var bounce = game.wax.get_shader_parameter("bounce_map")
	if bounce != preload("res://assets/wax_bounce.png") or bounce.get_size() != Vector2(512,512):
		return fail("Missing baked wax ambient and reflected light")
	var window = game.get_node("WindowLight")
	var sun = candle.global_basis.inverse() * window.global_basis.z
	var expected_sun = Basis.from_euler(Vector3(-0.73,-0.65-0.872665,0)).z
	if sun.normalized().distance_to(expected_sun) > 0.001:
		return fail("Window direction changed. Update and rerun tools/bake_window.py")
	for material in [game.art.materials.table, game.art.materials.dice, game.art.materials.coin]:
		var relief = material.get_shader_parameter("relief_map")
		var expected = material.get_shader_parameter("surface").get_size()
		if material == game.art.materials.table:
			expected *= 0.5
		if material == game.art.materials.dice:
			expected = Vector2(1024,1024)
		if not relief or relief.get_size() != expected:
			return fail("Missing or mismatched relief map")
	if game.candle_light.shadow_enabled or game.get_node("WindowLight").shadow_enabled or candle.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		return fail("HD lights must use baked candle shadows")
	for mat in game.art.dice_materials + [game.art.materials.coin,game.art.materials.table]:
		if mat.get_shader_parameter("candle_depth") != preload("res://assets/candle_depth.png"):
			return fail("Missing static occlusion on HD receiver")
	if game.get_node("ClassicLight").shadow_enabled or game.transition.light.shadow_enabled:
		return fail("Classic mode must use projected shadows only")
	var cache = game.shadows
	var test_die = game.physics.make_die(Vector3(1,0.5,1))
	cache.sync([test_die],[],true)
	var draws = cache.draws
	cache.sync([test_die],[],true)
	if not cache.active or cache.draws != draws or cache.batches[0].visible_instance_count != 2:
		return fail("Stationary die must reuse both shadow views")
	for frame in 8:
		cache.tick([test_die],[])
	if not cache.cached or cache.table_draws != 1:
		return fail("Resting shadows must be filtered once")
	cache.invalidate()
	cache.tick([test_die],[])
	if not cache.cached or cache.draws != draws or cache.table_draws != 1:
		return fail("Sleep without movement must preserve cached shadows")
	test_die.freeze = true
	test_die.position.y += 1.0
	test_die.get_node("Surface").force_update_transform()
	cache.tick([test_die],[])
	if cache.cached or cache.draws != draws+1:
		return fail("Moving die must refresh shadow views")
	for lit in [false,true]:
		game.candle.dark = not lit
		game.candle.tick(1.0)
		cache.tick([test_die],[])
		if cache.fire_enabled != lit or cache.batches[0].visible_instance_count != (2 if lit else 1):
			return fail("Shadow passes did not follow the flame")
		if cache.cached: return fail("Light change reused stale shadows")
		for i in 6: cache.tick([test_die],[])
		if not cache.cached: return fail("Shadows did not settle after light change")
	cache.sync([],[],true)
	test_die.free()
	if cache.active:
		return fail("Stale shadows on empty table")
	for i in 60:
		var previous_light = game.candle_light.position
		game._process(1.0/60.0)
		var motion = previous_light.distance_to(game.candle_light.position)
		if motion <= 0.0 or motion > 0.004:
			return fail("HD flame shadow stalled or jumped")
		var pos = game.candle_light.position
		if game.candle.hd_flame != Vector4(pos.x,pos.y,pos.z,game.art.contact_level):
			return fail("Shared light detached from flame")
	for lit in [false,true]:
		var click = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = game.camera.unproject_position(game.flame.position)
		game._unhandled_input(click)
		game._process(0.1)
		if game.candle.flame_level <= 0.0 or game.candle.flame_level >= 1.0:
			return fail("Missing flame transition")
		if game.art.contact_level <= 0.0 or game.art.contact_level >= 1.0:
			return fail("Contact shadow did not fade with the flame")
		for mat in [game.die_faces.icons,game.die_faces.frame,game.die_faces.backing]:
			if not is_equal_approx(mat.get_shader_parameter("flame_level"),game.art.contact_level):
				return fail("HD coins, hand and pip highlights must fade with the flame")
		if not lit:
			var fading = game.candle.flame_level
			click.position = game.camera.unproject_position(game.flame.position)
			game._unhandled_input(click)
			game._process(0.04)
			if game.candle.flame_level <= fading or game.candle.flame_level >= 1.0:
				return fail("Relighting interrupted the fade abruptly")
			click.position = game.camera.unproject_position(game.flame.position)
			game._unhandled_input(click)
		game._process(0.4)
		if lit and game.wax.get_shader_parameter("ember") != 1.0:
			return fail("Burning wick should return to full heat")
		if not lit:
			var ember = game.wax.get_shader_parameter("ember")
			if ember <= 0.0 or ember >= 1.0:
				return fail("Extinguished wick should retain some heat")
			game._process(0.5)
			if game.wax.get_shader_parameter("ember") >= ember:
				return fail("Wick did not cool")
			game._process(game.candle.EMBER_SECONDS)
			if game.wax.get_shader_parameter("ember") != 0.0:
				return fail("Ember outlasted its cooling interval")
			if game.candle.melt <= 0.0 or game.candle.melt >= 1.0:
				return fail("Missing residual wax heat")
			var remaining = game.candle.COOL_SECONDS-0.4-0.5-game.candle.EMBER_SECONDS
			game._process(remaining-game.candle.SET_SECONDS)
			if game.candle.melt < 0.9:
				return fail("Wax lost its shine too soon")
			game._process(game.candle.SET_SECONDS*0.5)
			if game.candle.melt < 0.35 or game.candle.melt > 0.6:
				return fail("Wax should set mostly in the final seconds")
			game._process(game.candle.SET_SECONDS*0.5)
			if game.wax.get_shader_parameter("melt") != 0.0:
				return fail("Wax did not solidify")
		await process_frame
		if fire.is_visible_in_tree() != lit or game.flame.visible != lit or game.candle_light.visible != lit:
			return fail("Flame and light out of sync")
		if not game.get_node("WindowLight").visible or game.get_node("WindowLight").light_energy <= 0.0:
			return fail("Window light must stay on in HD")
		if game.die_faces.level != float(lit):
			return fail("Hand lighting out of sync")
		if (game.wax.get_shader_parameter("heat") > 0.0) != lit:
			return fail("Wax glow out of sync")
		if (game.candle.hd_flame.w > 0.0) != lit:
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
		game.physics.add_coin()
		var spawn = game.physics.coins.back().position
		if spawn.x < -7 or spawn.x > -5 or spawn.z < -3 or spawn.z > -1 or not is_equal_approx(spawn.y,4+i*0.22):
			return fail("Unexpected coin spawn")
	game.set_classic(true)
	await create_timer(0.3).timeout
	if table.mesh != preload("res://models/table_hd.res"):
		return fail("Board geometry must stay fixed across styles")
	if game.physics.coins[1].get_node("Surface").material_override != game.art.classic_materials.coin:
		return fail("Delayed coin did not use classic material")
	var coin_shadow = game.physics.coins[1].get_node("Surface/Projection")
	if not coin_shadow.visible or coin_shadow.mesh != game.art.meshes.coin:
		return fail("Delayed coin has no classic projection")
	if game.art.shadow_material.get_shader_parameter("source_position") != game.candle_light.position:
		return fail("Projection did not follow flame flicker")
	game.set_classic(false)
	for i in range(420):
		await process_frame
	for coin in game.physics.coins:
		if not coin.sleeping or coin.position.y < 0 or coin.position.y > 3:
			return fail(str([coin.position,coin.linear_velocity,coin.angular_velocity]))
	var woke = false
	var positions = game.physics.coins.map(func(c): return c.position)
	for i in range(20):
		var slots = range(5-i%5)
		if i == 19: slots = [3]
		var player = 1 if i == 19 else 0
		var ids = game.players[player].die_ids.duplicate()
		game.physics.roll(player,slots,game.generation)
		for index in range(game.physics.dice.size()):
			var die = game.physics.dice[index]
			if die.get_node("Surface").material_override != game.art.dice_materials[ids[slots[index]]]:
				return fail("Wrong marble pattern on thrown die")
			if not is_equal_approx(die.position.y,4.0+0.2*index):
				return fail("Unexpected release height")
			if die.angular_velocity.length() > 11.01 or die.linear_velocity.length() > 9.1:
				return fail("Excessive launch speed")
		if i == 0:
			var die = game.physics.dice[0]
			var speed = die.linear_velocity
			game.set_classic(true)
			game.refresh()
			if game.rolling_who != 0 or die != game.physics.dice[0] or speed != die.linear_velocity:
				return fail("Style switch interrupted throw")
			if die.get_node("Contact").visible or die.get_node("Surface").material_override != game.art.classic_materials.dice:
				return fail("In-flight die did not switch to classic graphics")
			var shadows = [coin_shadow,die.get_node("Surface/Projection"),candle.get_node("Projection")]
			for lit in [true,false,true]:
				game.candle.dark = not lit
				game.candle.update_candle()
				if die.get_node("Contact").mesh.material.get_shader_parameter("flame_level") != float(lit):
					return fail("Die shadow out of sync with flame")
				for shadow in shadows:
					if shadow.visible != lit or shadow.material_override != game.art.shadow_material:
						return fail("Classic projection out of sync with flame")
			game.set_classic(false)
			if shadows.any(func(shadow): return shadow.visible):
				return fail("Classic projections remained visible in modern mode")
			game.refresh()
			if not die.get_node("Contact").visible or die.get_node("Surface").material_override != game.art.materials.dice:
				return fail("Modern die material not restored")
		var ticks = 0
		while game.rolling_who != -1:
			if ticks > 240: return fail("Roll did not settle")
			await process_frame
			ticks += 1
			woke = woke or game.physics.coins.any(func(c): return not c.sleeping)
			for die in game.physics.dice:
				var p = die.position
				if p.x < -8 or p.x > 3 or p.z < -4 or p.z > 10 or p.y < 0 or p.y > 6:
					return fail(str(p))
				for corner in range(8):
					var local = AABB(-Vector3.ONE*0.5,Vector3.ONE).get_endpoint(corner)
					var screen = game.camera.unproject_position(die.global_transform * local)
					if not root.get_visible_rect().has_point(screen):
						return fail(str(screen))
		for j in slots.size():
			var sorted_index = game.players[player].die_ids.find(ids[slots[j]])
			if sorted_index < 0 or game.players[player].hand[sorted_index] != game.physics.top_value(game.physics.dice[j]):
				return fail("Sorting separated the face from its marble pattern")
		if not game.physics.roll_settled():
			return fail("Scored before the dice settled")
	if not woke or positions == game.physics.coins.map(func(c): return c.position):
		return fail("No impact")
	for i in range(180):
		await process_frame
	if game.physics.coins.any(func(c): return not c.sleeping):
		return fail("Coins still moving after impact")
	game.next_round()
	await process_frame
	# The same pose must tip the same way without consuming the next roll.
	var edge_basis = Basis(Vector3.BACK,PI/4)
	seed(113)
	var next_random = randf()
	seed(113)
	var balance_shift = game.physics.balance_offset(edge_basis)
	if randf() != next_random or not balance_shift.is_equal_approx(game.physics.balance_offset(edge_basis)):
		return fail("Balancing must be independent of the roll RNG")
	for degrees in [44.0,46.0]:
		var lean = Basis(Vector3.BACK,deg_to_rad(degrees))
		var world_offset = lean * game.physics.balance_offset(lean)
		if not is_zero_approx(world_offset.y) or world_offset.x*(45.0-degrees) <= 0:
			return fail("Balance shift must follow the existing lean")
	# A slow, awake die used to pass the speed check and the 12 s timeout.
	game.physics.roll(0,[0],game.generation)
	var balanced = game.physics.dice[0]
	balanced.can_sleep = false
	balanced.position = Vector3(0,0.5,3)
	balanced.linear_velocity = Vector3.ZERO
	balanced.angular_velocity = Vector3.ZERO
	balanced.rotation = Vector3.ZERO
	await create_timer(12.5).timeout
	if game.rolling_who != 0 or not game.players[0].hand.is_empty():
		return fail("Timeout scored an awake die")
	balanced.can_sleep = true
	balanced.position = Vector3(0,0.67,3)
	balanced.rotation = Vector3(0,0,PI/4)
	await physics_frame
	balanced.sleeping = true
	if game.physics.roll_settled():
		return fail("Sleeping die on an edge accepted as settled")
	var pose = balanced.transform
	await create_timer(0.18).timeout
	if game.rolling_who != 0 or not balanced.sleeping or not balanced.transform.is_equal_approx(pose):
		return fail("Moved or scored a resting die during the viewing pause")
	game.physics.next_drop = game.clock+2.0
	game.physics.add_coin()
	await create_timer(1.9).timeout
	if game.rolling_who != 0:
		return fail("Scored before the pending coin drop")
	var shifted = false
	for tick in 720:
		await physics_frame
		if balanced.center_of_mass_mode == RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM:
			shifted = true
			if game.rolling_who != 0 or not is_equal_approx(balanced.center_of_mass.length(),game.physics.MASS_SHIFT):
				return fail("Invalid temporary mass shift")
		if game.rolling_who == -1: break
	if not shifted or balanced.center_of_mass_mode != RigidBody3D.CENTER_OF_MASS_MODE_AUTO or not balanced.center_of_mass.is_zero_approx():
		return fail("Die must restore normal balance before scoring")
	if game.rolling_who != -1 or not game.physics.roll_settled() or game.players[0].hand.back() != game.physics.top_value(balanced):
		return fail("Did not score the final resting face")
	game.next_round()
	await process_frame
	# A 35-degree die rests against the right wall and the table at once.
	game.physics.roll(0,[0],game.generation)
	var leaning = game.physics.dice[0]
	var tilt = deg_to_rad(35.0)
	var extent = 0.08+0.42*(sin(tilt)+cos(tilt))
	leaning.position = Vector3(3.0-extent,extent,3)
	leaning.rotation = Vector3(0,0,tilt)
	leaning.linear_velocity = Vector3.ZERO
	leaning.angular_velocity = Vector3.ZERO
	leaning.sleeping = true
	for tick in 900:
		await physics_frame
		if leaning.center_of_mass_mode != RigidBody3D.CENTER_OF_MASS_MODE_AUTO:
			return fail("Wall removal should suffice without changing balance")
		if game.rolling_who == -1: break
	if game.rolling_who != -1 or game.physics.dice[0] != leaning or not game.physics.roll_settled():
		return fail("Wall-supported die did not settle in place")
	game.next_round()
	await process_frame
	# Repeat the same angle against a visible die instead of the wall.
	game.physics.roll(0,[0,1],game.generation)
	leaning = game.physics.dice[0]
	leaning.position = Vector3(-extent,extent,3)
	leaning.rotation = Vector3(0,0,tilt)
	var support = game.physics.dice[1]
	support.position = Vector3(0.5,0.5,3)
	support.rotation = Vector3.ZERO
	for body in game.physics.dice:
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		body.sleeping = false
	for tick in 240:
		await physics_frame
		if leaning.center_of_mass_mode != RigidBody3D.CENTER_OF_MASS_MODE_AUTO:
			return fail("A visible support must preserve the natural lean")
		if game.rolling_who == -1: break
	if game.rolling_who != -1 or not game.physics.has_piece_support(leaning) or absf(leaning.rotation.z-tilt) > 0.03:
		return fail("Supported die did not keep its angle")
	game.next_round()
	await process_frame
	var previews = game.die_faces
	if previews.faces.size() != 60:
		return fail("Missing rendered faces")
	for i in 60:
		var face = previews.faces[i]
		var tile = Vector2(i%8,i/8) * previews.TILE
		if game.art.dice_materials[i/6].get_shader_parameter("die_index") != i/6:
			return fail("HD dice must have distinct sets of six faces")
		if face.atlas != previews.ATLAS or face.region.position != tile:
			return fail("Wrong 3D preview tile")
	game.state = game.State.SWAP
	game.players[0].hand = [1,2,3,4,5]
	game.players[1].hand = [6,5,4,3,2]
	game.refresh()
	var digit = InputEventKey.new()
	digit.keycode = KEY_3
	digit.pressed = true
	root.push_input(digit)
	for tick in 3: await process_frame
	if game.hud.lifts.get(2,0.0) <= 0.0 or game.hud.lifts[2] >= 1.0:
		return fail("Selection skipped the lift animation")
	root.push_input(digit)
	for tick in 12: await process_frame
	if not game.hud.lifts.is_empty() or not game.selected.is_empty():
		return fail("Quick deselection left a die raised")
	var normal = []
	for selection in [[],[0,1,2,3,4]]:
		game.selected = selection
		game.refresh()
		var count = 0
		var panel = Rect2()
		for child in game.ui.get_children():
			if child is TextureRect and child.texture == preload("res://assets/box_texture_hd.tres"):
				if child.material != previews.backing:
					return fail("HD panel backing must follow the candle")
				panel = child.get_rect()
			if child is TextureButton and child.name.begins_with("Hand"):
				if not child.texture_normal is AtlasTexture: return fail("Missing die atlas")
				var face = child.texture_normal
				var value = game.players[floori(count/5.0)].hand[count%5]
				if face != previews.faces[count*6+value-1] or child.material != previews.icons:
					return fail("Wrong face for hand value")
				var marked = count < 5 and count in selection
				if (child.has_node("RaisedFace") and child.get_node("RaisedFace").visible) != marked or child.self_modulate.r != 1.0:
					return fail("Incorrect raised die selection")
				if marked:
					var raised = child.get_node("RaisedFace")
					if raised.position.y >= 0 or raised.scale.x <= 1.0 or raised.material != previews.icons:
						return fail("Raised die lost its lift or lighting")
				var rect = child.get_rect()
				if not is_equal_approx(rect.size.x,rect.size.y) or not Rect2(Vector2.ZERO,face.atlas.get_size()).encloses(face.region):
					return fail(str([rect,face.region,face.atlas.get_size()]))
				var center = panel.position + panel.size * Vector2(game.hud.SLOT_X[count%5]/256.0,0.5)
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
		if game.ui.get_children().filter(func(c): return c.material == previews.frame).size() != 2:
			return fail("Both frames must follow the candle")
		var hand = [game.players[0].hand, game.players[1].hand].duplicate(true)
		game.candle.dark = not lit
		game.candle.update_candle()
		game.candle.update_flame(0.12 if not lit else 0.18)
		if not is_equal_approx(previews.level,0.5):
			return fail("Hand icons snapped to endpoint")
		if not is_equal_approx(previews.money_light.get_shader_parameter("flame_level"),0.5):
			return fail("Money highlights must fade with the candle")
		game.candle.update_flame(0.4)
		var atlas = previews.ATLAS
		if atlas.get_size() != Vector2(8,8)*previews.TILE:
			return fail("Unexpected hand atlas size")
		for row in range(2):
			var icon = [previews.coin,previews.pile][row]
			var money_mat = previews.money_light
			if icon.atlas != previews.MONEY or icon.region != Rect2(row*128,0,128,128):
				return fail("Incorrect money atlas region")
			var sheet = icon.atlas.get_image()
			var lit_tile = sheet.get_region(Rect2i(icon.region))
			var unlit_tile = sheet.get_region(Rect2i(row*128,128,128,128))
			if lit_tile.get_data() == unlit_tile.get_data():
				return fail("Money icons need separate lit and unlit renders")
			if game.ui.get_children().filter(func(c): return c is TextureRect and c.texture == icon and c.material == money_mat and c.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS).size() != 2:
				return fail("Money icon missing from a panel")
		var count = 0
		for child in game.ui.get_children():
			if child is TextureButton and child.name.begins_with("Hand"):
				if not child.texture_normal is AtlasTexture: return fail("Missing die atlas")
				var face = child.texture_normal
				if face.atlas != atlas or [child.get_rect(),face.region] != normal[count]:
					return fail("Candle changed hand geometry or used wrong atlas")
				if child.has_node("RaisedFace") != (count < 5):
					return fail("Candle changed raised selection")
				count += 1
		if count != 10 or [game.players[0].hand, game.players[1].hand] != hand: return fail("Candle changed hand")
	game.set_classic(true)
	game.refresh()
	var flat_count = 0
	for child in game.ui.get_children():
		if child is TextureButton and child.name.begins_with("Hand"):
			if not child.texture_normal is AtlasTexture: return fail("Missing die atlas")
			if child.get_rect() != normal[flat_count][0]:
				return fail("Switching graphics moved a die")
			var expected = "cube_texture_lock_1.png" if flat_count < 5 else "cube_texture_1.png"
			if child.texture_normal.atlas != game.tex(expected):
				return fail("Wrong classic face or selection")
			flat_count += 1
	if flat_count != 10 or not game.ui.has_node("GraphicsButton"):
		return fail("Incomplete classic interface")
	game.set_classic(false)
	game.state = game.State.RESULT
	game.players[0].money = 0
	game.players[1].money = 40
	for view in [Vector2i(320,568),Vector2i(960,540),Vector2i(1280,360)]:
		root.size = view
		await process_frame
		game.result_combos = [3,6]
		for language in ["ru","en"]:
			game.lang = language
			game.refresh()
			if not game.ui.get_children().any(func(c): return c is TextureButton and c.material == previews.backing):
				return fail("HD result scroll must follow candle lighting")
			var labels = []
			for child in game.ui.get_children():
				if child is Label and child.visible:
					var font = child.get_theme_font("font")
					var pixels = child.get_theme_font_size("font_size")
					if not font is FontVariation or font.base_font != game.GameText.FONT or child.text.is_empty() or font.get_string_size(child.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x > child.size.x:
						return fail("Invalid live label: "+child.text)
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
