extends Control

signal closed

const Session = preload("res://sim/session.gd")
const ICONS = preload("res://assets/ui_icons.png")
const SECTIONS := ["Game Projects", "Engines", "Engine Licensing"]
const REGIONS := [Rect2(175, 313, 54, 35), Rect2(228, 364, 50, 48), Rect2(175, 349, 52, 48)]
const TABS := [["Record", "New game", "Platforms"], ["New Engine", "Update Engine", "Revamp Engine"], ["Purchase", "Sell"]]
const MODES := ["new_engine", "engine_update", "engine_revamp"]

var studio: Session
var panel := PanelContainer.new()
var body := VBoxContainer.new()
var notice := Label.new()

func bind(session: Session) -> void:
	studio = session
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.06, 0.11, 0.6)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	center.add_child(row)
	var rail := VBoxContainer.new()
	row.add_child(rail)
	for i in SECTIONS.size():
		var tab := _button(rail, "", _show_page.bind(i, 0))
		var icon := AtlasTexture.new()
		icon.atlas = ICONS
		icon.region = REGIONS[i]
		tab.icon = icon
		tab.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab.custom_minimum_size = Vector2(64, 64)
		tab.tooltip_text = tr(SECTIONS[i])
	row.add_child(panel)
	panel.custom_minimum_size = Vector2(482, 632)
	panel.add_child(body)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.modulate = Color("ffc471")
	_show_page(0, 0)

func _button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = tr(title)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _label(parent: Control, title: String) -> Label:
	var label := Label.new()
	label.text = title
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _show_page(section: int, index: int) -> void:
	if notice.get_parent():
		body.remove_child(notice)
	_clear(body)
	var heading := HBoxContainer.new()
	body.add_child(heading)
	_label(heading, tr(SECTIONS[section])).modulate = Color("ffc471")
	_button(heading, "×", closed.emit)
	var tabs := HBoxContainer.new()
	body.add_child(tabs)
	for i in TABS[section].size():
		var tab := _button(tabs, TABS[section][i], _show_page.bind(section, i))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.disabled = i == index
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	notice.text = ""
	body.add_child(notice)
	match section:
		0:
			match index:
				0: _record(list)
				1: _game(list)
				2: _platforms(list)
		1: _engine(list, MODES[index])
		2: _licenses(list, index == 1)

func _result(error: String) -> void:
	if error.is_empty():
		closed.emit()
	else:
		notice.text = error

func _record(list: VBoxContainer) -> void:
	var dev := studio.development
	_label(list, tr("In progress")).modulate = Color("ffc471")
	var engine: Dictionary = dev.engines.active
	if not engine.is_empty():
		_label(list, "%s    %.1f / %.1f" % [engine.title, engine.work, engine.required])
	var game: Dictionary = dev.active
	if not game.is_empty():
		if game.ready:
			_label(list, tr("Unreleased")).modulate = Color("ffc471")
		_label(list, "%s    %s %d    %.1f / %.1f" % [game.name, tr("Stage"), game.stage, game.finished_work, game.required_work])
		if game.ready:
			_button(list, "Release", func() -> void: _result(dev.release(studio.clock.time)))
	_label(list, tr("Finished")).modulate = Color("ffc471")
	for game_id: int in dev.released:
		var record: Dictionary = dev.released[game_id]
		_label(list, "%s    $%.2f    %s: %s" % [record.name, record.price, tr("Rating"), record.rating])
	for title: String in dev.engines.owned:
		var item: Dictionary = dev.engines.owned[title]
		_label(list, "%s    %s %.1f%%    %s %.1f%%" % [title, tr("Performance"), item.performance * 100, tr("Ease of use"), item.ease_of_use * 100])

func _pick(parent: Control, items: Dictionary, hint: String) -> OptionButton:
	var option := OptionButton.new()
	option.tooltip_text = tr(hint)
	option.fit_to_longest_item = false
	option.clip_text = true
	option.custom_minimum_size.x = 144
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(option)
	for id: String in items:
		option.add_item(tr(items[id].get("display", id)))
		option.set_item_metadata(option.item_count - 1, id)
	return option

