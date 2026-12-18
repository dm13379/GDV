extends CenterContainer

signal completed(config: Dictionary)
signal cancelled

const Appearance := preload("appearance.gd")
const Recruitment := preload("res://sim/staff/recruitment.gd")
const TRAITS := ["hyper", "perfectionist", "silver_tongue", "bug_magnet"]

var portrait := Appearance.new()
var gender := OptionButton.new()
var points := Label.new()
var attributes: Dictionary[String, SpinBox] = {}
var traits: Array[OptionButton] = []
var interests: Array[OptionButton] = []
var status := Label.new()

func setup(in_game: bool) -> void:
	var frame := PanelContainer.new()
	add_child(frame)
	var body := VBoxContainer.new()
	frame.add_child(body)
	var title := Label.new()
	title.text = "CREATE_YOUR_CHARACTER_TITLE"
	title.add_theme_font_size_override("font_size", 24)
	body.add_child(title)
	var split := HBoxContainer.new()
	body.add_child(split)
	var left := VBoxContainer.new()
	split.add_child(left)
	left.custom_minimum_size.x = 440
	left.add_child(portrait)
	gender.add_item(tr("Male"))
	gender.add_item(tr("Female"))
	gender.select(randi_range(0, 1))
	gender.item_selected.connect(func(index: int) -> void: portrait.configure(index == 1))
	left.add_child(gender)
	portrait.configure(gender.selected == 1)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 250
	split.add_child(right)
	right.add_child(points)
	for attribute: String in ["intelligence", "vision", "charisma", "speed"]:
		var row := HBoxContainer.new()
		right.add_child(row)
		var label := Label.new()
		label.text = attribute.to_upper()
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(label)
		var amount := SpinBox.new()
		amount.min_value = 0
		amount.max_value = 10
		amount.value_changed.connect(_refresh_budget)
		row.add_child(amount)
		attributes[attribute] = amount
	_refresh_budget(0)
	_choices(right, "TRAITS", TRAITS, traits)
	var allowed: Array = Recruitment.INTERESTS.duplicate()
	allowed.erase("lifting")
	allowed.erase("pacifism")
	_choices(right, "INTERESTS", allowed, interests)
	body.add_child(status)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(actions)
	if not in_game:
		var cancel := Button.new()
		cancel.text = "CANCEL"
		cancel.custom_minimum_size.x = 100
		cancel.pressed.connect(cancelled.emit)
		actions.add_child(cancel)
	var confirm := Button.new()
	confirm.text = "CONFIRM_PLAYER_CHARACTER" if in_game else "CONFIRM_AND_START_GAME"
	confirm.custom_minimum_size.x = 200
	confirm.pressed.connect(_submit)
	actions.add_child(confirm)

func _refresh_budget(_value: float) -> void:
	var remaining := 16
	for amount in attributes.values():
		remaining -= int(amount.value)
	points.text = "%s (%d)" % [tr("ATTRIBUTES"), remaining]
	for amount in attributes.values():
		amount.max_value = mini(10, int(amount.value) + remaining)

func _choices(parent: VBoxContainer, title: String, keys: Array, slots: Array[OptionButton]) -> void:
	var label := Label.new()
	label.text = title
	parent.add_child(label)
	for index in 2:
		var picker := OptionButton.new()
		picker.add_item(tr("None"))
		for key: String in keys:
			var token: String = {"martialarts": "MARTIAL_ARTS", "milsim": "MILSIM_INTEREST"}.get(key, key.to_upper())
			picker.add_item(tr(token))
			picker.set_item_metadata(picker.item_count - 1, key)
			picker.get_popup().set_item_tooltip(picker.item_count - 1, tr(token + "_DESCRIPTION"))
		slots.append(picker)
		parent.add_child(picker)
		picker.item_selected.connect(_filter.bind(slots, index))

func _filter(index: int, slots: Array[OptionButton], slot: int) -> void:
	var other := slots[1 - slot]
	var choice: String = slots[slot].get_item_metadata(index) if index else ""
	for item in range(1, other.item_count):
		var candidate: String = other.get_item_metadata(item)
		var conflict := choice == "hyper" and candidate in ["perfectionist", "bug_magnet"]
		conflict = conflict or (candidate == "hyper" and choice in ["perfectionist", "bug_magnet"])
		other.set_item_disabled(item, candidate == choice or conflict)

func _selected(slots: Array[OptionButton]) -> Array[String]:
	var result: Array[String] = []
	for picker in slots:
		if picker.selected > 0:
			result.append(picker.get_item_metadata(picker.selected))
	return result

func _submit() -> void:
	var values := {}
	for key: String in attributes:
		values[key] = int(attributes[key].value)
	var config := {"female": gender.selected == 1, "attributes": values,
		"traits": _selected(traits), "interests": _selected(interests), "appearance": portrait.selection()}
	completed.emit(config)
