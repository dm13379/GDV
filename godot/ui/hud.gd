extends Control

signal action(id: String)
signal speed_requested(speed: int)

const Office = preload("res://ui/office_view.gd")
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


var _buttons: Dictionary[String, TextureButton] = {}
var _requests: Label
var _goal := VBoxContainer.new()
var _progress := Label.new()
var _stage := -1
var _revealed: Control
var _reveal_timer := Timer.new()
var _office: Office
var _floor_label: Label
var _pending := 0.0
var _hint: PanelContainer
var _cooldown: Dictionary[String, float] = {}
var _random := RandomNumberGenerator.new()


func bind(session: Session, office: Office) -> void:
	_office = office
	session.finance.funds_changed.connect(_record_change)
	_session = session
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var top := _bar(Rect2(88, 0, 1, 52), false)
	top.scale = Vector2.ONE * (2.0 / 3.0)
	top.offset_right = 640
	top.offset_bottom = 52
	_action(top, "menu", "Main Menu", Vector2(10, 9), Rect2(227, 455, 32, 32), Rect2(260, 455, 32, 32))
	_cash = _metric(top, 190, Rect2(326, 455, 30, 27), "Click to view full report.")
	_cash.get_parent_control().gui_input.connect(_fund_input)
	_reputation = _metric(top, 418, Rect2(293, 455, 32, 31), "Every point of Reputation is a potential sale of any game you release.")
	_opinion = _metric(top, 646, Rect2(194, 455, 32, 32), "Your Opinion level. The lower the value, the more likely people are to pirate your games.")
	var extension := _image(top, Vector2(836, 0), Rect2(86, 0, 1, 63), BORDERS)
	extension.size.x = 248
	var calendar := _image(top, Vector2(857, 5), Rect2(0, 0, 248, 54))
	_date = _label(calendar, 0, 206)
	_date.add_theme_font_size_override("font_size", 26)
	_week = ColorRect.new()
	_week.position = Vector2(5, 40)
	_week.color = Color("98d971")
	_week.mouse_filter = Control.MOUSE_FILTER_IGNORE
	calendar.add_child(_week)
	var x := 1119.0
	for speed in SPEED_ICONS.size():
		var rect := SPEED_ICONS[speed]
		var button := TextureButton.new()
		button.texture_normal = _texture(ICONS, rect)
		button.position = Vector2(x, 6)
		button.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
		button.size = Vector2(rect.size.x, 38)
		button.tooltip_text = tr("Pause the game.") if speed == 0 else tr("Set speed to xSPEED").replace("SPEED", str(speed))
		button.pressed.connect(speed_requested.emit.bind(speed))
		_speeds.append(button)
		top.add_child(button)
		x += button.size.x + 16
	_action(top, "hint", "Hint", Vector2(1480, 2), Rect2(964, 0, 44, 44), Rect2(650, 325, 44, 44))
	_action(top, "up", "Floor up.", Vector2(1556, 2), Rect2(565, 390, 44, 44), Rect2(896, 65, 44, 44))
	_floor_label = _label(_image(top, Vector2(1610, 5), Rect2(155, 445, 38, 38)), 0, 38)
	_action(top, "down", "Floor down.", Vector2(1658, 2), Rect2(822, 130, 44, 44), Rect2(520, 435, 44, 44))
	_action(top, "in", "Zoom In", Vector2(1734, 2), Rect2(0, 97, 85, 47), Rect2(0, 145, 85, 47))
	_action(top, "out", "Zoom Out", Vector2(1830, 2), Rect2(86, 97, 85, 47), Rect2(0, 193, 85, 47))
	var bottom := _bar(Rect2(90, 0, 1, 50), true)
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bottom.size = Vector2(396, 50)
	bottom.pivot_offset = Vector2(0, 50)
	bottom.scale = top.scale
	_socket(bottom, 18, "timeline", "Timeline", Vector2(441, 65), Vector2(432, 130))
	_socket(bottom, 114, "business", "Finances", Vector2(172, 120), Vector2(151, 185))
	_socket(bottom, 210, "property", "Property and Rivals", Vector2(444, 0), Vector2(367, 130))
	_socket(bottom, 306, "projects", "Projects", Vector2(302, 130), Vector2(376, 65))
	_socket(bottom, 402, "conventions", "Game conventions", Vector2(249, 0), Vector2(246, 65))
	_socket(bottom, 498, "employees", "Employees and Activities", Vector2(181, 55), Vector2(86, 162))
	_socket(bottom, 594, "preferences", "Office preferences", Vector2(311, 65), Vector2(379, 0))
	_socket(bottom, 690, "objectives", "Objectives", Vector2(314, 0), Vector2(237, 130))
	_reveal_timer.one_shot = true
	_reveal_timer.timeout.connect(_close_reveal)
	add_child(_reveal_timer)
	_requests = _label(_buttons.employees, 40, 36)
	_requests.position.y = -10
	_requests.modulate = Color("ffce59")
	_requests.add_theme_constant_override("outline_size", 6)
	_requests.add_theme_color_override("font_outline_color", Color("311e0b"))
	_goal.position = Vector2(5, 40)
	_goal.size.x = 230
	_goal.add_theme_constant_override("separation", 0)
	add_child(_goal)
	var heading := Button.new()
	heading.text = tr("Yearly goal")
	heading.alignment = HORIZONTAL_ALIGNMENT_LEFT
	heading.pressed.connect(func() -> void: _progress.visible = not _progress.visible)
	var header_style := StyleBoxFlat.new()
	header_style.bg_color = Color("566887")
	heading.add_theme_stylebox_override("normal", header_style)
	_goal.add_child(heading)
	var background := StyleBoxFlat.new()
	background.bg_color = Color("414f66c8")
	background.set_content_margin_all(5)
	_progress.add_theme_stylebox_override("normal", background)
	_progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal.add_child(_progress)
	_process(0.0)