func _selected(option: OptionButton) -> String:
	return option.get_item_metadata(option.selected)

func _check(parent: Control, text: String, id: String, selection: Array[String]) -> CheckBox:
	var check := CheckBox.new()
	check.text = text
	check.clip_text = true
	check.tooltip_text = text
	check.button_pressed = selection.has(id)
	check.toggled.connect(func(on: bool) -> void:
		if on:
			selection.append(id)
		else:
			selection.erase(id)
	)
	parent.add_child(check)
	return check

func _engine(list: VBoxContainer, mode: String) -> void:
	var engines := studio.development.engines
	var title := LineEdit.new()
	title.placeholder_text = tr("Enter engine name")
	list.add_child(title)
	var features: Array[String] = []
	var choices := VBoxContainer.new()
	if mode != "new_engine":
		title.hide()
		var editable: Dictionary = {}
		for key: String in engines.owned:
			if not engines.owned[key].get("licensed", false):
				editable[key] = engines.owned[key]
		if editable.is_empty():
			_label(list, tr("No engines made!"))
			choices.free()
			return
		var engine := _pick(list, editable, "Engines")
		title.text = _selected(engine)
		engine.item_selected.connect(func(_i: int) -> void:
			title.text = _selected(engine)
			_engine_choices(choices, title.text, mode, features)
		)
	list.add_child(choices)
	_engine_choices(choices, title.text, mode, features)
	var actions := ["Create game engine", "Update game engine", "Revamp game engine"]
	_button(body, actions[MODES.find(mode)], func() -> void:
		_result(studio.development.start_engine(title.text.strip_edges(), features, mode))
	)

func _engine_choices(list: Control, title: String, mode: String, features: Array[String]) -> void:
	_clear(list)
	features.clear()
	var engines := studio.development.engines
	var existing: Array = engines.owned.get(title, {}).get("features", [])
	for id: String in engines.catalog:
		var data: Dictionary = engines.catalog[id]
		var date: Dictionary = data.get("releaseDate", {})
		if studio.clock.year * 12 + studio.clock.month < int(date.get("year", 0)) * 12 + int(date.get("month", 1)):
			continue
		if mode == "engine_revamp" and id not in existing:
			continue
		var option := _check(list, "%s    %s %d    $%d" % [data.get("display", id), tr("Software"), data.get("minimumLevel", 0), data.get("cost", 0)], id, features)
		if data.get("requiresResearch", false) and id not in studio.development.researched:
			option.disabled = true
			option.tooltip_text = tr("Research required")
		if id in existing:
			option.set_pressed_no_signal(true)
			option.disabled = true

func _platforms(list: VBoxContainer) -> void:
	var platforms := studio.market.platforms
	for id: String in platforms.active:
		var data: Dictionary = platforms.catalog[id]
		var title: String = data.get("display", id)
		if platforms.licenses.has(id):
			_label(list, "%s    %s" % [title, tr("Licensed")])
		else:
			_button(list, "%s    $%d" % [title, data.get("licenseCost", 0)], _buy_platform.bind(id))

func _buy_platform(id: String) -> void:
	var platforms := studio.market.platforms
	if platforms.purchase_license(id, studio.finance.funds):
		studio.finance.post(-float(platforms.catalog[id].get("licenseCost", 0)), "platform_licensing")
		_show_page(0, 2)
	else:
		notice.text = tr("Unable to purchase license.")

func _licenses(list: VBoxContainer, selling: bool) -> void:
	var engines := studio.development.engines
	var licensing := engines.licensing
	if selling:
		if not licensing.selling.is_empty():
			_button(list, tr("Stop selling") + "    " + licensing.selling, _offer.bind("", null))
		for title: String in engines.owned:
			var engine: Dictionary = engines.owned[title]
			if engine.get("licensed", false):
				continue
			var row := HBoxContainer.new()
			list.add_child(row)
			_label(row, title)
			var price := SpinBox.new()
			price.prefix = "$"
			price.min_value = 1
			price.max_value = 60000
			price.value = engine.get("cost", 1)
			row.add_child(price)
			_button(row, "Sell", _offer.bind(title, price))
		if list.get_child_count() == 0:
			_label(list, tr("No engines made!"))
	else:
		_label(list, tr("On-market engines")).modulate = Color("ffc471")
		for title: String in licensing.market:
			if not engines.owned.has(title):
				_button(list, "%s    $%d" % [title, licensing.market[title].cost], _purchase.bind(title))
		_label(list, tr("Licensed engines")).modulate = Color("ffc471")
		for title: String in engines.owned:
			if engines.owned[title].get("licensed", false):
				_label(list, title)

