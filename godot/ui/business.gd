extends Control

signal closed

const Session = preload("res://sim/session.gd")
const Finance = preload("res://sim/finance.gd")
const PAGES := [
	"Finances", "Platforms", "Advertising", "Rivals", "Servers", "Contracts & events"
]
const DETAILS := {
	1: preload("res://ui/platforms.gd"),
	2: preload("res://ui/advertising.gd"),
	3: preload("res://ui/rivals.gd"),
	5: preload("res://ui/events.gd"),
}
const MONTHS := [
	"January", "February", "March", "April", "May", "June", "July", "August",
	"September", "October", "November", "December"
]
const LABELS := {
	"paychecks": "Salaries", "activities": "Team activities", "marketing": "Marketing",
	"game_projects": "Game projects", "contracts": "Contracts", "penalties": "Penalties",
	"engine_licensing": "Engine licenses", "platform_licensing": "Platform licenses",
	"office_expansion": "Office expansion", "server_expenses": "Server expenses",
	"loans": "Loans", "misc": "Miscellaneous", "water": "Water", "food": "Food",
	"electricity": "Electricity", "communal": "Communal"
}
const FEES := [4.99, 7.49, 9.99, 11.49, 14.99, 17.49, 19.99, 22.49, 24.99, 26.49, 29.99]
const GOLD := Color("ffc162")

var studio: Session
var balance := Label.new()
var content := VBoxContainer.new()
var scroll := ScrollContainer.new()
var tabs := TabBar.new()

func bind(session: Session) -> void:
	studio = session
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.08, 0.64)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -492
	panel.offset_right = 492
	panel.offset_top = -320
	panel.offset_bottom = 320
	var frame := VBoxContainer.new()
	panel.add_child(frame)
	var title := HBoxContainer.new()
	frame.add_child(title)
	_label(title, session.studio_name, GOLD).size_flags_horizontal = SIZE_EXPAND_FILL
	title.add_child(balance)
	_button(title, tr("Close"), closed.emit)
	frame.add_child(tabs)
	for page: String in PAGES:
		tabs.add_tab(tr(page))
	var config := studio.campaign.config
	var projects_hidden: bool = config.hud in [1, 2]
	tabs.set_tab_hidden(1, projects_hidden)
	tabs.set_tab_hidden(2, projects_hidden or "advertise_game" in config.restrictions
			or "generic_project_interaction" in config.restrictions)
	tabs.set_tab_hidden(3, "rival_game_companies" in config.restrictions)
	tabs.tab_changed.connect(_page)
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	frame.add_child(scroll)
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(content)
	_page(0)

func open_platforms() -> void:
	if not tabs.is_tab_hidden(1):
		tabs.current_tab = 1

func open_rivals() -> void:
	if not tabs.is_tab_hidden(3):
		tabs.current_tab = 3

func open_conventions() -> void:
	tabs.current_tab = 5
	var event_tabs: TabBar = content.get_child(0).get("tabs")
	if not event_tabs.is_tab_disabled(1):
		event_tabs.current_tab = 1

func _update_balance() -> void:
	balance.text = tr("Funds: FUNDS").replace("FUNDS", _cash(studio.finance.funds))

func _page(index: int) -> void:
	_update_balance()
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	scroll.scroll_vertical = 0
	match index:
		0: _finance()
		4: _servers()
		_:
			if index == 1:
				studio.dispatch("projectsMenu.EVENTS.PLATFORMS_TAB_OPENED")
			elif index == 2:
				studio.dispatch("gameProject.EVENTS.ADVERT_MENU_OPENED")
			var page: VBoxContainer = DETAILS[index].new()
			content.add_child(page)
			page.connect("changed", _update_balance)
			page.call("bind", studio)

func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _label(parent: Control, caption: String, tint: Color = Color.WHITE) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label

func _cash(value: float) -> String:
	var digits := str(roundi(absf(value)))
	for i in range(digits.length() - 3, 0, -3):
		digits = digits.insert(i, ",")
	return ("-$" if value < 0 else "$") + digits

