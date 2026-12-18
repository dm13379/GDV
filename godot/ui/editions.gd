extends VBoxContainer

const Editions = preload("res://sim/development/editions.gd")
const Finance = preload("res://sim/finance.gd")

var project: Dictionary
var ledger: Finance
var selector := OptionButton.new()
var presets := MenuButton.new()
var remove := Button.new()
var remove_all := Button.new()
var title := LineEdit.new()
var price := SpinBox.new()
var parts: Dictionary[String, CheckBox] = {}
var summary := Label.new()
var warning := Label.new()

func bind(game: Dictionary, finance: Finance) -> void:
	project = game
	ledger = finance
	Editions.setup(project)
	var expand := Button.new()
	expand.text = tr("Game editions")
	expand.toggle_mode = true
	add_child(expand)
	var content := VBoxContainer.new()
	content.visible = false
	add_child(content)
	expand.toggled.connect(content.set_visible)
	var line := HBoxContainer.new()
	content.add_child(line)
	selector.fit_to_longest_item = false
	selector.clip_text = true
	selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selector.item_selected.connect(_select)
	line.add_child(selector)
	presets.text = tr("Add edition")
	for id: String in Editions.PRESETS:
		var popup := presets.get_popup()
		popup.add_item(tr(Editions.PRESETS[id].name))
		popup.set_item_metadata(popup.item_count - 1, id)
	presets.get_popup().index_pressed.connect(_add)
	line.add_child(presets)
	remove.text = "−"
	remove.tooltip_text = tr("Remove edition")
	remove.pressed.connect(_remove.bind(false))
	line.add_child(remove)
	remove_all.text = tr("Remove all")
	remove_all.pressed.connect(_remove.bind(true))
	line.add_child(remove_all)
	var edit := HBoxContainer.new()
	content.add_child(edit)
	title.max_length = 25
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_changed.connect(func(_value: String) -> void: _configure())
	edit.add_child(title)
	price.min_value = 0
	price.max_value = 200
	price.prefix = "$"
	price.suffix = ".99"
	price.value_changed.connect(func(_value: float) -> void: _configure())
	edit.add_child(price)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(summary)
	warning.modulate = Color("ff946d")
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(warning)
	for id: String in Editions.PARTS:
		var item: Dictionary = Editions.PARTS[id]
		var check := CheckBox.new()
		check.text = "%s    %d %s    $%.2f" % [tr(item.name), item.value, tr("pts."), item.produce_cost]
		check.clip_text = true
		check.tooltip_text = check.text
		check.toggled.connect(func(_enabled: bool) -> void: _configure())
		parts[id] = check
		content.add_child(check)
	_reload(0)

func _reload(index: int) -> void:
	selector.clear()
	for edition: Dictionary in project.editions:
		selector.add_item(edition.name)
	selector.select(index)
	presets.disabled = selector.item_count >= Editions.MAX_EDITIONS
	remove_all.disabled = selector.item_count == 1
	_select(index)

func _select(index: int) -> void:
	var edition: Dictionary = project.editions[index]
	remove.disabled = index == 0
	title.text = edition.name
	price.editable = index != 0
	price.set_value_no_signal(floorf(edition.price))
	for id: String in parts:
		parts[id].set_pressed_no_signal(edition.parts.has(id))
	_show_cost()

func _show_cost() -> void:
	var edition: Dictionary = project.editions[selector.selected]
	var share := tr("Invalid") if is_nan(edition.fraction) else "%.1f%%" % (edition.fraction * 100.0)
	summary.text = "%s $%.2f    %s $%.2f    %s %d\n%s $%d    %s $%.2f\n%s %s" % [
		tr("Net change per copy"), edition.price - edition.produce_cost,
		tr("Manufacturing cost"), edition.produce_cost, tr("Value"), edition.value,
		tr("Up-front payment"), project.edition_payment, tr("Funds"), ledger.funds,
		tr("Purchase share"), share]
	summary.tooltip_text = tr("Copies prepaid per edition") + " %d" % Editions.PREPAID_COPIES
	warning.text = tr("You do not have enough money.") if ledger.funds < 0 else ""
	warning.visible = not warning.text.is_empty()

func _settle(previous: int, accepted: bool) -> void:
	var difference: int = previous - project.edition_payment
	if difference != 0:
		ledger.post(difference, "game_projects")
	_show_cost()
	if not accepted:
		warning.text = tr("Unable to change edition.")
		warning.show()

func _configure() -> void:
	var selected: Array[String] = []
	for id: String in parts:
		if parts[id].button_pressed:
			selected.append(id)
	var index := selector.selected
	var previous: int = project.edition_payment
	var accepted := Editions.configure(project, index, title.text, price.value, selected)
	if accepted:
		selector.set_item_text(index, project.editions[index].name)
	else:
		_select(index)
	_settle(previous, accepted)

func _add(index: int) -> void:
	var previous: int = project.edition_payment
	var accepted := Editions.add(project, presets.get_popup().get_item_metadata(index))
	if accepted:
		_reload(project.editions.size() - 1)
	_settle(previous, accepted)

func _remove(all: bool) -> void:
	var previous: int = project.edition_payment
	var accepted := true
	if all:
		for index in range(project.editions.size() - 1, 0, -1):
			if not Editions.remove(project, index):
				accepted = false
				break
	else:
		accepted = Editions.remove(project, selector.selected)
	_reload(mini(selector.selected, project.editions.size() - 1))
	_settle(previous, accepted)