func _offer(title: String, price: SpinBox) -> void:
	var engines := studio.development.engines
	if engines.licensing.offer(title, int(price.value) if price else 0, engines.owned):
		_show_page(2, 1)
	else:
		notice.text = tr("Unable to sell license.")


func _purchase(title: String) -> void:
	notice.text = studio.development.purchase_engine(title)
	if notice.text.is_empty():
		_show_page(2, 0)

func _game(list: VBoxContainer) -> void:
	var dev := studio.development
	if dev.engines.owned.is_empty():
		_button(list, "Create game engine", _show_page.bind(1, 0))
		_button(list, "Purchase", _show_page.bind(2, 0))
		return
	var title := LineEdit.new()
	title.placeholder_text = tr("Enter game name")
	list.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 3
	list.add_child(grid)
	var theme_pick := _pick(grid, dev.catalog.THEMES, "Theme")
	var genre := _pick(grid, dev.catalog.GENRES, "Genre")
	var engine := _pick(grid, dev.engines.owned, "Engines")
	var audience := _pick(grid, dev.catalog.AUDIENCES, "Audience")
	var price := OptionButton.new()
	for point: float in dev.catalog.PRICE_POINTS:
		price.add_item("$%.2f" % point)
	grid.add_child(price)
	var scale_input := SpinBox.new()
	scale_input.min_value = 1
	scale_input.step = 0.1
	scale_input.prefix = "×"
	scale_input.tooltip_text = tr("Game project scale")
	grid.add_child(scale_input)
	_label(list, tr("Licensed platforms")).modulate = Color("ffc471")
	var platforms := studio.market.platforms
	var selected: Array[String] = []
	for id: String in platforms.active:
		if platforms.licenses.has(id):
			if id == "pc":
				selected.append(id)
			var box := _check(list, platforms.catalog[id].get("display", id), id, selected)
			box.toggled.connect(func(_on: bool) -> void: _scale_limit(scale_input, selected))
	_scale_limit(scale_input, selected)
	var options := VBoxContainer.new()
	list.add_child(options)
	var tasks: Array[String] = []
	_tasks(options, _selected(engine), tasks)
	engine.item_selected.connect(func(_i: int) -> void: _tasks(options, _selected(engine), tasks))
	_button(body, "Begin development", func() -> void:
		_result(dev.start_game({
			"name": title.text.strip_edges(), "genre": _selected(genre), "theme": _selected(theme_pick),
			"audience": _selected(audience), "engine": _selected(engine), "price": dev.catalog.PRICE_POINTS[price.selected],
			"platforms": selected, "tasks": tasks, "scale": scale_input.value, "dev_type": "new_game"
		}))
	)

func _scale_limit(scale_input: SpinBox, selected: Array[String]) -> void:
	var limit := 20.0
	for id: String in selected:
		limit = minf(limit, studio.market.platforms.max_scale(id))
	scale_input.max_value = limit

func _tasks(options: Control, title: String, tasks: Array[String]) -> void:
	_clear(options)
	tasks.clear()
	var dev := studio.development
	var features: Array = dev.engines.owned[title].features
	var groups: Dictionary = {}
	for id: String in dev.catalog.available_tasks(features, dev.researched, "new_game", dev.facts):
		var data: Dictionary = dev.catalog.TASKS[id]
		var category: String = data.category
		if not groups.has(category):
			_label(options, tr(category.capitalize())).modulate = Color("ffc471")
			var group := VBoxContainer.new()
			options.add_child(group)
			groups[category] = group
		_check(groups[category], "%s    %s: %d" % [data.get("display", id), tr("Work"), data.workAmount], id, tasks)
