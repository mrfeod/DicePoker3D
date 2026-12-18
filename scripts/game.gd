extends Node3D
const Rules = preload("res://scripts/rules.gd")
const A = "res://assets/"
var camera: Camera3D
var flame: Sprite3D
var candle_light: OmniLight3D
var flicker_rng = RandomNumberGenerator.new()
var frames: Array = []
var clock = 0.0
var state = "menu"
var money = [20,20]
var bets = [0,0]
var hands = [[],[]]
var selected: Array = []
var dice: Array = []
var coins: Array = []
var ui: Control
var music: AudioStreamPlayer
var generation = 0
var dark = false
var materials = {}
var meshes = {}
var lang = "ru" if OS.get_locale_language() == "ru" else "en"
var result_index = 0
var result_combos = [0,0]
var rolling_who = -1
var rolling_indices: Array = []
var dice_shape: Shape3D
var config = ConfigFile.new()
func _ready():
	for key in ["dice","coin"]:
		meshes[key] = load("res://models/"+key+".obj")
	materials.dice = material("cube_texture_1.png")
	materials.coin = material("coin_texture_1.png")
	dice_shape = meshes.dice.create_convex_shape(true,false)
	if dice_shape == null:
		var fallback = BoxShape3D.new()
		fallback.size = Vector3.ONE
		dice_shape = fallback
	get_window().title = ProjectSettings.get_setting("application/config/name")
	camera = $Camera3D
	flame = $Flame
	candle_light = $CandleLight
	ui = $Interface/Control
	music = $Music
	for i in range(1,26): frames.append(load(A+"fire1_%02d.png"%i))
	var stream = music.stream as AudioStreamOggVorbis
	if stream != null: stream.loop = true
	config.load("user://settings.cfg")
	lang = str(config.get_value("game","language",lang))
	if lang not in ["ru","en"]: lang = "en"
	if config.get_value("game","music",true): music.play()
	get_viewport().size_changed.connect(refresh)
	refresh()
func save_settings():
	config.set_value("game","language",lang)
	config.set_value("game","music",music.playing)
	config.save("user://settings.cfg")
func material(file: String) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_texture = load(A+file)
	m.roughness = 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
func visual(parent: Node3D, mesh: Mesh, mat: Material, size: Vector3 = Vector3.ONE, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var v = MeshInstance3D.new()
	v.mesh = mesh
	v.material_override = mat
	parent.add_child(v)
	v.scale = size
	v.position = pos
	return v
func collision(parent: Node3D, shape: Shape3D):
	var c = CollisionShape3D.new()
	c.shape = shape
	parent.add_child(c)
# Match the original light jitter without consuming random numbers for rolls.
func light_offset() -> float:
	var sign_value = 1 if flicker_rng.randi_range(0,1) else -1
	return sign_value * flicker_rng.randi_range(0,9) / 5000.0

func _process(delta):
	clock += delta
	var frame = int(clock*13)%25
	flame.texture = frames[frame]
	if candle_light.visible and frame%3 == 0:
		candle_light.position = flame.position + Vector3(light_offset(),light_offset(),light_offset())
	candle_light.light_energy = 3.8+0.12*sin(clock*17)+0.07*sin(clock*31)
	if state == "menu":
		camera.position = Vector3(5+8*cos(clock*0.1),10,-0.5+8*sin(clock*0.1))
		camera.look_at(Vector3(5,4,-0.5))
	else:
		camera.position = Vector3(18,12,8)
		camera.look_at(Vector3(0,0,4))
func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			var window = get_window()
			if window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]:
				window.mode = Window.MODE_WINDOWED
			else:
				menu()
		elif event.keycode in [KEY_SPACE,KEY_ENTER]: throw_pressed()
		elif event.keycode == KEY_L:
			lang = "ru" if lang == "en" else "en"
			save_settings()
			refresh()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if camera.unproject_position(flame.position).distance_to(event.position) < 24:
			dark = not dark
			flame.visible = not dark
			candle_light.visible = not dark
func clear_bodies(list: Array):
	for b in list:
		if is_instance_valid(b): b.queue_free()
	list.clear()
func menu():
	generation += 1
	state = "menu"
	rolling_who = -1
	rolling_indices.clear()
	clear_bodies(dice)
	clear_bodies(coins)
	refresh()
func new_game():
	generation += 1
	money = [20,20]
	bets = [0,0]
	next_round()
func next_round():
	clear_bodies(dice)
	clear_bodies(coins)
	hands = [[],[]]
	selected.clear()
	state = "bet"
	refresh()
