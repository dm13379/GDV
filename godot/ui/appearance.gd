extends VBoxContainer

const Portrait = preload("res://ui/portrait.gd")
const LABELS := {
	"face": "Face type", "haircut": "Hair style", "hair_color": "Hair color",
	"beard": "Facial hair", "glasses": "Glasses", "eyebrows": "Eyebrows",
	"eye": "Eyes", "eye_color": "Eye color", "skin_color": "Skin color", "shirt": "Shirt"
}
const Data = preload("res://assets/portrait/appearance_data.gd")

var _female: bool
var _catalog: Dictionary
var _appearance: Dictionary[String, String] = {}
var _controls: Dictionary[String, HBoxContainer] = {}
var _portrait := Portrait.new()
var _rng := RandomNumberGenerator.new()


func configure(female: bool) -> void:
	if not _controls.is_empty() and _female == female:
		return
	_female = female
	_catalog = Portrait.options(female)
	if _controls.is_empty():
		_build()
	_randomize_appearance()


func selection() -> Dictionary:
	return _appearance.duplicate()


func _build() -> void:
	var title := Label.new()
	title.text = tr("Appearance")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	var layout := HBoxContainer.new()
	add_child(layout)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 3)
	layout.add_child(rows)
	for key: String in LABELS:
		var row := HBoxContainer.new()
		rows.add_child(row)
		_controls[key] = row
		var label := Label.new()
		label.text = tr(LABELS[key])
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		for direction: int in [-1, 1]:
			var button := Button.new()
			button.text = "‹" if direction < 0 else "›"
			button.custom_minimum_size = Vector2(28, 28)
			button.pressed.connect(_step.bind(key, direction))
			row.add_child(button)
	var backdrop := PanelContainer.new()
	layout.add_child(backdrop)
	backdrop.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_portrait.custom_minimum_size = Vector2(168, 216)
	backdrop.add_child(_portrait)
	var randomize_button := Button.new()
	randomize_button.text = tr("Randomize appearance")
	randomize_button.pressed.connect(_randomize_appearance)
	add_child(randomize_button)


func _randomize_appearance() -> void:
	_appearance = Data.generate(_female, _rng)
	_refresh()


func _step(key: String, direction: int) -> void:
	var options := Data.options(_catalog, _appearance, key)
	_appearance[key] = options[posmod(options.find(_appearance[key]) + direction, options.size())]
	_refresh()


func _refresh() -> void:
	for key: String in LABELS:
		var options := Data.options(_catalog, _appearance, key)
		if _appearance[key] not in options:
			_appearance[key] = "" if options.is_empty() else options[0]
		var row := _controls[key]
		for child in row.get_children():
			if child is Button:
				child.disabled = options.size() <= 1
	_portrait.configure(_female, _appearance)
