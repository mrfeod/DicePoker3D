extends SceneTree

func _initialize():
	var pacing = preload("res://scripts/frame_pacing.gd").new()
	for hz in [60,90,120,144]:
		pacing.reset(hz)
		simulate(pacing,hz/2,1.5)
		assert(not pacing.half)
		simulate(pacing,hz,1.0)
		simulate(pacing,hz/2,2.6)
		assert(pacing.half)
		simulate(pacing,hz/2,8.8)
		assert(pacing.half)
		while pacing.half: pacing.advance(roundi(2e6/hz))
		assert(pacing.probing)
		simulate(pacing,hz,1.0)
		assert(not pacing.half and not pacing.probing)
	pacing.free()
	print("Frame pacing OK")
	quit()

func simulate(pacing, fps: int, seconds: float):
	for i in roundi(fps*seconds):
		pacing.advance(roundi(1e6/fps))
