extends Node

# Use wall time, including time spent waiting for the display.
const SAMPLE_US := 500_000
const RETRY_US := 8_000_000
var hz := 0
var half := false
var probing := false
var elapsed := 0
var frames := 0
var slow_samples := 0
var last_tick := 0
var next_check := 0
var screen := -1
var original_cap := 0
var web := OS.has_feature("web")

func _ready():
	original_cap = Engine.max_fps
	if DisplayServer.get_name() == "headless" or original_cap > 0:
		set_process(false)
		return
	if web:
		# Measure browser callbacks independently of Godot skipping frames.
		JavaScriptBridge.eval("""
			window.diceRefresh = 0;
			window.diceRaf = requestAnimationFrame(function sample(t) {
				const d = t - (sample.last || t);
				sample.last = t;
				const times = sample.times ||= [];
				if (d > 3 && d < 45) times.push(d);
				if (times.length >= 90) {
					times.sort((a,b) => a-b);
					const fps = 1000 / times[15];
					const rates = [30, 50, 60, 72, 75, 90, 100, 120, 144, 165, 180, 240];
					window.diceRefresh = rates.reduce((a,b) => Math.abs(fps-a) < Math.abs(fps-b) ? a : b);
					times.length = 0;
				}
				window.diceRaf = requestAnimationFrame(sample);
			});
		""")

func _exit_tree():
	if not is_processing(): return
	if web:
		JavaScriptBridge.eval("cancelAnimationFrame(window.diceRaf)")
	Engine.max_fps = original_cap

func _process(_delta):
	var now = Time.get_ticks_usec()
	if now >= next_check:
		next_check = now + 1_000_000
		var monitor = get_window().current_screen
		var rate = int(JavaScriptBridge.eval("window.diceRefresh")) if web else roundi(DisplayServer.screen_get_refresh_rate(monitor))
		if not web and rate <= 0: rate = 60
		if monitor != screen or rate != hz:
			screen = monitor
			reset(rate)
			last_tick = now
	var dt = now - last_tick
	last_tick = now
	if hz <= 0: return
	advance(dt)
	var cap = roundi(hz*0.5) if half else (0 if web else hz)
	if Engine.max_fps != cap: Engine.max_fps = cap

func reset(rate: int):
	hz = rate
	half = false
	probing = false
	slow_samples = 0
	elapsed = 0
	frames = 0

func advance(dt: int):
	if dt <= 0: return
	if dt > SAMPLE_US:
		reset(hz)
		return
	elapsed += dt
	if half:
		if elapsed >= RETRY_US:
			half = false
			probing = true
			elapsed = 0
		return
	frames += 1
	if elapsed + 100 < SAMPLE_US: return
	var fps = frames*1_000_000.0/elapsed
	if probing:
		half = fps < hz*0.95
		probing = false
	else:
		slow_samples = slow_samples+1 if fps < hz*0.90 else 0
		half = slow_samples >= 4
	if half: slow_samples = 0
	elapsed = 0
	frames = 0
