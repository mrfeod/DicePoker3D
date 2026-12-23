extends RefCounted

var game

func _init(owner_game):
	game = owner_game

# Keep renderer handles with each pooled body, including detached pieces.
class Piece extends RigidBody3D:
	var slot := -1
	var surface: MeshInstance3D
	var projection: MeshInstance3D
	var contact: MeshInstance3D

var dice: Array = []
var coins: Array = []
# Detached bodies have neither a physics space nor a render scenario.
var spare_dice := []
var spare_coins := []
var pending_drops := {}
var dice_shape: Shape3D
const GRAVITY_SCALE = 2.5
const COIN_SIZE = 2.0
var next_drop = 0.0

var coin_shape = make_coin_shape()

func setup():
	dice_shape = BoxShape3D.new()
	dice_shape.margin = 0.08
	add_bounds()

func populate_pool():
	for i in game.Player.HAND_SIZE: spare_dice.append(build_die())
	for i in game.Player.INITIAL_MONEY * game.players.size(): spare_coins.append(build_coin())

func collision(parent: Node3D, shape: Shape3D):
	var c = CollisionShape3D.new()
	c.shape = shape
	parent.add_child(c)

func recycle(body: RigidBody3D, pool: Array):
	pending_drops.erase(body)
	if body.is_inside_tree(): game.remove_child(body)
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.sleeping = false
	if body.center_of_mass_mode == RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM:
		body.center_of_mass = Vector3.ZERO
		body.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_AUTO
	pool.append(body)

func activate(body: Piece):
	body.surface.material_override = game.art.piece_material(body.slot)
	body.projection.visible = game.render_classic and not game.candle.dark
	body.contact.visible = not game.render_classic
	game.add_child(body)
	body.reset_physics_interpolation()
	game.shadows.invalidate()

func clear_bodies(list: Array):
	game.shadows.invalidate()
	# Jolt can leave an entire stack asleep when its supporting die disappears.
	if is_same(list,dice) and not dice.is_empty():
		for coin in coins:
			if coin.gravity_scale != 0.0 and coin.sleeping:
				coin.sleeping = false
	for b in list:
		if is_instance_valid(b): recycle(b,spare_dice if is_same(list,dice) else spare_coins)
	list.clear()

const SIDE_WALL = 4

func add_bounds():
	# The table is the floor. Keep even airborne dice inside the camera frame.
	var walls = StaticBody3D.new()
	walls.collision_layer = SIDE_WALL
	walls.collision_mask = 0
	game.add_child(walls)
	for side in [-1, 1]:
		add_wall(walls, Vector3(-2.5+6*side,3,3), Vector3(1,8,16))
		add_wall(walls, Vector3(-2.5,3,3+7.5*side), Vector3(13,8,1))
	# Coins enter from above the dice ceiling.
	var ceiling = StaticBody3D.new()
	ceiling.collision_layer = 2
	ceiling.collision_mask = 0
	game.add_child(ceiling)
	add_wall(ceiling, Vector3(-2.5,6.5,3), Vector3(13,1,16))

func add_wall(walls: StaticBody3D, center: Vector3, dimensions: Vector3):
	var shape = BoxShape3D.new()
	shape.size = dimensions
	var c = CollisionShape3D.new()
	c.shape = shape
	c.position = center
	walls.add_child(c)

func build_die() -> Piece:
	var b = Piece.new()
	b.gravity_scale = GRAVITY_SCALE
	b.collision_mask = 3 | SIDE_WALL
	b.max_contacts_reported = 16
	b.contact_monitor = true
	b.mass = 0.01
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = 0.65
	b.physics_material_override.bounce = 0.22
	b.angular_damp = 1.6
	b.linear_damp = 0.15
	b.continuous_cd = true
	collision(b,dice_shape)
	game.art.visual(b,"dice")
	game.art.add_contact(b,0.5,1.03,true)
	return b

func make_die(pos: Vector3, slot: int = 0) -> RigidBody3D:
	var b = build_die() if spare_dice.is_empty() else spare_dice.pop_back()
	b.collision_mask = 3 | SIDE_WALL
	b.transform = Transform3D(Basis.IDENTITY,pos)
	b.slot = slot
	activate(b)
	return b

