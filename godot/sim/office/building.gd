extends RefCounted

signal layout_changed
signal construction_event(event_name: String)

const Finance = preload("res://sim/finance.gd")
const Catalog = preload("res://sim/office/catalog.gd")
const Rooms = preload("res://sim/office/rooms.gd")
const SIDES := [1, 2, 4, 8]
const STEPS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const BORDER := 1
const DOOR := 1000
const NEW_FLOOR := 2

var buildings: Array[Dictionary] = []
var library := preload("res://sim/office/library.gd").new()
var building_purchases: bool = true
var finance: Finance
var revision: int = 0
var current_day: float = 0.0


func book_boosts(index: int) -> Dictionary:
	return library.boosts(index)


func building_at(pos: Vector2i) -> int:
	for index in buildings.size():
		if pos in buildings[index].levels[0].tiles:
			return index
	return -1


func _owned_level(pos: Vector2i, floor_number: int) -> Dictionary:
	var index := building_at(pos)
	if index < 0 or not buildings[index].owned or floor_number < 1:
		return {}
	var levels: Array = buildings[index].levels
	return levels[floor_number - 1] if floor_number <= levels.size() else {}


func _pay(cost: int) -> bool:
	if cost > 0 and finance.funds < cost:
		return false
	if cost != 0:
		finance.post(-cost, "office_expansion")
	return true


func buy(index: int) -> bool:
	if not building_purchases or index < 0 or index >= buildings.size():
		return false
	var building := buildings[index]
	if building.owned or not _pay(building.cost):
		return false
	building.owned = true
	revision += 1
	layout_changed.emit()
	construction_event.emit("officeBuilding.EVENTS.PURCHASED")
	return true


func take_over(offices: Array) -> void:
	for building in buildings:
		if not building.owned and building.id in offices:
			building.owned = true
			revision += 1
			layout_changed.emit()


func add_floor(index: int) -> bool:
	if index < 0 or index >= buildings.size():
		return false
	var building := buildings[index]
	if not building.owned or building.levels.size() >= building.floors or not _pay(building.floorCost):
		return false
	var tiles: Dictionary[Vector2i, Dictionary] = {}
	for pos: Vector2i in building.levels[0].tiles:
		tiles[pos] = _new_tile(pos)
	_borders(tiles)
	var objects: Array[Dictionary] = []
	var level := {"tiles": tiles, "objects": objects}
	building.levels.append(level)
	reindex(level)
	revision += 1
	layout_changed.emit()
	return true


static func _new_tile(pos: Vector2i) -> Dictionary:
	return {"x": pos.x, "y": pos.y, "id": NEW_FLOOR, "roof": 0, "walls": [0, 0, 0, 0]}


static func _borders(tiles: Dictionary) -> void:
	for pos: Vector2i in tiles:
		for side in 4:
			if not tiles.has(pos + STEPS[side]) and tiles[pos].walls[side] == 0:
				tiles[pos].walls[side] = BORDER


func expand(index: int, rotation: int, id: int) -> bool:
	if index < 0 or index >= buildings.size() or rotation not in SIDES or id not in Catalog.FLOORS:
		return false
	var building := buildings[index]
	if not building.owned or building.expandable.get(rotation, 0) <= 0:
		return false
	var side := SIDES.find(rotation)
	var step: Vector2i = STEPS[side]
	var row: Array[Vector2i] = []
	var extent := -INF
	for pos: Vector2i in building.levels[0].tiles:
		var distance := Vector2(pos).dot(Vector2(step))
		if distance > extent:
			extent = distance
			row.clear()
		if distance == extent:
			row.append(pos + step)
	for pos in row:
		if building_at(pos) >= 0:
			return false
	# Original affordability uses the selected floor, but buyRow lays type 2 on every level.
	if finance.funds < row.size() * (500 + Catalog.FLOORS[id].cost):
		return false
	if not _pay(row.size() * (500 + building.levels.size() * Catalog.FLOORS[NEW_FLOOR].cost)):
		return false
	for level: Dictionary in building.levels:
		for pos in row:
			var old_tile: Dictionary = level.tiles[pos - step]
			var tile := _new_tile(pos)
			tile.walls[side] = old_tile.walls[side]
			old_tile.walls[side] = 0
			level.tiles[pos] = tile
		_borders(level.tiles)
		reindex(level)
	building.expandable[rotation] -= 1
	revision += 1
	layout_changed.emit()
	construction_event.emit("studio.expansion.EVENTS.EXPANDED_OFFICE")
	return true


static func _coverage(definition: Dictionary, pos: Vector2i, rotation: int) -> Rect2i:
	var size: Vector2i = definition.size
	if rotation == 2 or rotation == 8:
		size = Vector2i(size.y, size.x)
	return Rect2i(pos, size)


