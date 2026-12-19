extends RefCounted

# The atlas follows the same face order used to score the 3D dice.
const NORMALS = [Vector3.BACK, Vector3.UP, Vector3.RIGHT, Vector3.LEFT, Vector3.DOWN, Vector3.FORWARD]
const TILE = 256
const LIT = preload("res://assets/hand_lit.png")
const UNLIT = preload("res://assets/hand_unlit.png")
var faces: Array[AtlasTexture] = []

func _init():
	for i in range(NORMALS.size()):
		var face = AtlasTexture.new()
		face.atlas = LIT
		face.region = Rect2(Vector2(i%3,floori(i/3.0))*TILE,Vector2.ONE*TILE)
		face.filter_clip = true
		faces.append(face)

func set_candle_lit(lit: bool):
	# Keep existing buttons and selection tints when the candle changes.
	for face in faces:
		face.atlas = LIT if lit else UNLIT
