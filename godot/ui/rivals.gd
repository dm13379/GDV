extends VBoxContainer

signal changed

const Session = preload("res://sim/session.gd")
const Slander = preload("res://sim/market/rivals/slander.gd")

var _session: Session
var _id: String
var _company: Dictionary
var _selector := OptionButton.new()
var _summary := Label.new()
var _status := Label.new()
var _tabs := TabBar.new()
var _content := VBoxContainer.new()
var _dialogue := preload("res://sim/campaign/dialogue.gd").new()
var _context: Dictionary


func bind(session: Session) -> void:
	_session = session
	_dialogue.effect.connect(_effect)
	add_child(_selector)
	add_child(_summary)
	add_child(_tabs)
	for title: String in ["Employees", "Recent games", "Slander", "Call CEO", "Buyout"]:
		_tabs.add_tab(tr(title))
	_tabs.tab_changed.connect(_display)
	_status.modulate = Color("ffc477")
	add_child(_status)
	add_child(_content)
	_selector.item_selected.connect(_select)
	_populate(true)


func _populate(interacting: bool = false) -> void:
	_selector.clear()
	for key: String in _session.market.rivals.companies:
		var company: Dictionary = _session.market.rivals.companies[key]
		if company.get("defunct", false):
			continue
		_selector.add_item(company.name)
		_selector.set_item_metadata(_selector.item_count - 1, key)
	_tabs.visible = _selector.item_count > 0
	_selector.visible = _tabs.visible
	if _tabs.visible:
		_select(0, interacting)
	else:
		_summary.text = tr("No rival companies")
		_clear()


func _select(index: int, interacting: bool = true) -> void:
	_id = _selector.get_item_metadata(index)
	_company = _session.market.rivals.companies[_id]
	if interacting:
		_session.dispatch("rivalGameCompany.EVENTS.FILL_INTERACTION", {"rival_id": _id})
	_status.text = ""
	_display(_tabs.current_tab)


func _clear() -> void:
	for child: Node in _content.get_children():
		_content.remove_child(child)
		child.queue_free()


func _display(tab: int) -> void:
	_clear()
	_status.text = ""
	var hostile: bool = _company.relationship < 0 or _company.hostile
	_summary.text = "%s     %s  %d     %s  %d     %s  %d" % [
		tr("Foe") if hostile else tr("Neutral"), tr("Reputation"), _company.reputation,
		tr("Current employees"), _company.staff.size(), tr("Released games"), _company.games.size()]
	match tab:
		0: _employees()
		1: _games()
		2: _slander()
		3: _button(_content, tr("Call CEO"), _phone)
		4:
			var price: float = _session.market.rivals.buyout_cost(_id)
			if not is_finite(price):
				_text(_content, tr("Buyout unavailable"))
			else:
				var button := _button(_content, "%s   $%s" % [tr("Buyout"), String.num(price, 0)], _buy)
				button.disabled = _session.finance.funds < price


func _employees() -> void:
	var offer: Dictionary = _company.get("negotiation", {})
	if not offer.is_empty():
		_text(_content, tr("%s is leaving the company. Current salary $%d") % [offer.full_name, offer.salary])
		var actions := HBoxContainer.new()
		_content.add_child(actions)
		match offer.stage:
			"leaving":
				_button(actions, tr("Ask about the offer"), _negotiate.bind("ask"))
			"offer":
				_button(actions, tr("Match salary $%d") % offer.matched_salary, _negotiate.bind("match"))
			"declined":
				_button(actions, tr("Offer a bonus of $%d") % offer.extra, _negotiate.bind("bonus"))
		_button(actions, tr("Let them leave"), _negotiate.bind("leave"))
	for employee: Dictionary in _company.staff:
		var row := HBoxContainer.new()
		_content.add_child(row)
		var description := _text(row, "%s    %s    %s %d    $%d" % [
			employee.full_name, tr(employee.role), tr("Level"), employee.level, employee.salary])
		var skills: PackedStringArray = []
		for skill: String in employee.skills:
			skills.append("%s   %s" % [tr(skill), employee.skills[skill]])
		description.tooltip_text = "\n".join(skills)
		description.mouse_filter = Control.MOUSE_FILTER_STOP
		if not employee.ceo:
			var send := _button(row, tr("Attempt steal employee"), _offer.bind(employee.id))
			send.disabled = employee.has("reply_day") or employee.has("switch_day") or (
				employee.get("player_cooldown", 0.0) > _session.clock.time)


