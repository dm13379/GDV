extends Control

signal action(id: String)
signal speed_requested(speed: int)

const Session = preload("res://sim/session.gd")
const ICONS = preload("res://assets/hud/hud_new_icons.png")
const BORDERS = preload("res://assets/hud/hud_new_borders.png")
const SPEED_ICONS: Array[Rect2] = [
	Rect2(49, 453, 10, 16), Rect2(151, 162, 16, 16), Rect2(0, 470, 32, 16),
	Rect2(0, 453, 48, 16), Rect2(0, 436, 64, 16), Rect2(86, 145, 80, 16),
]

var _session: Session
var _cash: Label
var _reputation: Label
var _opinion: Label
var _date: Label
var _week: ColorRect
var _speeds: Array[TextureButton] = []


func bind(session: Session) -> void:
	_session = session
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var top := _bar(Rect2(88, 0, 1, 52), false)
	_action(top, "menu", "Main Menu", Vector2(10, 9), Rect2(227, 455, 32, 32), Rect2(260, 455, 32, 32))
	_cash = _metric(top, 54, Rect2(326, 455, 30, 27), "Click to view full report.")
	_cash.get_parent().gui_input.connect(_fund_input)
	_reputation = _metric(top, 246, Rect2(293, 455, 32, 31), "Every point of Reputation is a potential sale of any game you release.")
	_opinion = _metric(top, 438, Rect2(194, 455, 32, 32), "Your Opinion level. The lower the value, the more likely people are to pirate your games.")
	var calendar := _image(top, Vector2(632, 1), Rect2(0, 0, 248, 54))
	_date = _label(calendar, 0, 248)
	_week = ColorRect.new()
	_week.position = Vector2(12, 42)
	_week.color = Color("98d971")
	_week.mouse_filter = Control.MOUSE_FILTER_IGNORE
	calendar.add_child(_week)
	var x := 904.0
	for speed in SPEED_ICONS.size():
		var rect := SPEED_ICONS[speed]
		var button := TextureButton.new()
		button.texture_normal = _texture(ICONS, rect)
		button.position = Vector2(x, 6)
		button.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
		button.size = Vector2(maxf(28, rect.size.x), 38)
		button.tooltip_text = tr("Pause the game.") if speed == 0 else tr("Set speed to xSPEED").replace("SPEED", str(speed))
		button.pressed.connect(speed_requested.emit.bind(speed))
		_speeds.append(button)
		top.add_child(button)
		x += button.size.x + 14
	var bottom := _bar(Rect2(90, 0, 1, 50), true)
	_socket(bottom, 18, "projects", "Projects", Vector2(302, 130), Vector2(376, 65))
	_socket(bottom, 114, "staff", "Employees and Activities", Vector2(181, 55), Vector2(86, 162))
	_socket(bottom, 210, "business", "Finances", Vector2(172, 120), Vector2(151, 185))
	_socket(bottom, 306, "build", "Office Expansion", Vector2(444, 0), Vector2(367, 130))
	_process(0.0)


func _process(_delta: float) -> void:
	if _session == null:
		return
	var clock := _session.clock
	_date.text = tr("YEAR/MONTH W WEEK").replace("YEAR", str(clock.year)).replace("MONTH", str(clock.month)).replace("WEEK", str(maxi(clock.week, 1)))
	_week.size = Vector2(224.0 * (1.0 - fmod(clock.time, clock.DAYS_IN_WEEK) / clock.DAYS_IN_WEEK), 4)
	_cash.text = "$%d" % roundi(_session.finance.funds)
	_cash.modulate = Color.SALMON if _session.finance.funds < 0 else Color.WHITE
	_reputation.text = str(roundi(_session.market.reputation))
	_opinion.text = str(roundi(_session.market.opinion))
	var current := 0 if clock.paused else clock.speed
	for i in _speeds.size():
		var button := _speeds[i]
		button.modulate = Color.WHITE if button.is_hovered() else (Color("a7f460") if current == i else Color("8596a7"))


func _fund_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		action.emit("business")


func _texture(sheet: Texture2D, region: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = sheet
	texture.region = region
	texture.filter_clip = true
	return texture


func _bar(region: Rect2, bottom: bool) -> TextureRect:
	var bar := TextureRect.new()
	bar.texture = _texture(BORDERS, region)
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE if bottom else Control.PRESET_TOP_WIDE)
	bar.offset_top = -region.size.y if bottom else 0.0
	bar.offset_bottom = 0.0 if bottom else region.size.y
	return bar


func _image(parent: Control, pos: Vector2, region: Rect2, sheet: Texture2D = ICONS) -> TextureRect:
	var image := TextureRect.new()
	image.position = pos
	image.texture = _texture(sheet, region)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image


func _label(parent: Control, x: int, width: int) -> Label:
	var label := Label.new()
	label.position = Vector2(x, 0)
	label.size = Vector2(width, 41)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _metric(parent: Control, x: int, region: Rect2, hint: String) -> Label:
	var box := _image(parent, Vector2(x, 5), Rect2(0, 55, 180, 41))
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.tooltip_text = tr(hint)
	_image(box, Vector2(6, floorf((41 - region.size.y) / 2)), region)
	return _label(box, 40, 134)


func _action(parent: Control, id: String, hint: String, pos: Vector2, normal: Rect2, hover: Rect2) -> void:
	var button := TextureButton.new()
	button.texture_normal = _texture(ICONS, normal)
	button.texture_hover = _texture(ICONS, hover)
	button.position = pos
	button.tooltip_text = tr(hint)
	button.pressed.connect(action.emit.bind(id))
	parent.add_child(button)


func _socket(bar: Control, x: int, id: String, hint: String, normal: Vector2, hover: Vector2) -> void:
	_image(bar, Vector2(x, 0), Rect2(0, 0, 70, 50), BORDERS)
	var extent := Vector2(54, 54)
	var button := TextureButton.new()
	button.texture_normal = _texture(ICONS, Rect2(normal, Vector2(64, 64)))
	button.texture_hover = _texture(ICONS, Rect2(hover, Vector2(64, 64)))
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_SCALE
	button.size = extent
	button.position = Vector2(x + 8, -5)
	button.tooltip_text = tr(hint)
	button.pressed.connect(action.emit.bind(id))
	bar.add_child(button)
