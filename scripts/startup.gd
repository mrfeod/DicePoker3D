extends CanvasLayer

# Native builds draw one cover before the parent initializes the table.
# The web shell already has its own cover while WebAssembly loads.
func _ready():
	if OS.has_feature("web") or DisplayServer.get_name() == "headless" or OS.get_cmdline_args().has("--script"): return
	show_cover(get_parent())
	RenderingServer.force_draw()
var web_loader
var fuse: Fuse

class Fuse extends Control:
	# Same repeating tile as --rope in web/shell.html.
	const ROPE = """<svg xmlns="http://www.w3.org/2000/svg" width="60" height="18" viewBox="0 0 60 18">
<linearGradient id="h" x2="0" y2="1"><stop stop-color="#422817"/><stop offset=".28" stop-color="#ac7847"/><stop offset=".55" stop-color="#75502e"/><stop offset=".84" stop-color="#392313"/><stop offset="1" stop-color="#160d07"/></linearGradient>
<g id="s" transform="translate(-6 1) skewX(34)">
<path d="M0 6Q0 0 5 1L12 0Q16 2 15 8L15 13Q13 17 9 16L3 16Q-1 14 0 6" fill="url(#h)" stroke="#1e1108" stroke-width="1.6"/>
<path d="M3 2Q2 6 4 14M7 0L6 9M10 6L11 16M13 2L12 10" stroke="#291408" stroke-width="1.4" opacity=".74" fill="none"/>
<path d="M4 1L5 10M8 3L8 12M11 2L11 5" stroke="#e2b37a" opacity=".56"/></g>
<use href="#s" x="-15"/><use href="#s" x="15" y="1"/><use href="#s" x="30" y="-.7"/><use href="#s" x="45"/><use href="#s" x="60"/>
<path d="M5 7L6 1 11 0M21 11L17 4 12 2M37 8L36 2 32 0M47 14L41 17M53 8L48 4" stroke="#b28857" opacity=".76" fill="none"/></svg>"""
	var frames := []
	var rope: Texture2D
	var ember: GradientTexture2D
	var elapsed := 0.0
	var fraction := 0.0
	var transition: Tween

	func _ready():
		mouse_filter = MOUSE_FILTER_IGNORE
		texture_repeat = TEXTURE_REPEAT_ENABLED
		var image = Image.new()
		image.load_svg_from_string(ROPE,2.0)
		rope = ImageTexture.create_from_image(image)
		ember = GradientTexture2D.new()
		ember.fill = GradientTexture2D.FILL_RADIAL
		ember.fill_from = Vector2(0.5,0.5)
		ember.fill_to = Vector2(1,0.5)
		ember.gradient = Gradient.new()
		ember.gradient.offsets = PackedFloat32Array([0,0.04,0.12,0.21,0.29,1])
		ember.gradient.colors = PackedColorArray([Color.WHITE,Color.WHITE,Color("ffdc58"),Color("ff5500"),Color("ff63079c"),Color("ff630700")])

	func advance(value: float):
		if transition: transition.kill()
		transition = create_tween()
		transition.tween_property(self,"fraction",value,0.22)

	func _process(delta):
		elapsed += delta
		queue_redraw()

	func _draw():
		var w = minf(size.x*0.8,size.y*1.25)
		var h = clampf(size.y*0.0165,11,21)
		var em = clampf(size.y*0.0155,10,19)
		var start = Vector2((size.x-w)*0.5,size.y-maxf(16,size.y*0.06)-h)
		# Draw the weave once. Only a translucent char layer grows behind the ember.
		var length = roundf(fraction*w)
		var tip = start+Vector2(length,h*0.5)
		var density = rope.get_height()/h
		draw_texture_rect_region(rope,Rect2(start,Vector2(w,h)),Rect2(0,0,w*density,rope.get_height()),Color.WHITE,false,false)
		if length > 0:
			draw_rect(Rect2(start,Vector2(length,h)),Color(0.0,0.0,0.0,0.68))
		draw_texture_rect(ember,Rect2(tip-Vector2.ONE*em*2.7,Vector2.ONE*em*5.4),false)
		var side = em*5.44
		draw_set_transform(tip+Vector2(0.384,0.832)*em,deg_to_rad(-15))
		draw_texture_rect(frames[int(elapsed*13)%25],Rect2(-side*0.5,-side,side,side),false)
		draw_set_transform(Vector2.ZERO)
		for i in 3:
			var phase = fmod((elapsed+(0.32 if i == 1 else 0.0))/(0.94 if i == 2 else 0.71),1.0)
			var t = 1.0-(1.0-phase)*(1.0-phase)
			var pos = tip+Vector2([-2.8,-1.4,1.0][i],-3.4)*em*t
			var radius = 5.0*(1.0-0.7*t)
			var alpha = minf(t*5.0,(1.0-t)*1.25)
			draw_texture_rect(ember,Rect2(pos-Vector2.ONE*radius,Vector2.ONE*radius*2),false,Color(1,1,1,alpha))


