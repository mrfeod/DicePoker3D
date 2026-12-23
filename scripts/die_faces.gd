extends RefCounted

# The atlas follows the same face order used to score the 3D dice.
const NORMALS = [Vector3.BACK, Vector3.UP, Vector3.RIGHT, Vector3.LEFT, Vector3.DOWN, Vector3.FORWARD]
const TILE = 128
const GRID = 8
const DICE = 10
const FACE_COUNT = DICE*6
const ATLAS = preload("res://assets/hand_lit.png")
var faces: Array[AtlasTexture] = []
const Sprites = preload("res://scripts/sprites.gd")
const MONEY = preload("res://assets/hud_money.png")
var coin = Sprites.tile(MONEY, Rect2i(0, 0, TILE, TILE))
var pile = Sprites.tile(MONEY, Rect2i(TILE, 0, TILE, TILE))
var money_light = ShaderMaterial.new()
var icons = ShaderMaterial.new()
var frame = preload("res://assets/frame_texture_hd.tres").duplicate()
var backing = frame.duplicate()
var level := -1.0

static func tile_origin(index: int) -> Vector2i:
	return Vector2i(index%GRID,index/GRID)*TILE

func _init():
	money_light.shader = preload("res://shaders/hand_money.gdshader")
	backing.set_shader_parameter("backing",true)
	icons.shader = preload("res://shaders/hand_icons.gdshader")
	for i in FACE_COUNT:
		faces.append(Sprites.tile(ATLAS, Rect2i(tile_origin(i), Vector2i.ONE*TILE)))

func set_light(value: float):
	if value == level: return
	level = value
	for mat in [icons,frame,backing,money_light]:
		mat.set_shader_parameter("flame_level",level)
