# Run godot --headless --script tools/bake_web_icons.gd from the project root.
extends SceneTree

# Center of the skull including the bandana, excluding the pistols.
const CENTER = Vector2i(260, 200)
const SIDE = 502
const FAVICON_SIDE = 428

func _initialize():
	var src = Image.load_from_file("res://tools/splash_skull.png")
	src.convert(Image.FORMAT_RGBA8)
	var base = Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	base.fill(Color.BLACK)
	base.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), base.get_size() / 2 - CENTER)
	base.convert(Image.FORMAT_RGB8)

	var names = {128: "favicon", 180: "apple-touch-icon"}
	for size in [128, 144, 180, 192, 512]:
		var icon = base.duplicate()
		if size == 128:
			var crop = Vector2i.ONE * FAVICON_SIDE
			icon = src.get_region(Rect2i(CENTER - crop / 2, crop))
			icon.fix_alpha_edges()
		icon.resize(size, size, Image.INTERPOLATE_LANCZOS)
		var filename = names.get(size, "skull-%d" % size)
		if icon.save_png("res://web/icons/%s.png" % filename) != OK:
			quit(1)
			return
	quit()
