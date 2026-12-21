# Run godot --windowed --script tools/bake_splash.gd from the project root.
extends SceneTree

class Title extends Node2D:
	const SIZE = Vector2i(1600,900)
	const TITLE = "Dice Poker 3D"
	const SUBTITLE = "REMASTERED"
	var face = FontFile.new()
	var subtitle_font = FontVariation.new()

	func _draw():
		draw_rect(Rect2(Vector2.ZERO,SIZE),Color.BLACK)
		var size = 160
		while face.get_string_size(TITLE,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x > 920:
			size -= 1
		var width = face.get_string_size(TITLE,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		var left = round((SIZE.x-width-352)/2)
		draw_texture_rect(preload("res://tools/splash_skull.png"),Rect2(left,296,308,308),false)
		var x = left+352
		draw_string(face,Vector2(x,462),TITLE,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color.WHITE)
		subtitle_font.base_font = face
		subtitle_font.spacing_glyph = 11
		var sub_width = subtitle_font.get_string_size(SUBTITLE,HORIZONTAL_ALIGNMENT_LEFT,-1,50).x
		draw_string(subtitle_font,Vector2(round(x+(width-sub_width+11)/2),555),
			SUBTITLE,HORIZONTAL_ALIGNMENT_LEFT,-1,50,Color.WHITE)

func _initialize():
	bake.call_deferred()

func bake():
	var result = bake_fire()
	if result != OK:
		push_error("Could not bake web flame")
		quit(result)
		return
	var vp = SubViewport.new()
	vp.size = Title.SIZE
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var title = Title.new()
	var error = title.face.load_dynamic_font("res://original_src/desktop/data/Pirates_Font.ttf")
	if error != OK:
		push_error("Could not load the original game font")
		quit(1)
		return
	vp.add_child(title)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	quit(vp.get_texture().get_image().save_png("res://assets/boot.png"))

# Embed the classic animation so it is available before the game pack loads.
func bake_fire():
	var strip = Image.create(32*25,32,false,Image.FORMAT_RGBA8)
	for i in 25:
		var frame = Image.new()
		if frame.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/fire1_%02d.png" % (i+1))) != OK:
			return ERR_INVALID_DATA
		if not frame or frame.get_size() != Vector2i(32,32):
			return ERR_INVALID_DATA
		frame.convert(Image.FORMAT_RGBA8)
		strip.blit_rect(frame,Rect2i(0,0,32,32),Vector2i(i*32,0))
	var path = "res://web/shell.html"
	var html = FileAccess.get_file_as_string(path)
	var marker = "data:image/png;base64,"
	var start = html.find(marker)
	if start < 0:
		return ERR_INVALID_DATA
	start += marker.length()
	var end = html.find("'",start)
	if end < 0:
		return ERR_INVALID_DATA
	var output = FileAccess.open(path,FileAccess.WRITE)
	if not output:
		return FileAccess.get_open_error()
	output.store_string(html.left(start)+Marshalls.raw_to_base64(strip.save_png_to_buffer())+html.substr(end))
	return output.get_error()
