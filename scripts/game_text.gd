extends RefCounted

const FONT = preload("res://assets/fonts/BetinaScriptRegular.ttf")
const RED = Color("ff3333")
const INK = Color("190f09")
const MENU = {"ru":["Новая игра","Выход"],"en":["New game","Exit"]}
const OPTIONS = {"ru":["Музыка","Полный экран","Назад"],"en":["Music","Fullscreen","Back"]}
const RESULTS = {"ru":["Ничья","Победа!","Проиграл"],"en":["Standoff","You win","You lose"]}
const COMBOS = {
	"ru":["Пусто","Пара","Две пары","Тройка","Стрит","Фулл Хаус","Каре","Покер"],
	"en":preload("res://scripts/rules.gd").NAMES
}
const EXTRA = {
	"ru":[["Добро пожаловать","на плаху!"],["Мои поздравления,","Капитан!"]],
	"en":[["Welcome","to the scaffold!"],["Congratulations,","Captain!"]]
}

static func count_text(amount: int) -> String:
	return "x%d" % amount

# Match the original tightly cropped captions, including the font's overhangs.
# Measure each string once at a common resolution so resizing stays stable.
static var bounds_cache := {}

static func ink_bounds(value: String) -> Rect2:
	if bounds_cache.has(value): return bounds_cache[value]
	var server = TextServerManager.get_primary_interface()
	var rid = FONT.get_rids()[0]
	var bounds = Rect2()
	var pen = 0.0
	for i in value.length():
		var glyph = server.font_get_glyph_index(rid,100,value.unicode_at(i),0)
		var offset = server.font_get_glyph_offset(rid,Vector2i(100,0),glyph)
		var extent = server.font_get_glyph_size(rid,Vector2i(100,0),glyph)
		if extent.x > 0:
			var box = Rect2(Vector2(pen,0)+offset,extent)
			bounds = bounds.merge(box) if bounds.has_area() else box
		pen += server.font_get_glyph_advance(rid,100,glyph).x
	bounds_cache[value] = bounds
	return bounds

static func menu_size(labels: Dictionary, area: Vector2) -> int:
	var pixels = 10000
	for captions in labels.values():
		for caption in captions:
			pixels = mini(pixels,caption_size(caption,area,4))
	return pixels

static func caption_size(value: String, area: Vector2, padding: float) -> int:
	var bounds = ink_bounds(value).grow(padding)
	var width = maxf(bounds.size.x,FONT.get_string_size(value,0,-1,100).x)
	var pixels = maxi(1,roundi(100*minf(area.x/width,area.y/bounds.size.y)))
	while pixels > 1 and FONT.get_string_size(value,0,-1,pixels).x > area.x:
		pixels -= 1
	return pixels

static func fit_caption(control: Control, value: String, area: Vector2, padding: float, limit: int = 10000, alternate: String = ""):
	var bounds = ink_bounds(value).grow(padding)
	if alternate != "": bounds = bounds.merge(ink_bounds(alternate).grow(padding))
	var pixels = mini(limit,caption_size(value,area,padding))
	var font = control.get_theme_font("font")
	if not font is FontVariation or font.base_font != FONT:
		font = FontVariation.new()
		font.base_font = FONT
		control.add_theme_font_override("font",font)
	var height = mini(floori(area.y),roundi(bounds.size.y*pixels/100))
	var baseline = roundi(height*0.5-bounds.get_center().y*pixels/100)
	font.spacing_top = baseline-roundi(FONT.get_ascent(pixels))
	font.spacing_bottom = height-baseline-roundi(FONT.get_descent(pixels))
	control.add_theme_font_size_override("font_size",pixels)
	control.text = value

static func fit(value: String, area: Vector2) -> int:
	var reference = FONT.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,64)
	var pixels = maxi(1,floori(64*minf(area.y/reference.y,area.x/reference.x)))
	while pixels > 1:
		var extent = FONT.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels)
		if extent.x <= area.x and extent.y <= area.y: break
		pixels -= 1
	return pixels

static func style_button(button: Button):
	button.flat = true
	button.clip_text = true
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font",FONT)
	button.add_theme_color_override("font_color",Color.WHITE)
	var empty = StyleBoxEmpty.new()
	for state in ["normal","hover","pressed","hover_pressed","focus"]:
		button.add_theme_stylebox_override(state,empty)
		if state != "normal": button.add_theme_color_override("font_"+state+"_color",RED)

static func set_hover(button: Button, touch: bool):
	var tint = Color.WHITE if touch or button.toggle_mode else RED
	button.add_theme_color_override("font_focus_color",tint)
	button.add_theme_color_override("font_hover_color",tint)
	button.add_theme_color_override("font_hover_pressed_color",button.get_theme_color("font_pressed_color") if touch or button.toggle_mode else RED)
	button.queue_redraw()
