# Run with godot --headless --script tools/bake_relief.gd from the project root.
# RG stores a signed height gradient, B the joint depth for wood or cavity contrast for other materials.
extends SceneTree

func _initialize():
	for name in ["table","coin","cube"]:
		var file = name+"_texture_hd.png" if name == "table" else name+"_texture_1.png"
		var source = Image.load_from_file("res://assets/"+file)
		var w = source.get_width()
		var h = source.get_height()
		var heights = PackedFloat32Array()
		for y in h:
			for x in w:
				var c = source.get_pixel(x,y)
				var luma = c.r*0.3+c.g*0.6+c.b*0.1
				if name == "cube":
					# Deep recesses for pips, much shallower cracks in the bone.
					luma = 0.65*smoothstep(0.1,0.8,luma)+0.35*luma
				heights.append(luma)
		var packed = Image.create(w,h,false,Image.FORMAT_RGB8)
		var strength = 0.12 if name == "table" else 0.45
		for y in h:
			for x in w:
				var slope = Vector2.ZERO
				var cavity = 0.0
				for r in [1,2,4]:
					var a = heights[y*w+posmod(x-r,w)]
					var b = heights[y*w+(x+r)%w]
					var c = heights[posmod(y-r,h)*w+x]
					var d = heights[((y+r)%h)*w+x]
					slope += Vector2(a-b,c-d)/r
					cavity += heights[y*w+x]-(a+b+c+d)*0.25
				var blue = 0.0 if name == "table" else 0.5+cavity*0.85
				packed.set_pixel(x,y,Color(0.5+slope.x*strength,0.5+slope.y*strength,blue))
		if name == "table":
			bevel_boards(packed,heights)
		if packed.save_png("res://assets/"+name+"_relief.png") != OK:
			quit(1)
			return
	quit()

# Approximate joint centers in the 2048px HD board scan. Follow the actual
# dark edges locally, averaging along each plank to ignore scratches.
func bevel_boards(packed: Image, heights: PackedFloat32Array):
	var w = packed.get_width()
	var h = packed.get_height()
	for y in h:
		for center in [0,258,519,786,1053,1283,1546,1811]:
			var left = 0.0
			var right = 0.0
			for i in range(-10,11):
				var mean = 0.0
				var x = posmod(center+i,w)
				for j in range(-12,13,3):
					mean += heights[posmod(y+j,h)*w+x]
				var dark = 1.0-smoothstep(0.10,0.26,mean/9.0)
				if i < 0:
					left += dark
				else:
					right += dark
			for i in range(-20,21):
				var x = posmod(center+i,w)
				var p = packed.get_pixel(x,y)
				var u = i+0.5
				var distance = maxf(-left-u,u-right)
				var bevel = smoothstep(-2.0,1.0,distance)*(1.0-smoothstep(1.0,8.0,distance))
				p.r += (0.42 if u < 0 else -0.42)*bevel
				p.b = 1.0-smoothstep(-2.0,4.0,distance)
				packed.set_pixel(x,y,p)
