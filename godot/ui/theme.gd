extends RefCounted

static func create() -> Theme:
	var theme := Theme.new()
	var font := FontVariation.new()
	font.base_font = preload("res://assets/fonts/RobotoCondensed-Bold.ttf")
	font.fallbacks = [preload("res://assets/fonts/cn-fallback.ttf")]
	theme.default_font = font
	theme.default_font_size = 18
	theme.set_stylebox("panel", "PanelContainer", _box(Color("273d4c")))
	theme.set_stylebox("panel", "Panel", _box(Color("253444")))
	for kind: String in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", kind, _box(Color("436176")))
		theme.set_stylebox("hover", kind, _box(Color("597f98")))
		theme.set_stylebox("pressed", kind, _box(Color("a36329")))
		theme.set_color("font_hover_color", kind, Color("ffcd75"))
		theme.set_color("font_color", kind, Color("f5f4e3"))
	theme.set_color("font_color", "Label", Color("f5f4e3"))
	return theme

static func _box(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = color.darkened(0.4)
	style.set_border_width_all(2)
	style.border_width_bottom = 4
	style.set_corner_radius_all(4)
	style.set_content_margin_all(7)
	return style
