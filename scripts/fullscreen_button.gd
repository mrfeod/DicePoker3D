extends TextureButton

static func available() -> bool:
	return not OS.has_feature("web") or JavaScriptBridge.eval("!!document.fullscreenEnabled")

func _ready():
	name = "FullscreenButton"
	update_icon()
	ignore_texture_size = true
	stretch_mode = STRETCH_SCALE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pressed.connect(toggle)

func is_fullscreen() -> bool:
	return get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]

func toggle():
	var window = get_window()
	window.mode = Window.MODE_WINDOWED if is_fullscreen() else Window.MODE_FULLSCREEN

# The browser can also leave fullscreen via Escape or a system gesture.
var fullscreen: bool

func _process(_delta):
	if fullscreen != is_fullscreen():
		update_icon()

func update_icon():
	fullscreen = is_fullscreen()
	var icon = "res://assets/button_collapse" if fullscreen else "res://assets/button_expand"
	texture_normal = load(icon+".png")
	var hover_enabled := texture_pressed == null or texture_hover != null
	texture_pressed = load(icon+"_active.png")
	if hover_enabled: texture_hover = texture_pressed