func make_coin_shape() -> ConvexPolygonShape3D:
	# Flat faces give resting coins stable contact points in a pile.
	var shape = ConvexPolygonShape3D.new()
	var points = PackedVector3Array()
	for i in range(16):
		var angle = TAU*i/16
		# Bevel the rim so a nearly upright coin can roll onto a face.
		var radial = Vector3(cos(angle),0,sin(angle))
		# Offset the ridge slightly to avoid perfect balance at 90 degrees.
		points.append((radial*0.5+Vector3.UP*0.003)*COIN_SIZE)
		for y in [-0.05,0.05]:
			points.append((radial*0.48+Vector3.UP*y)*COIN_SIZE)
	shape.points = points
	shape.margin = 0.005
	return shape

class Coin extends Piece:
	const EDGE_TIME = 1.25
	var edge_time := 0.0

	func _integrate_forces(body: PhysicsDirectBodyState3D):
		# Give slow rocking coins extra time, but let a supported coin sleep eventually.
		if absf(body.transform.basis.y.y) < 0.25 and body.linear_velocity.length_squared() < 0.25:
			edge_time += body.step
		else:
			edge_time = 0.0
		var allow_sleep = edge_time == 0.0 or edge_time >= EDGE_TIME
		if can_sleep != allow_sleep: can_sleep = allow_sleep

func build_coin() -> Coin:
	var coin = Coin.new()
	coin.collision_mask |= SIDE_WALL
	coin.mass = 0.007
	coin.linear_damp = 1.2
	coin.angular_damp = 3.0
	coin.continuous_cd = true
	coin.physics_material_override = PhysicsMaterial.new()
	coin.physics_material_override.friction = 0.7
	coin.physics_material_override.bounce = 0.16
	collision(coin,coin_shape)
	game.art.visual(coin,"coin",Vector3.ONE*COIN_SIZE)
	game.art.add_contact(coin,COIN_SIZE*0.05,COIN_SIZE*0.76)
	return coin

func drop_coin(coin: Coin):
	coin.edge_time = 0.0
	coin.can_sleep = true
	coin.gravity_scale = GRAVITY_SCALE
	activate(coin)

func add_coin():
	var coin = build_coin() if spare_coins.is_empty() else spare_coins.pop_back()
	coin.position = Vector3(randf_range(-7,-5),4+coins.size()*0.22,randf_range(-3,-1))
	coin.rotation = Vector3(randf_range(-0.3,0.3),randf()*TAU,randf_range(-0.3,0.3))
	coin.gravity_scale = 0.0
	coins.append(coin)
	var delay = maxf(0,next_drop-game.clock)
	next_drop = game.clock+delay+DROP_INTERVAL
	if delay > 0:
		# A cancelled bet can reuse the same body before this timer expires.
		var timer = game.get_tree().create_timer(delay,false)
		pending_drops[coin] = timer
		await timer.timeout
		if pending_drops.get(coin) != timer: return
		pending_drops.erase(coin)
	drop_coin(coin)

func top_value(b: RigidBody3D) -> int:
	var normals = game.DieFaces.NORMALS
	var best = -2.0
	var value = 1
	for i in range(6):
		var y = (b.global_basis * normals[i]).y
		if y>best:
			best = y
			value = i+1
	return value

# Wait for the entire throw to slow down, including dice still near the apex.

func can_release_walls() -> bool:
	for die in dice:
		if die.sleeping: continue
		if die.position.y > 1.8 or die.linear_velocity.length_squared() > 0.25 or die.angular_velocity.length_squared() > 1.0:
			return false
	return true

func release_walls():
	for die in dice:
		die.collision_mask &= ~SIDE_WALL
		# Jolt may already have put a die against a side wall to sleep.
		var p = die.position
		if p.x < -7.1 or p.x > 2.1 or p.z < -3.1 or p.z > 9.1:
			die.sleeping = false

const MAX_FACE_TILT = 30.0

func has_piece_support(die: RigidBody3D) -> bool:
	# A nearby piece can be separated by a small gap. Require a physics contact.
	for body in die.get_colliding_bodies():
		if body in coins or body in dice:
			return true
	return false

func face_is_clear(die: RigidBody3D) -> bool:
	var vertical = die.global_basis.transposed() * Vector3.UP
	var upright = maxf(absf(vertical.x),maxf(absf(vertical.y),absf(vertical.z)))
	return upright >= cos(deg_to_rad(MAX_FACE_TILT)) or has_piece_support(die)

# Only a free-standing edge needs help. Let gravity tip it without an impulse.
const MASS_SHIFT = 0.055
const SHIFT_SECONDS = 0.45

