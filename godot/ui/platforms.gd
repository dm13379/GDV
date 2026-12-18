extends VBoxContainer

signal changed

const Session = preload("res://sim/session.gd")
const Player = preload("res://sim/market/platforms/player.gd")
const SPECIALISTS := ["No specialist selected", "Performance Specialist", "Streamlining Specialist", "Efficiency Specialist"]
const CONTROLLERS := ["Controller - versatile", "Controller - precise", "Controller - multitask"]

var _session: Session
var _title: LineEdit
var _parts: Array[OptionButton] = []
var _specialist: OptionButton
var _months: SpinBox
var _price: SpinBox
var _license: SpinBox
var _estimate: Label
var _begin: Button

func bind(session: Session) -> void:
	_session = session
	_refresh()
	for platform: Player in session.market.platforms.player_platforms.values():
		if not platform.state.discontinued:
			session.dispatch("playerPlatform.EVENTS.OPENED_INTERACTION_MENU", {"id": platform.state.id})
			break

func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	return row

func _label(parent: Control, caption: String, accent: bool = false) -> Label:
	var label := Label.new()
	label.text = caption
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if accent:
		label.add_theme_color_override("font_color", Color("ffc165"))
		label.add_theme_font_size_override("font_size", 20)
	parent.add_child(label)
	return label

func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _number(parent: Control, low: int, high: int, initial: int) -> SpinBox:
	var box := SpinBox.new()
	box.min_value = low
	box.max_value = high
	box.value = initial
	box.custom_minimum_size.x = 112
	parent.add_child(box)
	return box

func _refresh() -> void:
	_parts.clear()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var platforms := _session.market.platforms
	_label(self, tr("Platforms"), true)
	for id: String in platforms.active:
		if platforms.player_platforms.has(id):
			continue
		var info: Dictionary = platforms.catalog[id]
		var entry: Dictionary = platforms.active[id]
		var row := _row()
		var percent := 100.0 * float(entry.users) / maxf(1.0, platforms.platform_users)
		var name_label := _label(row, tr(info.display))
		name_label.tooltip_text = tr("Development difficulty: %.1f%%") % (100.0 * entry.difficulty) + "\n" + tr("Max. game scale: x%.1f") % platforms.max_scale(id)
		var date: Dictionary = info.get("releaseDate", {})
		_label(row, "%d/%02d" % [date.year, date.month] if date else tr("N/A"))
		_label(row, tr("%.1f%% (%d users)") % [percent, entry.users])
		var cost := int(info.licenseCost)
		var buy := _button(row, tr("License • $%d") % cost, _buy.bind(id, cost))
		buy.custom_minimum_size.x = 166
		if entry.expired:
			buy.text = tr("Expired")
			row.modulate.a = 0.6
		elif platforms.licenses.has(id):
			buy.text = tr("Licensed")
		buy.disabled = entry.expired or platforms.licenses.has(id) or cost > _session.finance.funds
	add_child(HSeparator.new())
	for platform: Player in platforms.player_platforms.values():
		if not platform.state.discontinued:
			_manage(platform)
			return
	var create := _button(self, tr("New platform"), _creation)
	create.disabled = "generic_project_interaction" in _session.campaign.config.restrictions
	if create.disabled:
		create.tooltip_text = tr("Platform creation is not available at the moment. Check back later.")

func _buy(id: String, cost: int) -> void:
	if _session.market.platforms.purchase_license(id, _session.finance.funds):
		_settle(-cost, "platform_licensing")

func _settle(amount: int, category: String) -> void:
	if amount != 0:
		_session.finance.post(amount, category)
	_refresh()
	if amount != 0:
		changed.emit()

func _creation() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_session.dispatch("platformParts.EVENTS.MENU_OPENED")
	var heading := _row()
	_label(heading, tr("Platform Creation"), true)
	_button(heading, tr("Back"), _refresh)
	_title = LineEdit.new()
	_title.placeholder_text = tr("Platform name")
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_title)
	_title.text_changed.connect(_preview.unbind(1))
	var components := _row()
	for kind: String in Player.TYPES:
		var choice := OptionButton.new()
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for id: String in Player.PARTS:
			var data: Dictionary = Player.PARTS[id]
			if data.type != kind:
				continue
			var tier := int(id.get_slice("_", 1))
			var title := kind.capitalize() if kind.length() > 3 else kind
			choice.add_item(tr(CONTROLLERS[tier - 1]) if kind == "CONTROLLER" else tr("%s - tier %d") % [title, tier])
			choice.set_item_metadata(choice.item_count - 1, id)
			choice.set_item_tooltip(choice.item_count - 1, tr("Cost: $%d • %d days") % [data.price, data.devTime])
		components.add_child(choice)
		_parts.append(choice)
		choice.item_selected.connect(_preview.unbind(1))
	var settings := _row()
	_specialist = OptionButton.new()
	for i: int in SPECIALISTS.size():
		var key: String = "" if i == 0 else "specialist_%d" % i
		_specialist.add_item(tr(SPECIALISTS[i]) + "  $%d" % Player.SPECIALISTS[key])
		_specialist.set_item_metadata(i, key)
	settings.add_child(_specialist)
	_specialist.item_selected.connect(_preview.unbind(1))
	_label(settings, tr("Months"))
	_months = _number(settings, 6, 36, 6)
	_label(settings, tr("Price"))
	_price = _number(settings, 0, 1000, 0)
	_label(settings, tr("License"))
	_license = _number(settings, 0, 130000, 0)
	for input: SpinBox in [_months, _price, _license]:
		input.value_changed.connect(_preview.unbind(1))
	_estimate = _label(self, "")
	_begin = _button(self, tr("Begin work on a new platform"), _start)
	_preview()

