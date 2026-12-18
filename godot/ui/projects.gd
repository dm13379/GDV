extends Control

signal closed
signal platforms_requested

const Session = preload("res://sim/session.gd")
const ICONS = preload("res://assets/ui_icons.png")
const SECTIONS := ["Game Projects", "Engines", "Engine Licensing", "Research"]
const REGIONS := [Rect2(175, 313, 54, 35), Rect2(228, 364, 50, 48), Rect2(175, 349, 52, 48), Rect2(279, 364, 48, 52)]
const TABS := [["Record", "New game", "Platforms"], ["New Engine", "Update Engine", "Revamp Engine"], ["Purchase", "Sell"], ["Research", "Finished"]]
const MODES := ["new_engine", "engine_update", "engine_revamp"]

var studio: Session
var panel := PanelContainer.new()
var body := VBoxContainer.new()
var notice := Label.new()

func bind(session: Session) -> void:
	studio = session
	if "projectsMenu.OPEN_MENU_ACTION" in studio.campaign.config.restrictions:
		closed.emit()
		return
	studio.dispatch("projectsMenu.EVENTS.OPENED")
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
			studio.dispatch("projectsMenu.EVENTS." + ["PROJECTS_TAB_OPENED", "NEW_GAME_TAB_OPENED", "PLATFORMS_TAB_OPENED"][index])
			match index:
				0: _record(list)
				1: _game(list)
				2: _platforms(list)
		1:
			studio.dispatch("projectsMenu.EVENTS.ENGINES_TAB_OPENED")
			_engine(list, MODES[index])
		2: _licenses(list, index == 1)
		3: _research(list, index)

func _result(error: String) -> void:
	if error.is_empty():
		closed.emit()
	else:
		notice.text = error