func balance_offset(basis: Basis) -> Vector3:
	# Favor the existing lean. Break ties in world space, independently of
	# face numbers, die order and the random stream used for future throws.
	var up = Vector3.DOWN
	for normal in game.DieFaces.NORMALS:
		var n = basis * normal
		if is_equal_approx(n.y,up.y):
			if n.x > up.x or (n.x == up.x and n.z > up.z):
				up = n
		elif n.y > up.y:
			up = n
	var offset = Vector3(-up.x,0,-up.z).normalized() * MASS_SHIFT
	return basis.transposed() * offset

func shift_balance(die: RigidBody3D):
	die.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	die.center_of_mass = balance_offset(die.global_basis)
	die.sleeping = false

func roll_settled() -> bool:
	return bodies_at_rest() and dice.all(face_is_clear)

func bodies_at_rest() -> bool:
	# A queued coin may still land on a sleeping die. Ignore only tiny
	# residual motion in the pile, which can persist after the last drop.
	for coin in coins:
		if coin.gravity_scale == 0.0 or not coin.can_sleep: return false
		if not coin.sleeping and (coin.linear_velocity.length_squared() > 0.05*0.05 or coin.angular_velocity.length_squared() > 0.1*0.1):
			return false
	for die in dice:
		if not die.sleeping: return false
	return true

# Hold the natural resting pose briefly before revealing the result.
const ROLL_REST_SECONDS = 0.25
const SLOW_ROLL_SECONDS = 15.0
const LANE_WIDTH = 1.85
const DROP_INTERVAL = 0.12

func roll(who: int, indices: Array, token: int):
	clear_bodies(dice)
	game.rolling_who = who
	game.rolling_indices = indices.duplicate()
	game.refresh()
	if indices.is_empty():
		game.rolling_who = -1
		game.rolling_indices.clear()
		return
	for i in range(indices.size()):
		# Stagger the dice along the near edge without overlapping at release.
		var lane = i - (indices.size()-1)*0.5
		var b = make_die(Vector3(1.55+0.5*(i%2),4.0+0.2*i,4+lane*LANE_WIDTH),game.players[who].die_ids[indices[i]])
		b.rotation = Vector3(randf()*TAU,randf()*TAU,randf()*TAU)
		var forward = randf_range(-4.5,-2.5) + 1.65*minf(lane,0.0)
		b.linear_velocity = Vector3(forward,randf_range(0,1),lane*0.5+randf_range(-2,2))
		var axis = Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1)).normalized()
		b.angular_velocity = axis*randf_range(6,11)
		dice.append(b)
	var walls_active = true
	var still = 0.0
	var elapsed := 0.0
	while true:
		await game.get_tree().physics_frame
		if game.get_tree().paused: continue
		if token != game.generation: return
		var step = game.get_physics_process_delta_time()
		elapsed += step
		if elapsed >= SLOW_ROLL_SECONDS and elapsed - step < SLOW_ROLL_SECONDS:
			# Diagnose stuck contacts without changing the outcome or forcing a reroll.
			push_warning("Slow roll for player %d, walls=%s, pending coins=%d, dice=%s" % [
				who, walls_active, pending_drops.size(), dice.map(describe_die)])
		if walls_active:
			if not can_release_walls(): continue
			release_walls()
			walls_active = false
			continue
		still = still + step if bodies_at_rest() else 0.0
		if still < ROLL_REST_SECONDS: continue
		var shifted = []
		for die in dice:
			if not face_is_clear(die):
				shift_balance(die)
				shifted.append(die)
		if shifted.is_empty(): break
		await game.get_tree().create_timer(SHIFT_SECONDS,false,true).timeout
		if token != game.generation: return
		for die in shifted:
			die.center_of_mass = Vector3.ZERO
			die.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_AUTO
			die.sleeping = false
		still = 0.0
	game.players[who].record(indices, dice.map(top_value))
	game.rolling_who = -1
	game.rolling_indices.clear()
	game.refresh()

func dispose():
	# Delayed coins have left the pool but are not children yet.
	for coin in pending_drops: coin.free()
	pending_drops.clear()
	for pool in [spare_dice,spare_coins]:
		for body in pool: body.free()
		pool.clear()


func describe_die(body: RigidBody3D) -> String:
	return "position=%s speed=%.3f spin=%.3f sleeping=%s contacts=%d" % [
		body.position, body.linear_velocity.length(), body.angular_velocity.length(),
		body.sleeping, body.get_contact_count()]
