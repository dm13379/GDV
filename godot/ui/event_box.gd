extends PanelContainer

signal action(id: String)

const Session = preload("res://sim/session.gd")
const Reviews = preload("res://sim/development/reviews.gd")
const COLORS := [Color8(140,169,204), Color8(166,204,140), Color8(216,196,130),
	Color8(255,124,68), Color8(216,188,136), Color8(216,169,153), Color8(158,208,229)]

var session: Session
var scroll := ScrollContainer.new()
var rows := VBoxContainer.new()
var frame := StyleBoxFlat.new()
var fade_time := 0.0
var opacity := 0.4

func bind(game: Session) -> void:
	session = game
	set_anchors_preset(PRESET_BOTTOM_RIGHT)
	offset_left = -411
	offset_right = -9
	offset_top = -211
	offset_bottom = -9
	frame.border_color = Color8(206, 224, 250)
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(2)
	frame.set_content_margin_all(5)
	add_theme_stylebox_override("panel", frame)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	rows.size_flags_horizontal = SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 4)
	scroll.add_child(rows)
	for record in game.event_log:
		_append(record)
	game.event_posted.connect(post)
	game.finance.monthly_expenses.connect(_monthly)
	game.development.ready_to_release.connect(func(project: Dictionary) -> void:
		post(tr("GAME_FINISHED_CAN_RELEASE").replace("GAME", project.name), 1, "projects"))
	game.market.reviewed.connect(_review)
	game.staff.listing_expired.connect(func(role: String) -> void:
		post(tr("JOB_LISTING_RAN_OUT_OF_TIME").replace("ROLE", tr(role.capitalize())), 1, "job_seekers"))

func _process(delta: float) -> void:
	var hovering := get_global_rect().has_point(get_global_mouse_position())
	fade_time = 0.0 if hovering else maxf(0.0, fade_time - delta)
	opacity = move_toward(opacity, 1.0 if hovering or fade_time > 0 else 0.8, delta * 5.0)
	frame.bg_color = Color(0, 0, 0, opacity * 150.0 / 255.0)
	scroll.modulate.a = opacity

func _review(project: Dictionary, _rating: float) -> void:
	var media: Dictionary = Reviews.MEDIA[project.reviews.back().reviewer]
	var message := tr("REVIEWER_HAS_REVIEWED_LAYOUT").replace("REVIEWER", media.name)
	post(message.replace("GAME_PROJECT", project.name), 5, "projects")

func _monthly(salaries: float, office: float) -> void:
	var key := "MONTHLY_EXPENSES_OFFICE"
	if salaries > 0:
		key = "MONTHLY_EXPENSES_EMPLOYEES_AND_OFFICE" if office > 0 else "MONTHLY_EXPENSES_EMPLOYEES"
	var count := 0
	for person in session.staff.employees.values():
		if not person.player:
			count += 1
	var noun := tr("EMPLOYEES_LOWERCASE" if count > 1 else "EMPLOYEE_LOWERCASE")
	var message := tr(key).replace("EMPLOYEE_COUNT", str(count)).replace("EMPLOYEES", noun)
	post(message.replace("TOTAL_SALARIES", str(roundi(salaries))).replace("MONTHLY_COST", str(roundi(office))), 1, "business")

func post(text: String, importance: int = 1, target: String = "") -> void:
	var record := {"text": text, "importance": importance, "target": target}
	if session.event_log.size() >= 40:
		session.event_log.pop_front()
		var oldest := rows.get_child(0)
		rows.remove_child(oldest)
		oldest.queue_free()
	session.event_log.append(record)
	fade_time = 6.0
	_append(record)

func _append(record: Dictionary) -> void:
	var button := Button.new()
	button.text = record.text
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 19)
	var style := StyleBoxFlat.new()
	style.bg_color = COLORS[record.importance - 1]
	style.set_content_margin_all(4)
	for state: String in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, style)
		button.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", Color("132431"))
	if not record.target.is_empty():
		button.pressed.connect(action.emit.bind(record.target))
	else:
		button.mouse_filter = MOUSE_FILTER_IGNORE
	rows.add_child(button)
	scroll.ensure_control_visible.call_deferred(button)
