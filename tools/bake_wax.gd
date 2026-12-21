# Run godot --headless --script tools/bake_wax.gd to regenerate the HD wax color variation and bump height.
extends SceneTree

const SIZE = 256

func _initialize():
	var noise = FastNoiseLite.new()
	noise.seed = 726
	noise.frequency = 0.018
	noise.fractal_octaves = 2
	var clouds = noise.get_image(SIZE,SIZE)
	# Keep the original cloud mask in red and bake the fine fBM relief in green.
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.frequency = 7.0/SIZE
	noise.fractal_octaves = 10
	noise.fractal_gain = 0.7
	var height = noise.get_image(SIZE,SIZE)
	var wax = Image.create(SIZE,SIZE,false,Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			wax.set_pixel(x,y,Color(clouds.get_pixel(x,y).r,height.get_pixel(x,y).r,0))
	quit(wax.save_png("res://assets/wax_grain.png"))