func make_body(kind: String, pos: Vector3) -> RigidBody3D:
	var b = RigidBody3D.new()
	b.mass = 2.0 if kind == "dice" else 3.0
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = 0.65 if kind == "dice" else 0.45
	b.physics_material_override.bounce = 0.3 if kind == "dice" else 0.15
	b.angular_damp = 0.65
	b.linear_damp = 0.15
	b.continuous_cd = true
	add_child(b)
	b.position = pos
	if kind == "dice":
		collision(b,dice_shape)
		visual(b,meshes.dice,materials.dice)
	else:
		var shape = CylinderShape3D.new()
		shape.radius = 1.0
		shape.height = 0.2
		collision(b,shape)
		visual(b,meshes.coin,materials.coin,Vector3.ONE*2)
	return b
func add_coin():
	var b = make_body("coin",Vector3(randf_range(-7,-5),4+coins.size()*0.22,randf_range(-3,-1)))
	b.rotation = Vector3(randf_range(-0.3,0.3),randf()*TAU,randf_range(-0.3,0.3))
	coins.append(b)
func pay(who: int, amount: int):
	money[who] -= amount
	bets[who] += amount
	for i in range(amount): add_coin()
func bet():
	if state == "bet" and money[0]>0 and bets[0]<10:
		pay(0,1)
		refresh()
func swap(i: int):
	if state != "swap": return
	if i in selected:
		selected.erase(i)
		money[0] += 1
		bets[0] -= 1
		if not coins.is_empty(): coins.pop_back().queue_free()
	elif money[0]>0:
		selected.append(i)
		pay(0,1)
	refresh()
func top_value(b: RigidBody3D) -> int:
	var normals = [Vector3.BACK,Vector3.UP,Vector3.RIGHT,Vector3.LEFT,Vector3.DOWN,Vector3.FORWARD]
	var best = -2.0
	var value = 1
	for i in range(6):
		var y = (b.global_basis * normals[i]).y
		if y>best:
			best = y
			value = i+1
	return value
func roll(who: int, indices: Array, token: int):
	clear_bodies(dice)
	rolling_who = who
	rolling_indices = indices.duplicate()
	refresh()
	if indices.is_empty():
		rolling_who = -1
		rolling_indices.clear()
		return
	for i in range(indices.size()):
		var b = make_body("dice",Vector3(randf_range(0,2),4+i*1.6,randf_range(0,2)))
		b.rotation = Vector3(randf()*TAU,randf()*TAU,randf()*TAU)
		b.linear_velocity = Vector3(randf_range(-0.5,0.5),0,randf_range(0,3))
		b.angular_velocity = Vector3(randf_range(-7,7),randf_range(-7,7),randf_range(-7,7))
		dice.append(b)
	var elapsed = 0.0
	var still = 0.0
	while elapsed<12.0 and still<0.55:
		await get_tree().create_timer(0.1).timeout
		if token != generation: return
		elapsed += 0.1
		var quiet = true
		for b in dice:
			if b.linear_velocity.length()>0.12 or b.angular_velocity.length()>0.15: quiet = false
		still = still+0.1 if quiet and elapsed>1.0 else 0.0
	if token != generation: return
	if hands[who].is_empty(): hands[who] = [0,0,0,0,0]
	for i in range(indices.size()): hands[who][indices[i]] = top_value(dice[i])
	hands[who].sort()
	rolling_who = -1
	rolling_indices.clear()
	refresh()
func throw_pressed():
	var token = generation
	if state == "bet":
		state = "rolling"
		pay(1,mini(money[1],bets[0]))
		refresh()
		await roll(0,[0,1,2,3,4],token)
		if token != generation: return
		await get_tree().create_timer(0.45).timeout
		if token != generation: return
		await roll(1,[0,1,2,3,4],token)
		if token != generation: return
		clear_bodies(dice)
		state = "swap"
		refresh()
	elif state == "swap":
		state = "rolling"
		refresh()
		await roll(0,selected.duplicate(),token)
		if token != generation: return
		selected.clear()
		var ai = Rules.ai_swap(hands[1],money[1])
		pay(1,ai.size())
		refresh()
		await roll(1,ai,token)
		if token != generation: return
		finish()
	elif state == "result":
		if money[0]==0 or money[1]==0: menu()
		else: next_round()
func finish():
	var a = Rules.score(hands[0])
	var b = Rules.score(hands[1])
	var winner = -1
	if a.x>b.x or (a.x==b.x and a.y>b.y): winner = 0
	elif b.x>a.x or (a.x==b.x and b.y>a.y): winner = 1
	if winner == -1:
		money[0]+=bets[0]
		money[1]+=bets[1]
	else: money[winner]+=bets[0]+bets[1]
	bets = [0,0]
	clear_bodies(coins)
	result_index = 0 if winner==-1 else (1 if winner==0 else 2)
	result_combos = [a.x,b.x]
	state = "result"
	refresh()
func tex(file: String) -> Texture2D:
	return load(A+file)
