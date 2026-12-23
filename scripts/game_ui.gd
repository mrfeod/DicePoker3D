extends RefCounted

const Sprites = preload("res://scripts/sprites.gd")
var buttons = Sprites.buttons()

var game

func _init(owner_game):
	game = owner_game

var lifts := {}
# Each screen keeps its controls. Only change visibility when switching screens.
var controls: Dictionary[String, Control] = {}
var graphics_button: TextureButton
var balance_labels: Array[Label] = [null, null]
var bet_labels: Array[Label] = [null, null]
# The transition uses the very same classic artwork as the live controls.
var classic_textures: Dictionary[Control, Texture2D] = {}
var classic_materials: Dictionary[Control, Material] = {}
var menu_visible := true
var result_visible := false
var shared_controls := []
var menu_controls := []
var play_controls := []
var result_controls := []
var lift_tweens := {}
var classic_faces := {}

func register_control(key: String, node: Control, group: Array):
	controls[key] = node
	node.name = key
	game.ui.add_child(node)
	if node is BaseButton: game.bind_button(node)
	group.append(node)

func update_counters(who: int):
	if game.view.showing_menu or not balance_labels[who]: return
	var player = game.players[who]
	var balance = balance_labels[who]
	var bet = bet_labels[who]
	game.GameText.fit_caption(balance, game.GameText.count_text(player.money), balance.size, 12)
	game.GameText.fit_caption(bet, game.GameText.count_text(player.bet), bet.size, 12)

func picture(key: String, texture: Texture2D, p: Vector2, s: Vector2):
	if not controls.has(key): register_control(key,TextureRect.new(),play_controls)
	var t = controls[key]
	t.texture = texture
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if texture is AtlasTexture else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.position = p
	t.size = s
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func image_button(key: String, icon: int, p: Vector2, s: Vector2, action: Callable, group: Array, locked: bool=false, hover: int = -1, lock_icon: int = -1):
	var t = texture_button(key,buttons[icon],p,s,action,locked,group)
	if key == "Exit": t.material = null if game.render_classic else preload("res://assets/hd_controls.tres")
	if hover >= 0:
		t.texture_pressed = buttons[hover]
		game.apply_pointer_mode(t)
	if lock_icon >= 0: t.texture_disabled = buttons[lock_icon]
	return t

func texture_button(key: String, texture: Texture2D, p: Vector2, s: Vector2, action: Callable, locked: bool, group: Array):
	if not controls.has(key):
		var button = TextureButton.new()
		button.pressed.connect(action,CONNECT_DEFERRED)
		register_control(key,button,group)
	var t = controls[key]
	t.texture_normal = texture
	t.ignore_texture_size = true
	t.stretch_mode = TextureButton.STRETCH_SCALE
	t.position = p
	t.size = s
	t.disabled = locked
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE if locked and game.state == game.State.RESULT else Control.MOUSE_FILTER_STOP
	return t

func text_label(key: String, value: String, p: Vector2, s: Vector2, counter := false):
	if not controls.has(key):
		var label = Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.clip_text = true
		label.add_theme_font_override("font",game.GameText.FONT)
		label.add_theme_color_override("font_color",Color.WHITE if counter else game.GameText.INK)
		if counter:
			label.add_theme_color_override("font_outline_color",game.GameText.INK)
		register_control(key,label,play_controls if counter else result_controls)
	var t = controls[key]
	var area = (p+s).round()-p.round()
	game.GameText.fit_caption(t,value,area,12 if counter else (3 if key == "ResultTitle" else 6))
	if counter: t.add_theme_constant_override("outline_size",maxi(1,roundi(area.y*0.05)))
	t.position = p.round()
	t.size = area
	return t

func menu_button(index: int,p: Vector2,s: Vector2,action: Callable):
	var key = "Menu"+str(index)
	if not controls.has(key):
		var button = Button.new()
		game.GameText.style_button(button)
		button.pressed.connect(action,CONNECT_DEFERRED)
		register_control(key,button,menu_controls)
	var b = controls[key]
	game.GameText.fit_caption(b,game.GameText.MENU[game.lang][index],s,4,game.GameText.menu_size(game.GameText.MENU,s),game.GameText.MENU["en" if game.lang == "ru" else "ru"][index])
	b.position = p
	b.size = s

# Horizontal centers of the five openings in the 256 x 64 frame.
const SLOT_X = [28.6, 78.5, 128.3, 178.2, 227.9]

const CLASSIC_CENTERS = [
	Vector2(118,30), Vector2(119.5,82), Vector2(204.5,211.5),
	Vector2(52,212), Vector2(124,210.5), Vector2(122,148)
]