func _record(list: VBoxContainer) -> void:
	var dev := studio.development
	_label(list, tr("In progress")).modulate = Color("ffc471")
	for team: int in dev.engines.projects:
		var engine: Dictionary = dev.engines.projects[team]
		_label(list, studio.staff.teams[team])
		_label(list, "%s    %.1f / %.1f" % [engine.title, engine.work, engine.required])
	for team: int in dev.games:
		var game: Dictionary = dev.games[team]
		_label(list, studio.staff.teams[team])
		if game.ready:
			_label(list, tr("Unreleased")).modulate = Color("ffc471")
		_label(list, "%s    %s %d    %.1f / %.1f" % [game.name, tr("Stage"), game.stage, game.finished_work, game.required_work])
		var actions := VBoxContainer.new()
		_button(list, "Manage project", func() -> void:
			actions.visible = not actions.visible
			if actions.visible:
				dev.select_team(team)
				studio.dispatch("gameProject.EVENTS.OPENED_INTERACTION_MENU", game)
		)
		list.add_child(actions)
		actions.hide()
		_testing(actions, game, false)
		if game.ready:
			var editions := preload("res://ui/editions.gd").new()
			actions.add_child(editions)
			editions.bind(game, studio.finance)
			var confirmation := ConfirmationDialog.new()
			confirmation.title = tr("Release")
			confirmation.dialog_text = "%s    $%.2f" % [game.name, game.price]
			actions.add_child(confirmation)
			confirmation.confirmed.connect(func() -> void:
				dev.select_team(team)
				_result(dev.release(studio.clock.time))
			)
			_button(actions, "Release", func() -> void:
				studio.dispatch("gameProject.EVENTS.PRE_RELEASE_VERIFICATION", game)
				confirmation.popup_centered()
			)
	_label(list, tr("Finished")).modulate = Color("ffc471")
	for game_id: int in dev.released:
		var record: Dictionary = dev.released[game_id]
		_label(list, "%s    $%.2f    %s: %s" % [record.name, record.price, tr("Rating"), record.rating])
		_testing(list, record, true)
		for review: Dictionary in record.get("reviews", []):
			_label(list, "\n".join(review.remarks))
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
	var teams := _teams(list)
	list.add_child(choices)
	_engine_choices(choices, title.text, mode, features)
	var actions := ["Create game engine", "Update game engine", "Revamp game engine"]
	_button(body, actions[MODES.find(mode)], func() -> void:
		_result(studio.development.start_engine(title.text.strip_edges(), features, mode, teams.get_selected_id()))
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
	_button(list, "Create new platform", platforms_requested.emit)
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

func _teams(parent: Control) -> OptionButton:
	var teams := OptionButton.new()
	teams.fit_to_longest_item = false
	teams.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	teams.tooltip_text = tr("Select team")
	for id: int in studio.staff.teams:
		teams.add_item(studio.staff.teams[id], id)
	parent.add_child(teams)
	return teams

func _select_value(pick: OptionButton, value: String) -> void:
	for i in pick.item_count:
		if pick.get_item_metadata(i) == value:
			pick.select(i)
			return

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
	var themes := {}
	var genres := {}
	for id: String in dev.research.themes:
		themes[id] = dev.catalog.THEMES[id]
	for id: String in dev.research.genres:
		genres[id] = dev.catalog.GENRES[id]
	var theme_pick := _pick(grid, themes, "Theme")
	var genre := _pick(grid, genres, "Genre")
	for id: String in studio.market.trends.themes:
		theme_pick.tooltip_text += "\n" + tr("Trending") + " • " + tr(dev.catalog.THEMES[id].display)
	for id: String in studio.market.trends.genres:
		genre.tooltip_text += "\n" + tr("Trending") + " • " + tr(dev.catalog.GENRES[id].display)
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
	var teams := _teams(grid)
	var kind := _pick(grid, {"new_game":{"display":"New game"}, "new_mmo":{"display":"MMO"}, "new_expansion":{"display":"Expansion pack"}}, "Game type")
	var subgenres: Dictionary = {"":{"display":"Subgenre"}}
	subgenres.merge(genres)
	var subgenre := _pick(grid, subgenres, "Subgenre")
	var row := HBoxContainer.new()
	list.add_child(row)
	var related := OptionButton.new()
	related.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	related.fit_to_longest_item = false
	related.add_item(tr("Select prequel"), 0)
	for id: int in dev.released:
		related.add_item(dev.released[id].name, id)
	row.add_child(related)
	row.visible = not dev.released.is_empty()
	_label(list, tr("Licensed platforms")).modulate = Color("ffc471")
	var platforms := studio.market.platforms
	var selected: Array[String] = []
	var boxes := {}
	for id: String in platforms.active:
		if platforms.licenses.has(id) and not platforms.active[id].expired:
			if id == "pc":
				selected.append(id)
			var box := _check(list, platforms.catalog[id].get("display", id), id, selected)
			boxes[id] = box
			box.toggled.connect(func(_on: bool) -> void: _scale_limit(scale_input, selected, _selected(kind)))
	var options := VBoxContainer.new()
	list.add_child(options)
	var tasks: Array[String] = []
	var refresh := func(_i: int) -> void:
		var prior: Dictionary = dev.released.get(related.get_selected_id(), {})
		var expansion := _selected(kind) == "new_expansion" and not prior.is_empty()
		if expansion:
			_select_value(engine, prior.engine)
			_select_value(genre, prior.genre)
			_select_value(theme_pick, prior.theme)
		for option: OptionButton in [engine, genre, theme_pick]:
			option.disabled = expansion
		for id: String in boxes:
			boxes[id].disabled = expansion
			if expansion:
				boxes[id].button_pressed = id in prior.platforms
		_scale_limit(scale_input, selected, _selected(kind))
		_tasks(options, _selected(engine), tasks, _selected(kind), prior, _selected(genre), tasks.duplicate())
	engine.item_selected.connect(refresh)
	genre.item_selected.connect(refresh)
	kind.item_selected.connect(refresh)
	related.item_selected.connect(refresh)
	refresh.call(0)
	_button(row, "Inherit related game setup", func() -> void:
		var prior: Dictionary = dev.released.get(related.get_selected_id(), {})
		if prior.is_empty():
			notice.text = tr("Select prequel")
			return
		_select_value(theme_pick, prior.theme)
		_select_value(genre, prior.genre)
		_select_value(subgenre, str(prior.get("subgenre", "")))
		_select_value(audience, prior.audience)
		_select_value(engine, prior.engine)
		_select_value(kind, prior.dev_type)
		price.select(dev.catalog.PRICE_POINTS.find(prior.price))
		for id: String in boxes:
			boxes[id].button_pressed = id in prior.platforms
		_scale_limit(scale_input, selected, prior.dev_type)
		scale_input.value = prior.scale
		refresh.call(0)
		_tasks(options, prior.engine, tasks, prior.dev_type, prior, prior.genre, prior.selected_tasks)
	)
	_button(body, "Begin development", func() -> void:
		var config := {
			"name": title.text.strip_edges(), "genre": _selected(genre), "theme": _selected(theme_pick),
			"audience": _selected(audience), "engine": _selected(engine), "price": dev.catalog.PRICE_POINTS[price.selected],
			"platforms": selected, "tasks": tasks, "scale": scale_input.value, "dev_type": _selected(kind),
			"team": teams.get_selected_id()
		}
		if not _selected(subgenre).is_empty():
			if _selected(subgenre) == _selected(genre):
				notice.text = tr("Select a different subgenre.")
				return
			config.subgenre = _selected(subgenre)
		if related.selected > 0:
			var prior: Dictionary = dev.released[related.get_selected_id()]
			config.sequel_to = related.get_selected_id()
			config.original_features = prior.features.keys()
			config.original_type = prior.dev_type
		_result(dev.start_game(config))
	)

func _scale_limit(scale_input: SpinBox, selected: Array[String], kind: String) -> void:
	var limit := minf(8.0 if kind == "new_expansion" else 20.0, studio.market.platforms.max_game_scale())
	for id: String in selected:
		limit = minf(limit, studio.market.platforms.max_scale(id))
	scale_input.max_value = limit

func _tasks(options: Control, title: String, tasks: Array[String], kind: String, prior: Dictionary, genre: String, inherited: Array) -> void:
	_clear(options)
	tasks.clear()
	var dev := studio.development
	var features: Array = dev.engines.owned[title].features
	var groups: Dictionary = {}
	var original: Array = prior.get("features", {}).keys()
	for id: String in dev.catalog.available_tasks(features, dev.researched, kind, dev.facts, prior.get("dev_type", "new_game"), original):
		var data: Dictionary = dev.catalog.TASKS[id]
		var category: String = data.category
		if not groups.has(category):
			_label(options, tr(category.capitalize())).modulate = Color("ffc471")
			var group := VBoxContainer.new()
			options.add_child(group)
			groups[category] = group
		if id in inherited:
			tasks.append(id)
		var text := "%s    %s: %d" % [data.get("display", id), tr("Work"), data.workAmount]
		var matches: Dictionary = studio.market.mmo.known_matches.get(genre, {})
		if kind == "new_mmo" and matches.has(id):
			text += "    " + tr("Good match" if matches[id] > 1 else ("Neutral" if matches[id] == 1 else "Poor match"))
		_check(groups[category], text, id, tasks)

func _research(list: VBoxContainer, index: int) -> void:
	var dev := studio.development
	var research := dev.research
	if index == 1:
		for id: String in dev.researched:
			_label(list, tr(research.feature(id).get("display", id)))
		return
	for employee_id: int in research.active:
		var job: Dictionary = research.active[employee_id]
		var row := HBoxContainer.new()
		list.add_child(row)
		_label(row, "%s    %.1f / %.1f" % [research.feature(job.id).get("display", job.id), job.work, job.required])
		_button(row, "Cancel", _cancel_research.bind(employee_id))
	var worker := OptionButton.new()
	list.add_child(worker)
	for employee_id: int in studio.staff.employees:
		if studio.staff.can_research(employee_id) and not research.active.has(employee_id):
			worker.add_item(studio.staff.employees[employee_id].full_name, employee_id)
	if worker.item_count == 0:
		_label(list, tr("No employees available"))
	else:
		_button(list, "Design new genre", _design.bind("genre", worker))
		_button(list, "Design new theme", _design.bind("theme", worker))
		_button(list, "Automatic research", func() -> void:
			if dev.begin_auto_research(worker.get_selected_id()):
				_show_page(3, 0)
			else:
				notice.text = tr("No available research for this employee.")
		)
	for id: String in research.available(studio.clock.year, studio.clock.month):
		var feature: Dictionary = research.feature(id)
		var button := _button(list, feature.get("display", id), _begin_research.bind(id, worker))
		button.disabled = worker.item_count == 0

func _design(kind: String, worker: OptionButton) -> void:
	if studio.development.begin_design(kind, worker.get_selected_id()):
		_show_page(3, 0)
	else:
		notice.text = tr("Select an available designer.")

func _begin_research(id: String, worker: OptionButton) -> void:
	if studio.development.begin_research(id, worker.get_selected_id()):
		_show_page(3, 0)
	else:
		notice.text = tr("This employee cannot research the selected feature.")

func _cancel_research(employee_id: int) -> void:
	if studio.development.research.cancel(employee_id):
		_show_page(3, 0)
	else:
		notice.text = tr("Unable to cancel research.")

func _testing(list: Control, game: Dictionary, released: bool) -> void:
	var testing := studio.development.testing
	var jobs: Dictionary = testing.jobs.get(game.id, {})
	for kind: String in jobs:
		var job: Dictionary = jobs[kind]
		var row := HBoxContainer.new()
		list.add_child(row)
		_label(row, "%s    %.1f / %.1f" % [job.kind, job.work, job.required])
		_button(row, "Cancel", _cancel_job.bind(game, kind))
		if job.kind == "patch" and job.fixed > 0:
			_button(row, "Release patch", _testing_action.bind(game, "release", null))
	var actions := HBoxContainer.new()
	list.add_child(actions)
	var teams := _teams(actions)
	teams.select(teams.get_item_index(game.team))
	if released:
		if not jobs.has("patch"):
			_button(actions, "Create patch", _testing_action.bind(game, "patch", teams))
	else:
		if not jobs.has("test"):
			_button(actions, "Test game", _testing_action.bind(game, "test", teams))
		if not jobs.has("qa"):
			_button(actions, "QA    $%d" % testing.cost(game), _testing_action.bind(game, "qa", teams))
		if game.get("announced", false) and game.stage == 3 and not jobs.has("demo"):
			_button(actions, "Create demo", _testing_action.bind(game, "demo", teams))
	actions.visible = actions.get_child_count() > 1

func _cancel_job(game: Dictionary, kind: String) -> void:
	studio.development.testing.cancel(game, kind)
	_show_page(0, 0)

func _testing_action(game: Dictionary, kind: String, teams: OptionButton) -> void:
	var testing := studio.development.testing
	if kind == "release":
		if not testing.release_patch(studio.development, game):
			notice.text = tr("Unable to release patch.")
			return
	elif not testing.start(studio.development, game, kind, teams.get_selected_id()):
		notice.text = tr("Unable to start this task.")
		return
	_show_page(0, 0)