static func _set_wall(tiles: Dictionary, pos: Vector2i, side: int, id: int) -> void:
	var neighbor: Vector2i = pos + STEPS[side]
	if tiles.has(pos):
		tiles[pos].walls[side] = id
	if tiles.has(neighbor):
		tiles[neighbor].walls[(side + 2) % 4] = id


func reindex(level: Dictionary) -> void:
	var blocked: Dictionary[Vector2i, bool] = {}
	var occupied: Dictionary[Vector2i, Dictionary] = {}
	var heights: Dictionary[Vector2i, Array] = {}
	for obj: Dictionary in level.objects:
		var pos := Vector2i(obj.x, obj.y)
		var definition: Dictionary = Catalog.OBJECTS[obj["class"]]
		var rect := _coverage(definition, pos, obj.rotation)
		for y in range(pos.y, rect.end.y):
			for x in range(pos.x, rect.end.x):
				var cell := Vector2i(x, y)
				occupied[cell] = obj
				if not heights.has(cell):
					heights[cell] = []
				heights[cell].append(definition.placementHeight)
				if definition.blocks:
					blocked[cell] = true
		if obj["class"] == "door":
			_set_wall(level.tiles, pos, SIDES.find(obj.rotation), DOOR)
	level.blocked = blocked
	level.occupied = occupied
	level.heights = heights
	Rooms.update(level)


static func _door_fits(level: Dictionary, pos: Vector2i, side: int) -> bool:
	var destination: Vector2i = pos + STEPS[side]
	if not level.tiles.has(destination) or level.blocked.has(destination):
		return false
	for flank: int in [(side + 1) % 4, (side + 3) % 4]:
		var neighbor: Vector2i = pos + STEPS[flank]
		if level.tiles[pos].walls[flank] == 0 and (
				not level.tiles.has(neighbor) or level.tiles[neighbor].walls[side] == 0):
			return false
	return true


static func _fits(level: Dictionary, id: String, pos: Vector2i, rotation: int) -> bool:
	if level.is_empty() or rotation not in SIDES or id not in Catalog.OBJECTS:
		return false
	var definition: Dictionary = Catalog.OBJECTS[id]
	var side := SIDES.find(rotation)
	var behind := (side + 2) % 4
	var rect := _coverage(definition, pos, rotation)
	for y in range(pos.y, rect.end.y):
		for x in range(pos.x, rect.end.x):
			var cell := Vector2i(x, y)
			if not level.tiles.has(cell):
				return false
			if level.heights.has(cell) and definition.placementHeight in level.heights[cell]:
				return false
			var walls: Array = level.tiles[cell].walls
			if (x > pos.x and walls[3] != 0) or (y > pos.y and walls[0] != 0):
				return false
			if definition.requiresWallBehind and walls[behind] == 0:
				return false
			if definition.requiresWallInFront and walls[side] == 0:
				return false
			if definition.requiresNoWallInDirection and walls[side] != 0:
				return false
			if definition.entrance and not rect.has_point(cell + STEPS[behind]):
				var opening: Vector2i = cell + STEPS[behind]
				if not level.tiles.has(opening) or level.blocked.has(opening) or walls[behind] != 0:
					return false
	return id != "door" or _door_fits(level, pos, side)


func _fits_floors(id: String, pos: Vector2i, rotation: int, floor_number: int) -> bool:
	var level := _owned_level(pos, floor_number)
	if not _fits(level, id, pos, rotation):
		return false
	if id != "staircase":
		return true
	if rotation != 1 and rotation != 4:
		return false
	for obj: Dictionary in level.objects:
		if obj["class"] == id and not obj.get("upper", false):
			return false
	return _fits(_owned_level(pos, floor_number + 1), id, pos, rotation)


func _install(level: Dictionary, obj: Dictionary, floor_number: int) -> void:
	level.objects.append(obj)
	reindex(level)
	if obj["class"] == "staircase":
		var above := _owned_level(Vector2i(obj.x, obj.y), floor_number + 1)
		var landing := obj.duplicate()
		landing.upper = true
		above.objects.append(landing)
		reindex(above)


func can_place(id: String, pos: Vector2i, rotation: int, floor_number: int = 1) -> bool:
	return id in Catalog.OBJECTS and Catalog.OBJECTS[id].purchasable and (
			finance.funds >= Catalog.OBJECTS[id].cost and _fits_floors(id, pos, rotation, floor_number))