func classic_face(value: int, marked: bool) -> AtlasTexture:
	var key = value + (6 if marked else 0)
	if classic_faces.has(key): return classic_faces[key]
	var face = AtlasTexture.new()
	classic_faces[key] = face
	face.atlas = game.tex("cube_texture_lock_1.png" if marked else "cube_texture_1.png")
	var crop = Vector2(72,54)
	face.region = Rect2(CLASSIC_CENTERS[value-1]-crop*0.5,crop)
	return face

func hand_button(value: int, who: int, index: int, panel: Rect2, locked: bool, marked: bool):
	var center = panel.position + panel.size * Vector2(SLOT_X[index]/256.0,0.5)
	var size = Vector2.ONE * (roundf(panel.size.y*0.75) + 2.0)
	var original = classic_face(value, marked)
	var face = original if game.render_classic else game.die_faces.faces[game.players[who].die_ids[index]*6+value-1]
	var button = texture_button("Hand%dSlot%d" % [who,index],face,center-size*0.5,size,game.swap.bind(index),locked,play_controls)
	classic_textures[button] = original
	classic_materials[button] = game.hand_material
	button.material = game.hand_material if game.render_classic else game.die_faces.icons
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if lift_tweens.has(button):
		lift_tweens[button].kill()
		lift_tweens.erase(button)
	if button.has_node("RaisedFace"):
		# A fully raised face has no running tween. Seed the return from
		# its actual pose, keeping the selection for the Classic artwork.
		if game.transition.active and game.classic and not locked and button.get_node("RaisedFace").visible and not lifts.has(index):
			lifts[index] = 1.0
		button.get_node("RaisedFace").hide()
		button.get_node("CastShadow").hide()
		button.self_modulate.a = 1.0
	if not game.render_classic and not locked and (marked or index in lifts):
		# Both views share the resting pose throughout the blend. The next
		# refresh after entering HD animates the selection from this pose.
		if game.transition.active and game.transition.phase > 0.0:
			if marked: lifts[index] = 0.0
			else: lifts.erase(index)
		else:
			raised_face(button,index,marked and not game.classic)
	return button

func raised_face(button: TextureButton, index: int, marked: bool):
	var target = float(marked)
	var start = lifts.get(index,target)
	if start == target:
		lifts.erase(index)
		if not marked: return
	# Move only the artwork. The original button keeps its hit rectangle.
	button.self_modulate.a = 0.0
	var side = button.size.x
	if not button.has_node("RaisedFace"):
		var panel = Panel.new()
		panel.name = "CastShadow"
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.z_index = 1
		var box = StyleBoxFlat.new()
		box.bg_color = Color(0.03,0.015,0.006,0.48)
		box.shadow_color = Color(0,0,0,0.6)
		panel.add_theme_stylebox_override("panel",box)
		button.add_child(panel)
		var art = TextureRect.new()
		art.name = "RaisedFace"
		art.material = game.die_faces.icons
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.z_index = 2
		button.add_child(art)
	var shadow = button.get_node("CastShadow")
	shadow.show()
	shadow.size = button.size*0.94
	shadow.position = button.size*0.03
	var style = shadow.get_theme_stylebox("panel")
	style.set_corner_radius_all(roundi(side*0.16))
	style.shadow_size = maxi(2,roundi(side*0.12))
	style.shadow_offset = Vector2(0.035,0.055)*side
	var face = button.get_node("RaisedFace")
	face.show()
	face.texture = button.texture_normal
	face.size = button.size
	face.pivot_offset = button.size*0.5
	var update = func(amount: float):
		shadow.modulate.a = amount
		face.scale = Vector2.ONE*(1.0+0.115*amount)
		face.position = Vector2.UP*side*0.245*amount
	update.call(start)
	if start == target: return
	# Preserve progress when another bet updates the UI mid-animation.
	var tween = button.create_tween()
	lift_tweens[button] = tween
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(func(amount):
		lifts[index] = amount
		update.call(amount),start,target,0.135*absf(target-start))
	tween.tween_callback(func():
		lift_tweens.erase(button)
		lifts.erase(index)
		if not marked:
			button.self_modulate.a = 1.0
			face.hide()
			shadow.hide())