func _process(_delta: float) -> void:
	if _session == null:
		return
	var goals := _session.annual_goals
	_goal.visible = goals.active and goals.tracking
	if _goal.visible:
		_progress.text = goals.text()
	var config := _session.campaign.config
	var objectives_visible := not _session.campaign.objectives.active.is_empty()
	if _stage != config.hud or _buttons.objectives.get_parent_control().visible != objectives_visible:
		_stage = config.hud
		var x := 18
		for id: String in _buttons:
			var socket := _buttons[id].get_parent_control()
			socket.visible = not ((id in ["projects", "preferences"] and _stage in [1, 2]) or (id == "employees" and _stage == 1) or (id == "objectives" and not objectives_visible))
			if socket.visible:
				socket.position.x = x
				x += 94
		_buttons.employees.get_parent_control().get_parent_control().size.x = x
	_buttons.conventions.disabled = "game_conventions" in config.restrictions or "game_convention" in config.restrictions
	_buttons.projects.disabled = "projectsMenu.OPEN_MENU_ACTION" in config.restrictions
	_buttons.projects.tooltip_text = tr("The Projects menu is currently unavailable, please check back later.") if _buttons.projects.disabled else tr("Projects")
	var pending: int = _session.staff.dialogue.pending.size() + _session.staff.recruitment.pending.size()
	_requests.visible = pending > 0
	_requests.text = str(pending)
	var clock := _session.clock
	_date.text = tr("YEAR/MONTH W WEEK").replace("YEAR", str(clock.year)).replace("MONTH", str(clock.month)).replace("WEEK", str(maxi(clock.week, 1)))
	_week.size = Vector2(196.0 * (1.0 - fmod(clock.time, clock.DAYS_IN_WEEK) / clock.DAYS_IN_WEEK), 4)
	_floor_label.text = str(_office.floor_number)
	if _pending != 0:
		_float_cash(_pending)
		_pending = 0.0
	_cash.text = _money(_session.finance.funds)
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
	_image(box, Vector2(-region.size.x - 5, floorf((41 - region.size.y) / 2)), region)
	var label := _label(box, 8, 125)
	label.add_theme_font_size_override("font_size", 26)
	if x != 646:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label


