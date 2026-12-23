extends RefCounted

# Both sheets have five columns. Extruded borders prevent neighbouring sprites
# from bleeding into one another when filtering at fractional UI scales.
enum ButtonIcon {
	EXIT, EXIT_ACTIVE, MUSIC_ON, MUSIC_ACTIVE, RATE,
	RATE_ACTIVE, RATE_LOCK, THROW, THROW_ACTIVE, THROW_LOCK
}

static func tile(sheet: Texture2D, region: Rect2i) -> AtlasTexture:
	var sprite = AtlasTexture.new()
	sprite.atlas = sheet
	sprite.region = region
	sprite.filter_clip = true
	return sprite

# Preserve layout, hit areas and the original transparent margins after trimming.
static func padded(sheet: Texture2D, offset: Vector2i, side: int) -> AtlasTexture:
	var size := Vector2i(sheet.get_size())
	var sprite := tile(sheet, Rect2i(Vector2i.ZERO, size))
	sprite.margin = Rect2i(offset, Vector2i(side,side) - size)
	return sprite

static func buttons() -> Array[AtlasTexture]:
	var icons: Array[AtlasTexture] = []
	for i in ButtonIcon.size():
		var offset = Vector2i(i % 5, i / 5) * 132 + Vector2i(2, 2)
		icons.append(tile(preload("res://assets/buttons.png"), Rect2i(offset, Vector2i(128, 128))))
	return icons

static func fire_region(i: int) -> Rect2i:
	var offset = Vector2i(i % 5, i / 5) * 48 + Vector2i(8, 8)
	return Rect2i(offset, Vector2i(32, 32))

static func fire_frames() -> Array[AtlasTexture]:
	var frames: Array[AtlasTexture] = []
	for i in 25:
		frames.append(tile(preload("res://assets/classic_fire.png"), fire_region(i)))
	return frames