func toolbar(width: float, side: float):
	var size = Vector2.ONE*side
	if not graphics_button:
		var graphics = preload("res://scripts/graphics_button.gd").new()
		register_control("GraphicsButton",graphics,shared_controls)
		graphics_button = graphics
		graphics.setup(game)
		classic_materials[graphics] = graphics.material
	var button = graphics_button
	button.position = Vector2(width-side,side)
	button.size = size
	button.layout(game.classic)
	var last = Vector2(width-side,0)
	if game.view.showing_menu:
		image_button("MenuSettings",Sprites.ButtonIcon.MUSIC_ON,last,size,game.options.open,menu_controls,false,Sprites.ButtonIcon.MUSIC_ACTIVE)
	else:
		image_button("Exit",Sprites.ButtonIcon.EXIT,last,size,game.menu,play_controls,false,Sprites.ButtonIcon.EXIT_ACTIVE)

func refresh_layout():
	if not is_instance_valid(game.ui): return
	if not game.view.travelling:
		game.view.travel = 0.0 if game.state == game.State.MENU else 1.0
	game.view.layout_table(game.get_viewport().get_visible_rect().size)
	game.view.position_camera()
	if game.view.travelling and (game.view.travel < 0.5) != (game.state == game.State.MENU):
		return
	game.view.showing_menu = game.state == game.State.MENU
	if game.state != game.State.SWAP or game.render_classic: lifts.clear()
	if game.view.showing_menu != menu_visible:
		menu_visible = game.view.showing_menu
		for item in menu_controls: item.visible = game.view.showing_menu
		for item in play_controls: item.visible = not game.view.showing_menu
	if result_visible != (game.state == game.State.RESULT):
		result_visible = game.state == game.State.RESULT
		for item in result_controls: item.visible = result_visible
	var v = game.get_viewport().get_visible_rect().size
	# Keep the same pixel grid for all three toolbar slots across game states.
	var side = roundf(minf(clampf(v.y*0.12,104.0,160.0), minf(v.x*0.18,v.y*0.22)))
	# Keep both hands aligned. Stack the action buttons only when the
	# remaining space beside the lower hand cannot fit them side by side.
	# Prefer 96–162 px faces. Narrow screens must still fit the entire hand.
	var preferred = clampf(v.y/lerpf(660.0,560.0,smoothstep(600.0,1080.0,v.y)),96.0/72.0,2.25)
	var k = minf(minf(preferred,v.y/440.0),(v.x-side)/544.0)
	const ACTION_SCALE = 0.94
	var stacked = (544+224*ACTION_SCALE)*k > v.x
	if stacked: k = minf(k,v.x/(544+128*ACTION_SCALE))
	toolbar(v.x,side)
	if game.state == game.State.MENU:
		k = minf((v.x-2*(side+4))/300.0,minf(v.x/440.0,preferred))
		game.view.update_menu_camera()
		# Use the typical flame tip on the orbit axis so flicker never moves the buttons.
		var tip = game.camera.unproject_position(game.view.MENU_FOCUS+Vector3.UP*0.78).y
		game.view.position_camera()
		var menu_height = 65.0 if OS.has_feature("web") else 135.0
		k = minf(k,tip/(menu_height+12.0))
		var top = (tip-menu_height*k)*0.5
		menu_button(0,Vector2(v.x/2-150*k,top),Vector2(300,65)*k,game.new_game)
		if not OS.has_feature("web"):
			menu_button(1,Vector2(v.x/2-150*k,top+70*k),Vector2(300,65)*k,game.quit_game)
		return
	var actions = side/128.0 if v.y >= 1.25*v.x and stacked else k*ACTION_SCALE
	for who in range(2):
		layout_player(who, v, k)
	var rate_pos = v-Vector2(224,96)*actions
	if stacked: rate_pos = v-Vector2(112,224)*actions
	image_button("Rate",Sprites.ButtonIcon.RATE,rate_pos,Vector2(96,96)*actions,game.bet,play_controls,game.state!=game.State.BET,Sprites.ButtonIcon.RATE_ACTIVE,Sprites.ButtonIcon.RATE_LOCK)
	image_button("Throw",Sprites.ButtonIcon.THROW,v-Vector2(128,128)*actions,Vector2(128,128)*actions,game.throw_pressed,play_controls,game.state not in [game.State.BET,game.State.SWAP],Sprites.ButtonIcon.THROW_ACTIVE,Sprites.ButtonIcon.THROW_LOCK)
	if game.state == game.State.RESULT:
		layout_result(v,96.0*k,side,actions,stacked)

