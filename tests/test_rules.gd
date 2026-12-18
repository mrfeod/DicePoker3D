extends SceneTree
const Rules = preload("res://scripts/rules.gd")
func _initialize():
	var cases = [
		[[1,2,3,5,6],Vector2i(0,17)],
		[[1,2,3,6,6],Vector2i(1,6)],
		[[1,1,4,6,6],Vector2i(2,7)],
		[[2,2,2,4,6],Vector2i(3,2)],
		[[2,3,4,5,6],Vector2i(4,2)],
		[[2,2,2,5,5],Vector2i(5,7)],
		[[1,6,6,6,6],Vector2i(6,6)],
		[[5,5,5,5,5],Vector2i(7,5)],
	]
	for c in cases:
		if Rules.score(c[0]) != c[1]:
			push_error("Unexpected score: %s" % str(c[0]))
			quit(1)
			return
	if Rules.ai_swap([1,2,2,2,6],2) != [0,4] or Rules.ai_swap([1,2,2,2,6],1) != [] or Rules.ai_swap([1,2,3,4,5],20) != []:
		push_error("AI strategy mismatch")
		quit(1)
		return
	print("Poker Dice rules OK")
	quit(0)
