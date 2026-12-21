extends RefCounted

# The atlas follows the same face order used to score the 3D dice.
const NORMALS = [Vector3.BACK, Vector3.UP, Vector3.RIGHT, Vector3.LEFT, Vector3.DOWN, Vector3.FORWARD]
const TILE = 128
const GRID = 8
const DICE = 10
const FACE_COUNT = DICE*6
const ATLAS = preload("res://assets/hand_lit.png")
var faces: Array[AtlasTexture] = []
const coin = preload("res://assets/hud_coin_lit.png")
const pile = preload("res://assets/hud_pile_lit.png")
var coin_light = money_material(preload("res://assets/hud_coin_unlit.png"))
var pile_light = money_material(preload("res://assets/hud_pile_unlit.png"))
var icons = ShaderMaterial.new()
var frame = preload("res://assets/frame_texture_hd.tres").duplicate()
var backing = frame.duplicate()
var level := -1.0

static func money_material(unlit: Texture2D) -> ShaderMaterial:
	var mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/hand_money.gdshader")
	mat.set_shader_parameter("unlit",unlit)
	return mat

static func tile_origin(index: int) -> Vector2i:
	return Vector2i(index%GRID,index/GRID)*TILE

func tile_at(index: int) -> AtlasTexture:
	var tile = AtlasTexture.new()
	tile.atlas = ATLAS
	tile.region = Rect2(tile_origin(index),Vector2.ONE*TILE)
	tile.filter_clip = true
	return tile

func _init():
	backing.set_shader_parameter("backing",true)
	icons.shader = preload("res://shaders/hand_icons.gdshader")
	for i in FACE_COUNT:
		faces.append(tile_at(i))

func set_light(value: float):
	if value == level: return
	level = value
	for mat in [icons,frame,backing,coin_light,pile_light]:
		mat.set_shader_parameter("flame_level",level)
