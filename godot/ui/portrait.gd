extends Control

const Catalog = preload("res://assets/portrait/catalog.gd")
const ATLAS = preload("res://assets/portrait/portrait.png")
const DESIGN_SIZE := Vector2(200, 270)

var _appearance: Dictionary


static func options(female: bool) -> Dictionary:
	return (Catalog.FEMALE if female else Catalog.MALE).duplicate(true)


static func valid(face: String, part: String) -> bool:
	return not Catalog.FACES.has(part) or face in Catalog.FACES[part]


func configure(female: bool, appearance: Dictionary) -> void:
	_appearance = {}
	var choices: Dictionary = Catalog.FEMALE if female else Catalog.MALE
	for field: String in choices:
		var values: Array = choices[field]
		_appearance[field] = appearance.get(field, values[0])
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	queue_redraw()


func _draw() -> void:
	if _appearance.is_empty():
		return
	var ratio := minf(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)
	var origin := (size - DESIGN_SIZE * ratio) * 0.5
	draw_rect(Rect2(origin, DESIGN_SIZE * ratio), Color8(0, 0, 0, 175))
	draw_set_transform(origin + Vector2(40, 54) * ratio, 0.0, Vector2.ONE * ratio * 4.0)
	var hair: Color = Catalog.COLORS[_appearance.hair_color]
	_layer(_appearance.shirt, Vector2(-10, 34))
	_layer(_appearance.face, Vector2.ZERO, Catalog.COLORS[_appearance.skin_color])
	_eyes()
	if _appearance.get("beard", "") != "":
		_layer(_appearance.beard, Vector2(8, 20), hair)
		_eyes()
	_layer(_appearance.eyebrows, Vector2(8, 12), hair)
	if _appearance.haircut != "":
		_layer(_appearance.haircut, Vector2(0, -3), hair)
	if _appearance.glasses != "":
		_layer(_appearance.glasses, Vector2(1, 14))


func _eyes() -> void:
	_layer(_appearance.eye + "_outer", Vector2(10, 17))
	_layer(_appearance.eye, Vector2(11, 16), Catalog.COLORS[_appearance.eye_color])


func _layer(id: String, offset: Vector2, tint := Color.WHITE) -> void:
	var part: Array = Catalog.PARTS[id]
	var source: Rect2 = part[0]
	draw_texture_rect_region(ATLAS, Rect2(offset + part[1], source.size), source, tint)
