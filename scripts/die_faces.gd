extends RefCounted

# The atlas follows the same face order used to score the 3D dice.
const NORMALS = [Vector3.BACK, Vector3.UP, Vector3.RIGHT, Vector3.LEFT, Vector3.DOWN, Vector3.FORWARD]
const TILE = 256
const LIT = preload("res://assets/hand_lit.png")
const UNLIT = preload("res://assets/hand_unlit.png")
var faces: Array[AtlasTexture] = []

var coin = tile_at(3,0)
var pile = tile_at(3,1)

func tile_at(column: int, row: int) -> AtlasTexture:
	var tile = AtlasTexture.new()
	tile.atlas = LIT
	tile.region = Rect2(Vector2(column,row)*TILE,Vector2.ONE*TILE)
	tile.filter_clip = true
	return tile

func _init():
	for i in range(NORMALS.size()):
		faces.append(tile_at(i%3,floori(i/3.0)))

func set_candle_lit(lit: bool):
	# Keep existing buttons and selection tints when the candle changes.
	var atlas = LIT if lit else UNLIT
	for face in faces:
		face.atlas = atlas
	coin.atlas = atlas
	pile.atlas = atlas