func _finance() -> void:
	var account := studio.finance
	var loan := HBoxContainer.new()
	content.add_child(loan)
	_label(loan, tr("Loan: LOAN/MAX").replace("LOAN", _cash(account.loan)).replace(
			"MAX", _cash(Finance.MAX_LOAN)), GOLD).size_flags_horizontal = SIZE_EXPAND_FILL
	_label(loan, tr("Interest rate: LOAN/month").replace("LOAN", _cash(account.interest())))
	_button(loan, "− " + _cash(Finance.LOAN_STEP), _loan.bind(-Finance.LOAN_STEP)).disabled = account.loan == 0
	_button(loan, "+ " + _cash(Finance.LOAN_STEP), _loan.bind(Finance.LOAN_STEP)).disabled = account.loan >= Finance.MAX_LOAN
	var costs := studio.market.mmo.monthly_costs()
	var expenses := {
		tr("Office expenses"): 0, tr("Employee salaries"): 0,
		tr("Rented servers"): costs.rent, tr("Server running costs"): costs.servers,
		tr("Customer support costs"): costs.support
	}
	for cost: int in studio.office.monthly_costs(studio.staff.employees).values():
		expenses[tr("Office expenses")] += cost
	for salary in studio.staff.salaries():
		expenses[tr("Employee salaries")] += salary
	var total_expenses := 0.0
	for value: float in expenses.values():
		total_expenses += value
	var summary := _label(content, tr("Monthly costs") + "   " + _cash(total_expenses))
	summary.mouse_filter = MOUSE_FILTER_STOP
	summary.tooltip_text = tr("Expenses breakdown")
	for key: String in expenses:
		var percentage: float = expenses[key] * 100.0 / total_expenses if total_expenses else 0.0
		summary.tooltip_text += "\n%s: %s (%.1f%%)" % [key, _cash(expenses[key]), percentage]
	var table := GridContainer.new()
	table.columns = account.history.size() + 1
	content.add_child(table)
	_label(table, tr("Finances"), GOLD).custom_minimum_size.x = 186
	var totals: Array[float] = []
	for month in account.history:
		_cell(table, tr(MONTHS[month.month - 1]), GOLD)
		totals.append(0.0)
	for category in Finance.CATEGORIES:
		_label(table, tr(LABELS[category]))
		for i in account.history.size():
			var amount: float = account.history[i]["values"][category]
			totals[i] += amount
			_cell(table, _cash(amount), Color("ff8686") if amount < 0 else (
					Color("93e8ac") if amount > 0 else Color("94a4b9")))
	_label(table, tr("Total"), GOLD)
	for total in totals:
		_cell(table, _cash(total), GOLD)

func _cell(table: GridContainer, caption: String, tint: Color) -> void:
	var label := _label(table, caption, tint)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _loan(amount: int) -> void:
	if studio.finance.change_loan(amount):
		_page(0)

func _servers() -> void:
	var mmo := studio.market.mmo
	_label(content, tr("Server capacity") + "   %d" % mmo.capacity(), GOLD)
	var costs := mmo.monthly_costs()
	_label(content, tr("Monthly costs") + "   " + _cash(costs.rent + costs.servers + costs.support))
	for support in [false, true]:
		var row := HBoxContainer.new()
		content.add_child(row)
		var title := tr("Customer support") if support else tr("Rented servers")
		var count: int = mmo.support if support else mmo.servers
		_label(row, title + "   %d" % count).size_flags_horizontal = SIZE_EXPAND_FILL
		for change in [-1, 1]:
			var button := _button(row, "−" if change < 0 else "+", _rent.bind(support, change))
			button.disabled = count == 0 if change < 0 else studio.finance.funds < mmo.MONTHLY_RENT
			button.tooltip_text = tr("Right click") + " × 5"
			button.gui_input.connect(_bulk_rent.bind(support, change))
	content.add_child(HSeparator.new())
	for id in mmo.games:
		var game := mmo.games[id]
		_label(content, id + "    " + tr("Subscribers") + "   %d" % game.subscribers, GOLD)
		var row := HBoxContainer.new()
		content.add_child(row)
		_label(row, tr("Subscription fee"))
		var fees := OptionButton.new()
		row.add_child(fees)
		for fee in FEES:
			fees.add_item("$%.2f" % fee)
			if is_equal_approx(game.fee, fee):
				fees.select(fees.item_count - 1)
		fees.item_selected.connect(_set_fee.bind(id))
		_button(row, tr("Consult"), _request.bind(id, false))
		var feedback := _button(row, tr("Analyze feedback"), _request.bind(id, true))
		feedback.disabled = game.evaluations <= 0 or game.manager > 0
		_button(row, tr("Announce shutdown"), _announce.bind(id)).disabled = game.announced
		_button(row, tr("Shut down"), _confirm_shutdown.bind(id))

func _bulk_rent(event: InputEvent, support: bool, change: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_rent(support, change * 5)

func _rent(support: bool, change: int) -> void:
	var mmo := studio.market.mmo
	var warned := mmo.warned
	var delta := mmo.rental(support, change, studio.finance.funds)
	if delta != 0:
		studio.finance.post(delta, "server_expenses")
	_page(4)
	if not warned and mmo.warned:
		_label(content, tr("Renting a server costs %s per month. Click again to rent.") % _cash(mmo.MONTHLY_RENT), GOLD)
	elif change > 0 and delta == 0:
		_label(content, tr("Not enough money"), GOLD)

func _set_fee(index: int, id: String) -> void:
	studio.market.mmo.set_fee(id, FEES[index])

func _request(id: String, feedback: bool) -> void:
	var mmo := studio.market.mmo
	var available := mmo.begin_feedback(id) if feedback else mmo.consult(id)
	if available:
		closed.emit()
	else:
		_page(4)
		_label(content, tr("No available manager"), GOLD)

func _announce(id: String) -> void:
	studio.market.mmo.announce_shutdown(id)
	_page(4)

func _confirm_shutdown(id: String) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.dialog_text = tr("Shut down") + " " + id + "?"
	add_child(dialog)
	dialog.confirmed.connect(func() -> void:
		studio.market.mmo.shutdown(id)
		_page(4))
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible:
			dialog.queue_free())
	dialog.popup_centered()