func _design() -> Player:
	var ids: Array[String] = []
	for option: OptionButton in _parts:
		ids.append(option.get_selected_metadata())
	var model := Player.new()
	var id := "player_%d" % (_session.market.platforms.player_platforms.size() + 1)
	var clock := _session.clock
	if not model.configure(id, _title.text.strip_edges(), ids, clock.year, int(_months.value), int(_price.value), int(_license.value), _specialist.get_selected_metadata(), clock.month):
		return null
	return model

func _preview() -> void:
	var design := _design()
	_begin.disabled = not design or _title.text.strip_edges().is_empty() or _price.value <= 0
	if not design:
		_estimate.text = tr("Invalid platform configuration")
		return
	var data := design.state
	_estimate.text = tr("Manufacturing cost: $%d   •   Development: $%d/month   •   Minimum: %d days") % [data.cost, data.dev_cost, data.minimum]
	_estimate.text += "\n" + tr("Attractiveness: %.1f pts.   •   Development difficulty: %.1f%%   •   Max. game scale: x%.1f") % [data.attractiveness, data.difficulty * 100.0, data.scale]

func _start() -> void:
	var platform := _design()
	if _session.market.platforms.register_platform(platform):
		_session.dispatch("playerPlatform.EVENTS.BEGUN_WORK_ON_PLATFORM", {"id": platform.state.id})
		_refresh()
	else:
		_estimate.text = tr("Platform creation is not available at the moment. Check back later.")

func _manage(platform: Player) -> void:
	var data := platform.state
	var restrictions: Array = _session.campaign.config.restrictions
	var day := int(_session.clock.time)
	var funds := _session.finance.funds
	_label(self, data.title, true)
	if data.released:
		_label(self, tr("Sales: %d   •   Net change: $%d   •   Satisfaction: %.1f%%") % [data.sales, data.net, data.happiness * 100.0])
	else:
		var progress := ProgressBar.new()
		progress.max_value = data.required
		progress.value = data.progress
		add_child(progress)
	_label(self, tr("Interest: %d   •   Developers: %d   •   Games: %d   •   Manufacturing cost: $%d") % [data.interest, data.developers, data.games.size(), data.cost])
	for kind: String in ["production", "support"]:
		var capacity := _row()
		_label(capacity, "%s   %d" % [tr("Production") if kind == "production" else tr("Customer support"), data[kind]])
		for amount: int in [-5, -1, 1, 5]:
			var adjust := _button(capacity, "%+d" % amount, _capacity.bind(platform, kind, amount))
			adjust.disabled = (amount < 0 and data[kind] <= (0 if data.released else 1)) or (amount > 0 and funds < 20000 * amount)
	var promotion := _row()
	_label(promotion, tr("Advertising • %d weeks left") % data.ad_weeks)
	var weeks := _number(promotion, 2, 24, 2)
	var advertise := _button(promotion, tr("Advertise"), func() -> void:
		_settle(platform.advertise(int(weeks.value), funds), "marketing"))
	var quote := func(value: float) -> void:
		advertise.text = tr("Advertise • $%d") % (value * 500000)
		advertise.disabled = data.ad_weeks > 0 or funds < value * 500000
	weeks.value_changed.connect(quote)
	quote.call(weeks.value)
	var actions := _row()
	if not data.released:
		_button(actions, tr("Cancel development..."), _confirm_end.bind(data.id, true)).disabled = "cancel_platform" in restrictions
		if data.search_day < 0 and "look_for_developers" not in restrictions:
			var search := _button(actions, tr("Look for developers"), func() -> void:
				if platform.search_developers(day):
					_session.dispatch("playerPlatform.EVENTS.DEV_SEARCH_STARTED", {"id": data.id})
					_refresh())
			search.disabled = data.stage != 2
	if data.buyout:
		_button(actions, tr("Counter offer"), func() -> void:
			_settle(platform.resolve_buyout(day, funds), "misc"))
	if data.crack:
		_button(actions, tr("Firmware update"), func() -> void:
			platform.firmware_update(day)
			_refresh())
	if data.released:
		var price := _number(actions, 0, 1000, data.price)
		_button(actions, tr("Change price"), func() -> void:
			platform.change_price(int(price.value), day)
			_refresh())
		if data.stop_day < 0:
			var announce := _button(actions, tr("Announce support drop"), func() -> void:
				platform.announce_shutdown(day)
				_refresh())
			announce.disabled = "discontinue_platform" in restrictions
		_button(actions, tr("Discontinue"), _confirm_end.bind(data.id, false)).disabled = "discontinue_platform" in restrictions
	elif data.stage == 3:
		_button(actions, tr("Release"), func() -> void:
			if _session.market.platforms.release_platform(data.id):
				_session.dispatch("playerPlatform.EVENTS.PLATFORM_RELEASED", {"id": data.id})
				_refresh())

func _capacity(platform: Player, kind: String, amount: int) -> void:
	_settle(platform.change_capacity(kind, amount, _session.finance.funds), "misc")

func _confirm_end(id: String, cancel: bool) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = tr("Cancel development?") if cancel else tr("Discontinue Platform?")
	dialog.dialog_text = tr("Are you sure you want to cancel development of this platform?") if cancel else tr("Are you sure you want to discontinue this platform? There is no going back after this.")
	add_child(dialog)
	dialog.canceled.connect(dialog.queue_free)
	dialog.confirmed.connect(func() -> void:
		if cancel:
			if _session.market.platforms.cancel_platform(id):
				_session.dispatch("playerPlatform.EVENTS.CANCELLED_DEVELOPMENT", {"id": id})
		else:
			_session.market.platforms.discontinue_platform(id)
			_session.dispatch("playerPlatform.EVENTS.DISCONTINUED", {"id": id})
		_refresh())
	dialog.popup_centered()