func _action(parent: Control, id: String, hint: String, pos: Vector2, normal: Rect2, hover: Rect2, extent: Vector2 = Vector2.ZERO) -> TextureButton:
	var button := TextureButton.new()
	button.texture_normal = _texture(ICONS, normal)
	button.texture_hover = _texture(ICONS, hover)
	if extent != Vector2.ZERO:
		button.ignore_texture_size = true
		button.stretch_mode = TextureButton.STRETCH_SCALE
		button.size = extent
	button.position = pos
	button.tooltip_text = tr(hint)
	button.pressed.connect(_pressed.bind(id))
	parent.add_child(button)
	return button


func _socket(bar: Control, x: int, id: String, hint: String, normal: Vector2, hover: Vector2) -> void:
	var socket := _image(bar, Vector2(x, 0), Rect2(0, 0, 70, 50), BORDERS)
	_buttons[id] = _action(socket, id, hint, Vector2(3, -27), Rect2(normal, Vector2(64, 64)), Rect2(hover, Vector2(64, 64)), Vector2(64, 64))


func command(id: String) -> void:
	match id:
		"expenses":
			_pressed("business")
		"property":
			_pressed("property")
		"projects":
			if _buttons.projects.is_visible_in_tree() and not _buttons.projects.disabled:
				_pressed("projects")
		"job_seekers", "employee_manage":
			if _buttons.employees.is_visible_in_tree():
				_pressed("job_seekers" if id == "job_seekers" else "staff")
		"floor_up", "floor_down":
			_pressed("up" if id == "floor_up" else "down")


func _pressed(id: String) -> void:
	var previous := _revealed
	_close_reveal()
	match id:
		"property", "employees":
			if previous == null or previous.get_parent_control() != _buttons[id]:
				_reveal(id)
		"hint":
			_toggle_hint()
		"up", "down":
			var highest := 1
			for building: Dictionary in _session.office.buildings:
				if building.owned:
					highest = maxi(highest, building.levels.size())
			_office.floor_number = clampi(_office.floor_number + (1 if id == "up" else -1), 1, highest)
			_office.queue_redraw()
		"in", "out":
			_office.zoom = clampf(_office.zoom * (1.25 if id == "in" else 0.8), 0.25, 3.0)
			_office.queue_redraw()
		_:
			action.emit(id)


func _money(value: float) -> String:
	var amount := absf(value)
	var prefix := "-$" if value < 0 else "$"
	for suffix: String in ["", "K", "M", "B"]:
		if amount < 1000:
			return prefix + String.num(amount, 1).trim_suffix(".0") + suffix
		amount /= 1000.0
	return prefix + str(snappedf(amount, 0.1)) + "T"


func _record_change(amount: float, _balance: float) -> void:
	_pending += amount


func _float_cash(amount: float) -> void:
	var label := _label(_cash.get_parent_control(), 0, 141)
	label.text = _money(amount)
	label.modulate = Color.SALMON if amount < 0 else Color("92e56b")
	label.add_theme_font_size_override("font_size", 20)
	var move := label.create_tween()
	move.tween_method(func(t: float) -> void:
		label.position = Vector2(sin(t * 4.0) * 10.0, 30 + t * 20.0)
		label.modulate.a = minf(1.0, (2.5 - t) * 2.0)
	, 0.0, 2.5, 2.5)
	move.tween_callback(label.queue_free)


