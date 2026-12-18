extends RefCounted

const Preferences = preload("res://ui/preferences.gd")
const Catalog = preload("res://sim/office/catalog.gd")
const DIRECTIONS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const STEP_SIZE := {7: 2.0, 10: 1.5, 14: 1.0}

var _cache: Dictionary = {}
var _stamp: Array = []


func invalidate(settings: Array) -> bool:
	if settings == _stamp:
		return false
	_stamp = settings
	_cache.clear()
	return true


static func shadow(view: Control, cells: Dictionary, visible_cells: Rect2i, day: float, zoom: float) -> void:
	var direction := -Vector2.from_angle(day / 240 * TAU) * 40 * minf(1, zoom)
	var colors := PackedColorArray([Color(0, 0, 0, 0.6), Color(0, 0, 0, 0.6), Color(0, 0, 0, 0.4), Color(0, 0, 0, 0.4)])
	view.draw_set_transform(Vector2.ZERO)
	for pos: Vector2i in cells:
		if not visible_cells.has_point(pos):
			continue
		var center: Vector2 = view.call("screen_at", Vector2(pos) + Vector2.ONE * 0.5)
		for side: Vector2i in DIRECTIONS:
			if cells.has(pos + side) or direction.dot(Vector2(side)) <= 0.001:
				continue
			var edge := Vector2(side) * 24 * zoom
			var left := center + edge - edge.orthogonal()
			var right := center + edge + edge.orthogonal()
			view.draw_polygon(PackedVector2Array([left, right, right + direction, left + direction]), colors)


static func _ambient(walls: Array, sample: Vector2) -> float:
	var count := Preferences.ao_samples
	if not Preferences.ambient_occlusion or count == 0:
		return 1.0
	var shade := 0.0
	for i in 4:
		if walls[i] == 0:
			continue
		var distance := 24.0 - sample.dot(Vector2(DIRECTIONS[i]))
		var step_size: float = STEP_SIZE[count]
		for step in count:
			if absf(distance - step_size * step) <= 2:
				shade += count - step
	return 1.0 - clampf(0.6 * shade / (count * count), 0.0, 1.0)


func _bake(level: Dictionary) -> Dictionary:
	var resolution := Preferences.lightmap_size
	var tiles: Dictionary = level.tiles
	var bounds := Rect2i()
	for pos: Vector2i in tiles:
		var tile := Rect2i(pos, Vector2i.ONE)
		bounds = bounds.merge(tile) if bounds.has_area() else tile
	var image := Image.create_empty(bounds.size.x * resolution, bounds.size.y * resolution, false, Image.FORMAT_RGBA8)
	var occlusion := Image.create_empty(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8)
	var sources: Array[Vector3] = []
	for obj: Dictionary in level.objects:
		var radius: float = Catalog.OBJECTS[obj["class"]].illuminationRadius
		if radius > 0:
			sources.append(Vector3(obj.x, obj.y, radius))
	for pos: Vector2i in tiles:
		var corner := (pos - bounds.position) * resolution
		var value: float = level.brightness.get(pos, 0.0)
		for y in resolution:
			for x in resolution:
				var sample := (Vector2(x, y) + Vector2.ONE * 0.5) / resolution - Vector2.ONE * 0.5
				var light := 0.0
				if value > 0:
					for source in sources:
						var distance := (Vector2(pos) + sample).distance_to(Vector2(source.x, source.y))
						light = maxf(light, minf(value + sample.length() / source.z, 1.0 - distance / source.z))
				var factor := _ambient(tiles[pos].walls, sample * 48)
				image.set_pixelv(corner + Vector2i(x, y), Color(0, 0, 0, 1.0 - light))
				occlusion.set_pixelv(corner + Vector2i(x, y), Color(0, 0, 0, 1.0 - factor))
	return {"texture": ImageTexture.create_from_image(image), "bounds": bounds, "occlusion": ImageTexture.create_from_image(occlusion)}


func lightmap(view: Control, index: int, level: Dictionary, zoom: float, ambient: float) -> void:
	if level.tiles.is_empty():
		return
	if not _cache.has(index):
		_cache[index] = _bake(level)
	var item: Dictionary = _cache[index]
	var bounds: Rect2i = item.bounds
	var corner: Vector2 = view.call("screen_at", Vector2(bounds.position))
	view.draw_set_transform(Vector2.ZERO)
	view.draw_texture_rect(item.texture, Rect2(corner, Vector2(bounds.size) * 48 * zoom), false, Color(1, 1, 1, 1.0 - ambient))
	if Preferences.ambient_occlusion:
		view.draw_texture_rect(item.occlusion, Rect2(corner, Vector2(bounds.size) * 48 * zoom), false)
