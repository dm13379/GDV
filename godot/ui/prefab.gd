extends RefCounted

const ROOF_CYCLES := [
	[23, 24, 25, 26], [27, 28, 29, 30], [31, 32, 33, 34],
	[35, 351, 36, 361], [37, 371, 372, 373]
]
const EDGES := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const DIRECTIONS := [1, 2, 4, 8]


static func create(name: String) -> Dictionary:
	return {
		"id": name, "x": 0, "y": 0, "rotation": 1, "playerOwned": false,
		"cost": 1000, "floorCost": 20000, "floors": 3, "expandable": {},
		"tiles": [], "objects": [], "roofObjects": []
	}


static func _rotate(point: Vector2i, turns: int) -> Vector2i:
	for step in turns:
		point = Vector2i(-point.y, point.x)
	return point


# The map importer anchors multi-cell furniture at the occupied top left tile.
static func _offset(kind: String, orientation: int) -> Vector2i:
	var square := kind in ["workplace", "barbell_bench", "squat_rack"]
	var wide := square or kind in ["bookshelf", "snack_vending_machine"]
	return Vector2i(-int(wide and orientation in [1, 2]), -int(square and orientation in [2, 3]))


static func place(source: Dictionary, pos: Vector2i, turns: int) -> Dictionary:
	var result := source.duplicate(true)
	turns = posmod(turns, 4)
	var old_turn := DIRECTIONS.find(source.rotation)
	var new_turn := (old_turn + turns) % 4
	result.rotation = DIRECTIONS[new_turn]
	result.x = pos.x
	result.y = pos.y
	var origin := _rotate(Vector2i(source.x, source.y), turns)
	for index in result.tiles.size():
		var tile: Dictionary = result.tiles[index]
		var point := _rotate(Vector2i(tile.x, tile.y), turns)
		tile.x = point.x
		tile.y = point.y
		if index == 0:
			origin = point
		else:
			origin = origin.min(point)
		var walls: Array = tile.walls.duplicate()
		for side in 4:
			tile.walls[(side + turns) % 4] = walls[side]
		for cycle: Array in ROOF_CYCLES:
			if tile.roof in cycle:
				tile.roof = cycle[(cycle.find(tile.roof) + turns) % 4]
				break
	var shift := pos - origin
	for tile: Dictionary in result.tiles:
		tile.x += shift.x
		tile.y += shift.y
	for key: String in ["objects", "roofObjects"]:
		for item: Dictionary in result[key]:
			var point := Vector2i(item.x, item.y)
			if key == "objects":
				point -= _offset(item["class"], old_turn)
				point = _rotate(point, turns) + shift + _offset(item["class"], new_turn)
			else:
				point = _rotate(point, turns) + shift * 48
			item.x = point.x
			item.y = point.y
			item.rotation = DIRECTIONS[(DIRECTIONS.find(item.rotation) + turns) % 4]
	return result


static func _paint_tile(data: Dictionary, mode: int, pos: Vector2i, value: int, side: int) -> void:
	var tile: Dictionary = {}
	for cell: Dictionary in data.tiles:
		if cell.x == pos.x and cell.y == pos.y:
			tile = cell
			break
	if tile.is_empty():
		if value == 0:
			return
		tile = {"x": pos.x, "y": pos.y, "id": 0, "roof": 0, "walls": [0, 0, 0, 0]}
		data.tiles.append(tile)
	match mode:
		0: tile.id = value
		1: tile.walls[side] = value
		3: tile.roof = value
	if tile.id == 0 and tile.roof == 0 and tile.walls == [0, 0, 0, 0]:
		data.tiles.erase(tile)


static func paint(data: Dictionary, mode: int, pos: Vector2i, value: Variant, turns: int, erase: bool) -> void:
	var side := posmod(turns, 4)
	if mode in [0, 1, 3]:
		_paint_tile(data, mode, pos, 0 if erase else int(value), side)
		if mode == 1 and erase:
			_paint_tile(data, mode, pos + EDGES[side], 0, (side + 2) % 4)
		return
	var items: Array = data.objects if mode == 2 else data.roofObjects
	var unit := 1 if mode == 2 else 48
	var entrance: bool = mode == 2 and value == "door"
	for index in range(items.size() - 1, -1, -1):
		var existing: Dictionary = items[index]
		if Vector2i(existing.x, existing.y) / unit == pos:
			items.remove_at(index)
		elif existing.get("main", false):
			entrance = false
	if not erase:
		var item := {"class": value, "rotation": DIRECTIONS[side], "x": pos.x * unit, "y": pos.y * unit}
		if entrance:
			item.main = true
		items.append(item)


static func problem(data: Dictionary) -> String:
	for item: Dictionary in data.objects:
		if item.get("main", false):
			return ""
	return TranslationServer.translate("Can't save prefab - no entrance door placed")