func _toggle_hint() -> void:
	if is_instance_valid(_hint):
		_hint.queue_free()
		return
	var key := _pick_hint()
	if key.is_empty():
		return
	_hint = PanelContainer.new()
	_hint.position = Vector2(800, 50)
	var message := Label.new()
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.x = 400
	message.text = tr(key).replace("LOAN", _money(_session.finance.loan))
	_hint.add_child(message)
	add_child(_hint)
	_hint.create_tween().tween_callback(_hint.queue_free).set_delay(10.0)


func _pick_hint() -> String:
	var amenities := _session.office.amenities()
	var employees := _session.staff.employees
	var desks := _session.office.workstations()
	var roles: Array[String] = []
	var unassigned := false
	for employee: Variant in employees.values():
		roles.append(employee.role)
		unassigned = unassigned or employee.desk < 0
	var dev := _session.development
	var engine_ready: bool = not dev.engines.owned.is_empty()
	var choices := {
		"NO_WORKPLACES_HINT": desks.is_empty(),
		"REMAINING_LOAN_HINT": _session.finance.loan > 0,
		"QA_REMINDER_HINT": dev.released.size() >= 2,
		"NO_RESTROOMS_HINT": not amenities.has("toilet"),
		"NO_WATER_DISPENSERS": not amenities.has("water_dispenser"),
		"NO_GAME_ENGINES": not employees.is_empty() and not unassigned and not engine_ready,
		"MAKE_YOUR_FIRST_GAME": engine_ready and dev.released.is_empty() and dev.active.is_empty(),
		"HIRE_A_MANAGER": not roles.has("manager"),
		"HIRE_A_DESIGNER": not roles.has("designer"),
		"MANY_IDLE_EMPLOYEES": engine_ready and not dev.released.is_empty() and dev.active.is_empty() and dev.engines.active.is_empty() and not employees.is_empty(),
		"HIRE_EMPLOYEES": not desks.is_empty() and employees.is_empty(),
		"ASSIGN_TO_WORKPLACES": unassigned,
		"MANUFACTURERS_HINT_1": true,
		"PLATFORM_MIGRATION_HINT_1": true,
		"FEATURE_SELECTION_HINT_1": true,
	}
	var now := Time.get_ticks_msec() / 1000.0
	for key: String in choices:
		if choices[key] and now >= _cooldown.get(key, 0.0):
			_cooldown[key] = now + 30.0
			if key.ends_with("_1") or key == "REMAINING_LOAN_HINT":
				return key
			return key + "_%d" % _random.randi_range(1, 2)
	return ""



func _close_reveal() -> void:
	if _revealed != null:
		_revealed.queue_free()
		_revealed = null
		_reveal_timer.stop()


func _reveal(id: String) -> void:
	var group := Control.new()
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buttons[id].add_child(group)
	_revealed = group
	if id == "property":
		_session.dispatch("hudBottom.EVENTS.SHOWING_PROPERTY_BUTTONS")
		_action(group, "build", "Office Expansion", Vector2(10, -52), Rect2(520, 390, 44, 44), Rect2(736, 195, 44, 44))
		_action(group, "staff", "Assign Employees", Vector2(10, -104), Rect2(65, 436, 44, 44), Rect2(110, 445, 44, 44))
		if "rival_game_companies" not in _session.campaign.config.restrictions:
			_action(group, "rivals", "Rivals", Vector2(10, -156), Rect2(941, 65, 44, 44), Rect2(715, 305, 44, 44))
	else:
		_session.dispatch("mainHUD.EVENTS.SHOWING_EMPLOYEE_BUTTONS")
		_action(group, "job_seekers", "Job Seekers", Vector2(10, -52), Rect2(715, 260, 44, 44), Rect2(781, 195, 44, 44))
		_action(group, "staff", "Manage Employees", Vector2(10, -104), Rect2(565, 435, 44, 44), Rect2(610, 390, 44, 44))
	group.position.y = 52
	group.create_tween().tween_property(group, "position:y", 0.0, 1.0 / 7.0)
	_reveal_timer.start(5.0)