func picture(file: String, p: Vector2, s: Vector2):
	var t = TextureRect.new()
	t.texture = tex(file)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.position = p
	t.size = s
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(t)
	return t
func image_button(file: String, p: Vector2, s: Vector2, action: Callable, locked: bool=false, hover: String="", lockfile: String=""):
	var t = TextureButton.new()
	t.texture_normal = tex(file)
	if hover != "": t.texture_hover = tex(hover)
	if lockfile != "": t.texture_disabled = tex(lockfile)
	t.ignore_texture_size = true
	t.stretch_mode = TextureButton.STRETCH_SCALE
	t.position = p
	t.size = s
	t.disabled = locked
	t.pressed.connect(action)
	ui.add_child(t)
	return t
func bitmap_label(file: String, p: Vector2, s: Vector2):
	var t = picture("labels/"+file+".png",p,s)
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return t
func menu_button(index: int,p: Vector2,s: Vector2,action: Callable):
	var file = "labels/"+lang+"_menu"+str(index)
	var b = image_button(file+".png",p,s,action,false,file+"_hover.png")
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
func refresh():
	if not is_instance_valid(ui): return
	for child in ui.get_children():
		ui.remove_child(child)
		child.queue_free()
	var v = get_viewport().get_visible_rect().size
	var k = v.y/480.0
	if state == "menu":
		menu_button(0,Vector2(v.x/2-150*k,70*k),Vector2(300,65)*k,new_game)
		menu_button(1,Vector2(v.x/2-150*k,145*k),Vector2(300,65)*k,func(): get_tree().quit())
		image_button("button_music_on_1.png" if music.playing else "button_music_off_1.png",Vector2(v.x-72*k,0),Vector2(72,72)*k,func():
			if music.playing: music.stop()
			else: music.play()
			save_settings()
			refresh(),false,"button_music_active_1.png")
		return
	for who in range(2):
		var y = v.y-96*k if who==0 else 0.0
		picture("box_texture_1.png",Vector2(0,y),Vector2(432,96)*k)
		for i in range(hands[who].size()):
			var prefix = "selected_" if who==0 and i in selected and state=="swap" else "face_"
			var file = prefix+str(hands[who][i])+".png"
			if hands[who][i]>0 and not (who == rolling_who and i in rolling_indices):
				image_button(file,Vector2((12+i*84)*k,y+12*k),Vector2(72,72)*k,swap.bind(i),who!=0 or state!="swap")
		picture("frame_texture_1.png",Vector2(0,y),Vector2(432,96)*k)
		picture("coin_texture_1.png",Vector2(440*k,y+8*k),Vector2(32,32)*k)
		picture("rate.png",Vector2(436*k,y+46*k),Vector2(40,40)*k)
		bitmap_label("count"+str(money[who]),Vector2(474*k,y+9*k),Vector2(58,25)*k)
		bitmap_label("count"+str(bets[who]),Vector2(474*k,y+54*k),Vector2(58,25)*k)
	image_button("button_exit_1.png",Vector2(v.x-96*k,0),Vector2(96,96)*k,menu,false,"button_exit_active_1.png")
	image_button("button_rate_1.png",Vector2(v.x-224*k,v.y-96*k),Vector2(96,96)*k,bet,state!="bet","button_rate_active_1.png","button_rate_lock_1.png")
	image_button("button_throw_1.png",Vector2(v.x-128*k,v.y-128*k),Vector2(128,128)*k,throw_pressed,state not in ["bet","swap"],"button_throw_active_1.png","button_throw_lock_1.png")
	if state == "result":
		var s = Vector2(minf(v.x,v.y*4/3),minf(v.y,v.x*3/4))
		var p = (v-s)/2
		image_button("final_texture_1.png",p,s,throw_pressed)
		bitmap_label(lang+"_result"+str(result_index),p+Vector2(s.x*0.19,s.y*0.24),Vector2(s.x*0.62,s.y*0.16))
		bitmap_label(lang+"_combo"+str(result_combos[0]),p+Vector2(s.x*0.2,s.y*0.41),Vector2(s.x*0.6,s.y*0.065))
		bitmap_label("vs",p+Vector2(s.x*0.4,s.y*0.47),Vector2(s.x*0.2,s.y*0.055))
		bitmap_label(lang+"_combo"+str(result_combos[1]),p+Vector2(s.x*0.2,s.y*0.525),Vector2(s.x*0.6,s.y*0.065))
		if money[0]==0 or money[1]==0:
			var index = 0 if money[0]==0 else 1
			for j in range(2):
				bitmap_label(lang+"_extra"+str(index)+"_"+str(j),p+Vector2(s.x*0.2,s.y*(0.64+j*0.065)),Vector2(s.x*0.6,s.y*0.065))