func show_cover(game):
	if fuse: return
	if OS.has_feature("web"):
		web_loader = JavaScriptBridge.get_interface("diceLoading")
		if web_loader != null: return
	var cover = ColorRect.new()
	cover.color = Color.BLACK
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The fuse overlays the reserved margin without resizing the title.
	var image = Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/boot.png")) == OK:
		var title = TextureRect.new()
		title.texture = ImageTexture.create_from_image(image)
		title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cover.add_child(title)
		title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fuse = Fuse.new()
	fuse.frames = game.candle.fire_frames
	cover.add_child(fuse)
	fuse.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func progress(fraction: float):
	if web_loader != null:
		web_loader.progress(80.0 + 20.0*fraction)
	else:
		fuse.advance(fraction)

func prepare(game):
	game.warming_up = true
	game.ui.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	game.ui.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	show_cover(game)
	progress(0.05)
	await RenderingServer.frame_post_draw

	# Draw both graphics modes. Loading a shader alone does not compile its
	# light, shadow and canvas variants on a Compatibility renderer.
	var original = game.classic
	game.state = game.State.SWAP
	game.players[0].hand = [1]
	for classic in [not original,original]:
		game.set_classic(classic)
		game.refresh()
		progress(0.15 if classic != original else 0.45)
		await RenderingServer.frame_post_draw
		# Each HD marble pattern has its own material buffer.
		var dice := []
		for i in (1 if classic else game.art.dice_materials.size()):
			var die = preview_piece(game,"dice",Vector3(-5+i%5,0.5,2+i/5))
			if not classic:
				die.surface.material_override = game.art.dice_materials[i]
			dice.append(die)
		var coin = preview_piece(game,"coin",Vector3(1,game.physics.COIN_SIZE*0.05,3))
		if not classic: game.shadows.sync(dice,[coin],true)
		await RenderingServer.frame_post_draw
		if not classic:
			for body in dice + [coin]:
				var surface = body.surface
				surface.material_override = game.art.fade_materials[surface.material_override]
			game.shadows.filter_table()
			await RenderingServer.frame_post_draw
			game.shadows.sync([],[],true)
		coin.free()
		for die in dice: die.free()

	# Draw the result scroll once under the cover.
	game.state = game.State.RESULT
	game.refresh()
	game.transition.prepare_hud()
	game.transition.warm_pieces()
	progress(0.60)
	await RenderingServer.frame_post_draw

	# Yield between batches, especially on single-threaded web builds.
	var pending := PackedStringArray()
	for file in ResourceLoader.list_directory(game.A):
		if file.ends_with(".png") and file not in ["boot.png","icon.png"]:
			pending.append(file)
	var start = Time.get_ticks_usec()
	for i in pending.size():
		game.tex(pending[i])
		if Time.get_ticks_usec()-start >= 3500:
			progress(0.65+0.30*i/pending.size())
			await RenderingServer.frame_post_draw
			start = Time.get_ticks_usec()
	game.players[0].hand.clear()
	game.state = game.State.MENU
	game.refresh()
	# Compile the composite and allocate its viewport while the cover is up.
	game.transition.begin(game.classic)
	game.transition.sync_view(0.0)
	progress(0.98)
	await RenderingServer.frame_post_draw
	game.transition.stop()
	if fuse and DisplayServer.get_name() != "headless":
		fuse.advance(1.0)
		await fuse.transition.finished
		await RenderingServer.frame_post_draw
	game.ui.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	game.ui.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	game.warming_up = false
	if web_loader != null: web_loader.finish()
	queue_free()

# No collision shapes, random launches or changes to the real dice/coin lists.
func preview_piece(game, kind: String, pos: Vector3) -> RigidBody3D:
	var body = game.physics.Piece.new()
	body.freeze = true
	body.position = pos
	add_child(body)
	var die = kind == "dice"
	game.art.visual(body,kind,Vector3.ONE if die else Vector3.ONE*game.physics.COIN_SIZE)
	game.art.add_contact(body,pos.y,1.03 if die else game.physics.COIN_SIZE*0.76,die)
	return body
