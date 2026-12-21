# godot --headless --script tools/bake_marble.gd
# Each row-major group of six tiles belongs to one die. RG = slope, B = ivory tone.
extends SceneTree

const TILE = 128
const GRID = 8

func _initialize():
	var atlas = Image.create(GRID*TILE,GRID*TILE,false,Image.FORMAT_RGB8)
	var veins = FastNoiseLite.new()
	veins.noise_type = FastNoiseLite.TYPE_CELLULAR
	veins.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	veins.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	veins.fractal_type = FastNoiseLite.FRACTAL_NONE
	veins.frequency = 0.022
	veins.domain_warp_enabled = true
	veins.domain_warp_frequency = 0.035
	veins.domain_warp_amplitude = 23.0
	veins.domain_warp_fractal_octaves = 4
	var clouds = FastNoiseLite.new()
	clouds.frequency = 0.039
	clouds.fractal_octaves = 5
	for tile in 60:
		veins.seed = 371+tile*101
		clouds.seed = 815+tile*37
		var origin = Vector2i(tile%GRID,tile/GRID)*TILE
		var heights = PackedFloat32Array()
		# Extra border keeps the relief independent of neighboring faces.
		var stride = TILE+2
		for y in stride:
			for x in stride:
				var n = clouds.get_noise_2d(x,y)
				var d = 1.0+veins.get_noise_2d(x,y)
				var line = 1.0-smoothstep(0.0,0.085,d)
				var fine = clouds.get_noise_2d(4*x,4*y)
				heights.append(clampf(0.95+0.085*n+0.045*fine-line*(0.14+0.12*n+0.09*fine),0.0,1.0))
		for y in TILE:
			for x in TILE:
				var i = (y+1)*stride+x+1
				var dx = heights[i-1]-heights[i+1]
				var dy = heights[i-stride]-heights[i+stride]
				atlas.set_pixel(origin.x+x,origin.y+y,Color(0.5+dx*0.42,0.5+dy*0.42,heights[i]))
	quit(atlas.save_png("res://assets/cube_relief.png"))
