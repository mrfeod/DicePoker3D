extends Control

const GameText = preload("res://scripts/game_text.gd")
const INK = Color.WHITE
const RED = Color("ff3333")
var music := Button.new()
var fullscreen := preload("res://scripts/fullscreen_button.gd").new()
var flags := [Button.new(),Button.new()]
var back := Button.new()
var game
var held: Button

func setup(owner_game):
	game = owner_game
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for b in [music,fullscreen]+flags+[back]:
		GameText.style_button(b)
		# Tint the entire switch in draw_switch, including the built-in caption.
		if b in [music,fullscreen]:
			b.toggle_mode = true
			b.add_theme_color_override("font_pressed_color",INK)
		b.button_down.connect(set_held.bind(b,true))
		b.button_up.connect(set_held.bind(b,false))
		game.bind_button(b)
		add_child(b)
	back.pressed.connect(dismiss)
	music.pressed.connect(game.toggle_music)
	fullscreen.visible = game.show_fullscreen
	music.draw.connect(draw_switch.bind(music))
	fullscreen.draw.connect(draw_switch.bind(fullscreen))
	for i in 2:
		var b = flags[i]
		var code = ["ru","en"][i]
		b.draw.connect(draw_flag.bind(b,code))
		b.pressed.connect(game.choose_language.bind(code))
	resized.connect(layout)
	hide()

func set_held(button: Button, down: bool):
	if down and not game.touch_input: return
	if not down and held != button: return
	held = button if down else null
	GameText.set_hover(button,game.touch_input and not down)

func highlighted(button: Button) -> bool:
	if game.touch_input: return button == held and button.is_hovered()
	return button.is_hovered() or button.has_focus()

func open():
	game.ui.hide()
	show()
	fullscreen.sync()
	layout()
	game.update_hover.call_deferred()

func dismiss():
	hide()
	game.ui.show()
	game.update_hover.call_deferred()

func layout():
	if not visible: return
	music.set_pressed_no_signal(game.music_enabled)
	var rows = 4 if game.show_fullscreen else 3
	var tip = game.camera.unproject_position(game.view.MENU_FOCUS+Vector3.UP*0.78).y
	var h = minf(146.0,minf(tip/(rows+0.12),size.x/5.55))
	var start = Vector2(size.x*0.5-2.7*h,(tip-rows*h)*0.5)
	var row = Vector2(0,h)
	var items = [music,fullscreen,back]
	var words = GameText.OPTIONS[game.lang]
	var pixels = GameText.menu_size(GameText.OPTIONS,Vector2(4.35,1)*h)
	for i in items.size():
		var b = items[i]
		GameText.fit_caption(b,words[i],Vector2(4.35,1)*h,4,pixels,GameText.OPTIONS["en" if game.lang == "ru" else "ru"][i])
		if b != back:
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size = Vector2(5.4,1)*h
		b.queue_redraw()
	music.position = start
	fullscreen.position = start+row
	back.position = start+row*(rows-1)
	for i in 2:
		flags[i].position = start+row*(rows-2)+Vector2(1.15+i*1.6,0)*h
		flags[i].size = Vector2(1.5,1)*h
		flags[i].queue_redraw()

func draw_switch(b: Button):
	b.self_modulate = RED if highlighted(b) else INK
	var h = b.size.y
	var r = h*0.205
	var c = Vector2(b.size.x-h*0.46,h*0.5)
	b.draw_rect(Rect2(c-Vector2.ONE*r,Vector2.ONE*2*r),INK,false,r*0.18,true)
	if b.button_pressed:
		b.draw_polyline(PackedVector2Array([c+Vector2(-0.7,0)*r,c+Vector2(-0.1,0.65)*r,c+Vector2(1.2,-1.35)*r]),INK,r*0.38,true)

func draw_flag(b: Button, code: String):
	var w = b.size.x*0.52
	var h = w*0.59
	var p = (b.size-Vector2(w,h))*0.5
	var rect = Rect2(p,Vector2(w,h))
	if game.lang == code or highlighted(b):
		b.draw_rect(rect.grow(w*0.055),INK if game.lang == code else RED,false,w*0.035)
	b.draw_set_transform(p)
	if code == "ru":
		for i in 3:
			b.draw_rect(Rect2(0,i*h/3,w,h/3+0.5),[Color("fffaf0"),Color("164593"),Color("c23030")][i])
	else:
		b.draw_rect(Rect2(0,0,w,h),Color("183569"))
		for light in [true,false]:
			var tint = Color("fffaf0") if light else Color("c23030")
			for slope in [-1,1]:
				var points := PackedVector2Array()
				var stripe = 0.13 if light else 0.055
				for v in [Vector2(0,0),Vector2(stripe,0),Vector2(1,1-stripe),Vector2(1,1),Vector2(1-stripe,1),Vector2(0,stripe)]:
					points.append(Vector2(v.x*w,(v.y if slope>0 else 1-v.y)*h))
				b.draw_colored_polygon(points,tint)
		for light in [true,false]:
			var tint = Color("fffaf0") if light else Color("c23030")
			var width = h*(0.32 if light else 0.19)
			b.draw_rect(Rect2(0,(h-width)/2,w,width),tint)
			b.draw_rect(Rect2((w-width)/2,0,width,h),tint)
	b.draw_set_transform(Vector2.ZERO)
	b.draw_rect(rect,Color("2b160d"),false,1.0)