func place(id: String, pos: Vector2i, rotation: int, floor_number: int = 1) -> bool:
	if not can_place(id, pos, rotation, floor_number):
		return false
	var level := _owned_level(pos, floor_number)
	_pay(Catalog.OBJECTS[id].cost)
	_install(level, {"x": pos.x, "y": pos.y, "class": id, "rotation": rotation,
			"purchase_day": current_day, "progressionLevel": 1}, floor_number)
	revision += 1
	layout_changed.emit()
	return true


func _detach(level: Dictionary, obj: Dictionary, floor_number: int) -> void:
	level.objects.erase(obj)
	if obj["class"] == "staircase":
		var above := _owned_level(Vector2i(obj.x, obj.y), floor_number + 1)
		for landing: Dictionary in above.objects:
			if landing.get("upper", false) and landing.x == obj.x and landing.y == obj.y:
				above.objects.erase(landing)
				break
		reindex(above)
	if obj["class"] == "door":
		_set_wall(level.tiles, Vector2i(obj.x, obj.y), SIDES.find(obj.rotation), 0)
	reindex(level)


func move(from: Vector2i, to: Vector2i, rotation: int, floor_number: int = 1) -> bool:
	var source := _owned_level(from, floor_number)
	var destination := _owned_level(to, floor_number)
	if source.is_empty() or destination.is_empty() or not source.occupied.has(from):
		return false
	var obj: Dictionary = source.occupied[from]
	if obj["class"] == "bookshelf" and building_at(from) != building_at(to):
		for shelf in library.shelves(building_at(to)):
			for id: String in obj.get("books", []):
				if id in shelf.get("books", []):
					return false
	if obj.get("upper", false):
		return move(from, to, rotation, floor_number - 1)
	if obj.get("main", false):
		return false
	var old_objects: Array = source.objects.duplicate()
	var above := _owned_level(from, floor_number + 1) if obj["class"] == "staircase" else {}
	var old_upper: Array = above.objects.duplicate() if not above.is_empty() else []
	_detach(source, obj, floor_number)
	if not _fits_floors(obj["class"], to, rotation, floor_number):
		source.objects = old_objects
		reindex(source)
		if not above.is_empty():
			above.objects = old_upper
			reindex(above)
		return false
	obj.x = to.x
	obj.y = to.y
	obj.rotation = rotation
	_install(destination, obj, floor_number)
	revision += 1
	layout_changed.emit()
	return true


func sell(pos: Vector2i, floor_number: int = 1) -> bool:
	var level := _owned_level(pos, floor_number)
	if level.is_empty() or not level.occupied.has(pos):
		return false
	var obj: Dictionary = level.occupied[pos]
	if obj.get("upper", false):
		return sell(pos, floor_number - 1)
	if obj.get("main", false):
		return false
	var definition: Dictionary = Catalog.OBJECTS[obj["class"]]
	var age := current_day - float(obj.get("purchase_day", 0.0))
	var factor := lerpf(definition.maxSellPrice, definition.minSellPrice, minf(age / definition.timeUntilLowestSellPrice, 1.0))
	var refund := roundi((definition.cost - definition.baseCost) * factor + definition.baseCost)
	_detach(level, obj, floor_number)
	_pay(-refund)
	revision += 1
	layout_changed.emit()
	return true


func paint(id: int, pos: Vector2i, floor_number: int = 1) -> bool:
	var level := _owned_level(pos, floor_number)
	if level.is_empty() or id not in Catalog.FLOORS or not Catalog.FLOORS[id].purchasable:
		return false
	if level.tiles[pos].id == id or not _pay(Catalog.FLOORS[id].cost):
		return false
	level.tiles[pos].id = id
	revision += 1
	layout_changed.emit()
	return true


func wall(id: int, pos: Vector2i, rotation: int, floor_number: int = 1) -> bool:
	var level := _owned_level(pos, floor_number)
	if level.is_empty() or rotation not in SIDES:
		return false
	var side := SIDES.find(rotation)
	var neighbor: Vector2i = pos + STEPS[side]
	var previous: int = level.tiles[pos].walls[side]
	if previous == id or previous == DOOR:
		return false
	if id == 0:
		if not level.tiles.has(neighbor) or not Catalog.WALLS[previous].canSell:
			return false
		_pay(-roundi(Catalog.WALLS[previous].cost * 0.5))
	else:
		if id not in Catalog.WALLS or not Catalog.WALLS[id].purchasable:
			return false
		if not level.tiles.has(neighbor) and not Catalog.WALLS[id].encloses:
			return false
		if level.occupied.has(pos) and is_same(level.occupied[pos], level.occupied.get(neighbor)):
			return false
		if not _pay(Catalog.WALLS[id].cost):
			return false
	_set_wall(level.tiles, pos, side, id)
	reindex(level)
	revision += 1
	layout_changed.emit()
	return true