func _negotiate(choice: String) -> void:
	var result: String = _session.negotiate(_id, choice)
	_display(_tabs.current_tab)
	match result:
		"stayed": _status.text = tr("Employee retained")
		"left": _status.text = tr("Employee departed")
	changed.emit()


func _offer(employee_id: String) -> void:
	var sent: bool = _session.market.rivals.offer(_id, employee_id)
	_display(_tabs.current_tab)
	_status.text = tr("Job Offer Sent") if sent else tr("Employee unavailable")


func _games() -> void:
	var games: Array = _company.games
	if games.is_empty():
		_text(_content, tr("No released games"))
	for index: int in range(games.size() - 1, -1, -1):
		var game: Dictionary = games[index]
		_text(_content, "%s    %s / %s    $%s    %s %s    %s" % [
			game.name, tr(game.theme), tr(game.genre), game.price, tr("Rating"), game.rating,
			tr("On sale") if game.on_market else tr("Off market")])


func _slander() -> void:
	var actions: Dictionary = _session.market.rivals.catalog.slander
	var suspicion: float = _session.market.rivals.player.suspicion
	_text(_content, "%s   %.0f%%" % [tr("Current suspicion"), suspicion])
	if _company.knows_slander and not _company.player_court:
		_button(_content, tr("Take legal action"), _sue)
	if _company.player_court:
		_text(_content, tr("Legal action in progress"))
	if not _company.player_action.is_empty():
		_text(_content, tr("%s in progress") % tr(actions[_company.player_action].display))
		return
	for action: Dictionary in actions.values():
		var row := HBoxContainer.new()
		_content.add_child(row)
		var title := _text(row, "%s   $%d    %.0f%% %s    %.0f%% %s    +%d%% %s" % [
			tr(action.display), action.cost, Slander.success_chance(action, suspicion), tr("success"),
			Slander.discovery_chance(action, suspicion), tr("discovery"), action.suspicionIncrease, tr("suspicion")])
		title.tooltip_text = tr(action.description)
		title.mouse_filter = Control.MOUSE_FILTER_STOP
		var start := _button(row, tr("Select & start"), _start.bind(action))
		start.disabled = action.cost > _session.finance.funds


func _start(action: Dictionary) -> void:
	_session.market.rivals.player.funds = _session.finance.funds
	if action.cost > _session.finance.funds or not _session.market.rivals.schedule(_id, action.id):
		_status.text = tr("Slander unavailable")
		return
	if action.cost > 0:
		_session.finance.post(-action.cost, "misc")
	_display(_tabs.current_tab)
	changed.emit()


func _sue() -> void:
	if _session.market.rivals.sue(_id):
		_display(_tabs.current_tab)
	else:
		_status.text = tr("Legal action unavailable")


func _buy() -> void:
	var cost: float = _session.market.rivals.buyout_cost(_id)
	_session.market.rivals.player.funds = _session.finance.funds
	if cost > _session.finance.funds or not _session.market.rivals.buyout(_id):
		_status.text = tr("Buyout unavailable")
		return
	_session.finance.post(-cost, "office_expansion")
	_populate()
	_status.text = tr("Buyout complete")
	changed.emit()


func _phone() -> void:
	var question: String = _session.market.rivals.call_ceo(_id)
	if question == "annoyed":
		_status.text = tr("Stop wasting my time.")
		return
	_context = _session.market.rivals.call_context(_id)
	_context.studio_name = _session.studio_name
	_conversation(_dialogue.begin(question, _context))


func _conversation(page: Dictionary) -> void:
	if page.is_empty():
		_display(_tabs.current_tab)
		return
	_clear()
	_text(_content, page.title)
	_text(_content, page.text)
	for index: int in page.options.size():
		var response := _button(_content, page.options[index], _respond.bind(index))
		response.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _company.rival_court == Slander.Court.IMMINENT:
		_button(_content, tr("Reconsider legal action"), _reconsider)


func _respond(index: int) -> void:
	_conversation(_dialogue.choose(index, _context))


func _effect(action: String, details: Dictionary) -> void:
	_session.market.rivals.call_effect(_id, action, details)


func _reconsider() -> void:
	var withdrawn: bool = _session.market.rivals.reconsider(_id)
	_display(_tabs.current_tab)
	_status.text = tr("Lawsuit withdrawn") if withdrawn else tr("Request refused")


func _text(parent: Control, value: String) -> Label:
	var label := Label.new()
	label.text = value
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(action)
	parent.add_child(button)
	return button