func layout_player(who: int, v: Vector2, k: float):
	var player = game.players[who]
	var y = v.y-96*k if who == game.HUMAN else 0.0
	var panel = Rect2(Vector2(0,y),Vector2(432,96)*k)
	# The HD atlas margins align its plank seams inside the classic frame.
	var original = game.tex("box_texture_1.png")
	var box = original if game.render_classic else preload("res://assets/box_texture_hd.tres")
	var backing = picture("backing"+str(who),box,panel.position,panel.size)
	classic_textures[backing] = original
	backing.material = null if game.render_classic else game.die_faces.backing
	for i in 5:
		var value = player.hand[i] if i < player.hand.size() else 0
		var marked = who == game.HUMAN and i in game.selected and game.state==game.State.SWAP
		var slot = hand_button(maxi(1,value),who,i,panel,who != game.HUMAN or game.state!=game.State.SWAP,marked)
		slot.visible = value > 0 and not (who == game.rolling_who and i in game.rolling_indices)
	var frame = picture("frame"+str(who),game.tex("frame_texture_1.png"),panel.position,panel.size)
	frame.material = null if game.render_classic else game.die_faces.frame
	var original_coin = game.tex("coin_texture_1.png")
	var original_pile = game.tex("rate.png")
	var balance = Vector2(440,8)
	var bet = Vector2(436,46)
	var origin = Vector2(0,y)
	var balance_icon = picture("balance_icon"+str(who),original_coin if game.render_classic else game.die_faces.coin,origin+balance*k,Vector2(32,32)*k)
	var bet_icon = picture("bet_icon"+str(who),original_pile if game.render_classic else game.die_faces.pile,origin+bet*k,Vector2(40,40)*k)
	classic_textures[balance_icon] = original_coin
	classic_textures[bet_icon] = original_pile
	for icon in [balance_icon, bet_icon]:
		icon.material = null if game.render_classic else game.die_faces.money_light
	balance_labels[who] = text_label("Money"+str(who),game.GameText.count_text(player.money),origin+(balance+Vector2(34,3.5))*k,Vector2(58,25)*k,true)
	bet_labels[who] = text_label("Bet"+str(who),game.GameText.count_text(player.bet),origin+(bet+Vector2(38,7.5))*k,Vector2(58,25)*k,true)

func layout_result(v: Vector2, panel: float, side: float, actions: float, stacked: bool):
	# Try fitting beside or between the right-hand controls. Keep the
	# largest centered scroll that clears both hands and all buttons.
	var s = Vector2.ZERO
	var p = Vector2.ZERO
	const aspect = 4.0/3.0
	for top in [panel, maxf(panel,2.0*side)]:
		for bottom in [panel, maxf(panel,(224 if stacked else 128)*actions)]:
			var margin = side if top < 2.0*side else 0.0
			if bottom < 128*actions:
				margin = maxf(margin,128*actions)
			if stacked and bottom < 224*actions:
				margin = maxf(margin,112*actions)
			var height = minf(v.y-top-bottom,(v.x-2.0*margin)/aspect)
			if height > s.y:
				s = Vector2(aspect,1.0)*height
				p = Vector2((v.x-s.x)*0.5,(v.y+top-bottom-height)*0.5)
	var original = game.tex("final_texture_1.png")
	var texture = original if game.render_classic else game.tex("final_texture_hd.png")
	var scroll = texture_button("ResultScroll",texture,p,s,game.throw_pressed,false,result_controls)
	classic_textures[scroll] = original
	scroll.material = null if game.render_classic else game.die_faces.backing
	text_label("ResultTitle",game.GameText.RESULTS[game.lang][game.result_index],p+Vector2(s.x*0.19,s.y*0.24),Vector2(s.x*0.62,s.y*0.16))
	text_label("ResultFirst",game.GameText.COMBOS[game.lang][game.result_combos[0]],p+Vector2(s.x*0.2,s.y*0.41),Vector2(s.x*0.6,s.y*0.065))
	text_label("ResultVs","vs",p+Vector2(s.x*0.4,s.y*0.48),Vector2(s.x*0.2,s.y*0.055))
	text_label("ResultSecond",game.GameText.COMBOS[game.lang][game.result_combos[1]],p+Vector2(s.x*0.2,s.y*0.54),Vector2(s.x*0.6,s.y*0.065))
	if game.players[game.HUMAN].money==0 or game.players[game.CPU].money==0:
		var index = 0 if game.players[game.HUMAN].money==0 else 1
		for j in range(2):
			text_label("ResultExtra"+str(j),game.GameText.EXTRA[game.lang][index][j],p+Vector2(s.x*0.2,s.y*(0.64+j*0.065)),Vector2(s.x*0.6,s.y*0.065)).show()
	elif controls.has("ResultExtra0"):
		controls.ResultExtra0.hide()
		controls.ResultExtra1.hide()
