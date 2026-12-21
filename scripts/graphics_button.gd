extends TextureButton

var frames: Array[Texture2D]
var phase := 0.0

func setup(game):
	ignore_texture_size = true
	stretch_mode = STRETCH_SCALE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for i in range(1,26): frames.append(game.tex("fire1_%02d.png"%i))
	material = ShaderMaterial.new()
	material.shader = preload("res://shaders/graphics_flame.gdshader")
	pressed.connect(game.toggle_graphics,CONNECT_DEFERRED)
	mouse_entered.connect(func():
		if not game.touch_input: set_process(true))
	mouse_exited.connect(stop_preview)
	visibility_changed.connect(stop_preview)
	stop_preview()

func stop_preview():
	set_process(false)
	phase = 0.0
	_process(0.0)

func _process(delta):
	phase += delta
	texture_normal = frames[int(phase*13)%25]
	material.set_shader_parameter("phase",phase)

func layout(classic: bool):
	material.set_shader_parameter("classic",classic)
