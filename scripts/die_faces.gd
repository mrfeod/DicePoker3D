extends RefCounted

# The atlas follows the same face order used to score the 3D dice.
const NORMALS = [Vector3.BACK, Vector3.UP, Vector3.RIGHT, Vector3.LEFT, Vector3.DOWN, Vector3.FORWARD]
const TILE = 128
const GRID = 8
const DICE = 10
const COIN = DICE*6
const LIT = preload("res://assets/hand_lit.png")
const UNLIT = preload("res://assets/hand_unlit.png")
var faces: Array[AtlasTexture] = []
var coin = tile_at(COIN)
var pile = tile_at(COIN+1)
var icons = ShaderMaterial.new()
var frame = preload("res://assets/frame_texture_hd.tres").duplicate()
var level := -1.0

static func tile_origin(index: int) -> Vector2i:
	return Vector2i(index%GRID,index/GRID)*TILE

func tile_at(index: int) -> AtlasTexture:
	var tile = AtlasTexture.new()
	tile.atlas = LIT
	tile.region = Rect2(tile_origin(index),Vector2.ONE*TILE)
	tile.filter_clip = true
	return tile

func _init():
	icons.shader = preload("res://shaders/hand_icons.gdshader")
	icons.set_shader_parameter("moonlit",UNLIT)
	for i in COIN:
		faces.append(tile_at(i))

func set_light(value: float):
	if value == level: return
	level = value
	icons.set_shader_parameter("flame_level",level)
	frame.set_shader_parameter("flame_level",level)
