extends Button

static func available() -> bool:
	return not OS.has_feature("web") or JavaScriptBridge.eval("!!document.fullscreenEnabled")

func _ready():
	toggle_mode = true
	pressed.connect(toggle)
	get_viewport().size_changed.connect(sync,CONNECT_DEFERRED)
	sync()

func sync():
	set_pressed_no_signal(get_window().mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN])

func toggle_from_key():
	sync()
	set_pressed_no_signal(not button_pressed)
	toggle()

func toggle():
	var window = get_window()
	if OS.has_feature("web"):
		# Browser fullscreen must start inside the user gesture.
		window.mode = Window.MODE_FULLSCREEN if button_pressed else Window.MODE_WINDOWED
	elif OS.has_feature("macos"):
		switch_mac(window,button_pressed)
	else:
		window.mode = Window.MODE_FULLSCREEN if button_pressed else Window.MODE_MAXIMIZED
	sync.call_deferred()

func switch_mac(window: Window, enter: bool):
	if enter:
		# Godot unzooms a maximized macOS window before entering fullscreen.
		# Move one logical point off the maximized bounds to skip that animation.
		if window.mode == Window.MODE_MAXIMIZED:
			window.size.x -= ceili(DisplayServer.screen_get_scale(window.current_screen))
		window.mode = Window.MODE_FULLSCREEN
		return
	# Bound the native restore size before AppKit restores the initial window.
	var minimum = window.min_size
	window.min_size = window.size
	window.mode = Window.MODE_WINDOWED
	window.min_size = minimum
	fit_desktop(window)
	# The Dock may change the usable area at the end of the Space transition.
	await get_tree().create_timer(0.65).timeout
	if window.mode == Window.MODE_WINDOWED: fit_desktop(window)

func fit_desktop(window: Window):
	var work = DisplayServer.screen_get_usable_rect(window.current_screen)
	var frame = window.get_size_with_decorations()-window.size
	var offset = window.position-window.get_position_with_decorations()
	window.size = work.size-frame
	window.position = work.position+offset
