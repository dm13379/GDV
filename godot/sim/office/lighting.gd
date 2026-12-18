extends RefCounted

const Catalog = preload("res://sim/office/catalog.gd")

static func update(level: Dictionary) -> void:
	var brightness: Dictionary[Vector2i, float] = {}
	var opaque: Dictionary[Vector2i, bool] = {}
	var lamps: Array[Dictionary] = []
	var targets: Array[Dictionary] = []
	for item: Dictionary in level.objects:
		var spec: Dictionary = Catalog.OBJECTS[item["class"]]
		item.lit = true
		if spec.illuminationRadius > 0:
			lamps.append(item)
		if spec.minimumIllumination > 0:
			targets.append(item)
		if item["class"] == "bookshelf":
			for cell: Vector2i in _cells(_bounds(item)):
				opaque[cell] = true

	# 原版只朝有照度要求的物件投射，路径上的格子也会得到光照。
	for lamp: Dictionary in lamps:
		var source := Vector2i(lamp.x, lamp.y)
		var radius: float = Catalog.OBJECTS[lamp["class"]].illuminationRadius
		var visited: Dictionary[Vector2i, bool] = {}
		var bounds := Rect2i(source - Vector2i.ONE * int(radius), Vector2i.ONE * (2 * int(radius) + 1))
		for target: Dictionary in targets:
			if lamp.room != target.room or not bounds.intersects(_bounds(target)):
				continue
			for cell: Vector2i in _cells(_bounds(target)):
				if not visited.has(cell):
					_cast(level.tiles, source, cell, radius, opaque, visited, brightness)
	for item: Dictionary in targets:
		var minimum: float = Catalog.OBJECTS[item["class"]].minimumIllumination
		for cell: Vector2i in _cells(_bounds(item)):
			if brightness.get(cell, 0.0) < minimum:
				item.lit = false
				break
	level.brightness = brightness

static func _bounds(item: Dictionary) -> Rect2i:
	var size: Vector2i = Catalog.OBJECTS[item["class"]].size
	if item.rotation in [2, 8]:
		size = Vector2i(size.y, size.x)
	return Rect2i(Vector2i(item.x, item.y), size)

static func _cells(bounds: Rect2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			cells.append(Vector2i(x, y))
	return cells

static func _cast(tiles: Dictionary, source: Vector2i, target: Vector2i, radius: float,
		opaque: Dictionary[Vector2i, bool], visited: Dictionary[Vector2i, bool],
		brightness: Dictionary[Vector2i, float]) -> void:
	var delta := target - source
	var steps := maxi(absi(delta.x), absi(delta.y))
	if steps == 0:
		return
	var cell := source
	for i in range(steps + 1):
		visited[cell] = true
		brightness[cell] = maxf(brightness.get(cell, 0.0), 1.0 - sqrt((cell - source).length_squared()) / radius)
		if cell == target or opaque.has(cell):
			return
		var fraction := float(i + 1) / steps
		var next := Vector2i(floori(source.x + delta.x * fraction), floori(source.y + delta.y * fraction))
		if not tiles.has(next):
			return
		var walls: Array = tiles[cell].walls
		var opposite: Array = tiles[next].walls
		if next.x != cell.x:
			var side := 1 if next.x > cell.x else 3
			if walls[side] != 0 or opposite[side ^ 2] != 0:
				return
		if next.y != cell.y:
			var side := 2 if next.y > cell.y else 0
			if walls[side] != 0 or opposite[side ^ 2] != 0:
				return
		cell = next
