extends "res://sim/office/building.gd"

const Navigation = preload("res://sim/office/navigation.gd")
const MAPS := {
	"story_mode": preload("res://sim/office/maps/story_mode.gd"),
	"back_in_the_game": preload("res://sim/office/maps/back_in_the_game.gd"),
	"pay_denbts": preload("res://sim/office/maps/pay_denbts.gd"),
	"ravioli_and_pepperoni": preload("res://sim/office/maps/ravioli_and_pepperoni.gd"),
	"console_domination": preload("res://sim/office/maps/console_domination.gd"),
	"tutorial": preload("res://sim/office/maps/tutorial.gd")
}
const CHAIR_OFFSET := {1: Vector2i.DOWN, 2: Vector2i.ZERO, 4: Vector2i.ZERO, 8: Vector2i.RIGHT}
const TUTORIAL_ROTATION := {"UP": 1, "RIGHT": 2, "DOWN": 4, "LEFT": 8}

var map_data: Dictionary
var weather := preload("res://sim/office/weather.gd").new()
var _map_id: String
var _seat_revision := -1
var _seats: Array[Vector3i] = []
var _levels: Array[int] = []
var _desk_offices: Array[int] = []


func reset(mode: String, ledger: Finance, initial_objects: Array = []) -> void:
	finance = ledger
	library.owned.clear()
	var map_id := "story_mode" if mode == "freeplay" else mode
	_load_prefabs(MAPS[map_id].DATA)
	_map_id = map_id
	for item: Dictionary in initial_objects:
		var pos := Vector2i(item.pos[0], item.pos[1])
		var level := _owned_level(pos, 1)
		level.objects.append({
			"class": item["class"], "x": pos.x, "y": pos.y,
			"rotation": TUTORIAL_ROTATION[item.rotation], "purchase_day": current_day
		})
		reindex(level)
	layout_changed.emit()


func load_map(data: Dictionary) -> void:
	_load_prefabs(data)
	layout_changed.emit()


func _load_prefabs(data: Dictionary) -> void:
	_map_id = ""
	map_data = data
	buildings.clear()
	for prefab: Dictionary in data.prefabs:
		var building := prefab.duplicate()
		building.owned = prefab.playerOwned
		building.expandable = prefab.expandable.duplicate()
		var tiles: Dictionary[Vector2i, Dictionary] = {}
		for tile: Dictionary in prefab.tiles:
			if tile.id != 0:
				tiles[Vector2i(tile.x, tile.y)] = tile.duplicate(true)
		var level := {"tiles": tiles, "objects": prefab.objects.duplicate(true)}
		building.levels = [level]
		reindex(level)
		buildings.append(building)
	weather.set_region(buildings, Vector2i(data.width, data.height))
	library.bind(buildings, finance)
	revision += 1


func entrance(building_index: int = -1) -> Vector2i:
	for index in buildings.size():
		var building := buildings[index]
		if not building.owned or (building_index >= 0 and index != building_index):
			continue
		for item: Dictionary in building.levels[0].objects:
			if item.get("main", false):
				return Vector2i(item.x, item.y)
	return Vector2i(-1, -1)


func _index_desks() -> void:
	if _seat_revision == revision:
		return
	_seat_revision = revision
	_seats.clear()
	_levels.clear()
	_desk_offices.clear()
	for index in buildings.size():
		var building := buildings[index]
		if not building.owned:
			continue
		for floor_index in building.levels.size():
			for item: Dictionary in building.levels[floor_index].objects:
				if item["class"] == "workplace" and item.valid:
					var pos: Vector2i = Vector2i(item.x, item.y) + CHAIR_OFFSET[item.rotation]
					_seats.append(Vector3i(pos.x, pos.y, floor_index + 1))
					_levels.append(item.get("progressionLevel", 1))
					_desk_offices.append(index)


func desk_positions() -> Array[Vector3i]:
	_index_desks()
	return _seats.duplicate()


func desk_levels() -> Array[int]:
	_index_desks()
	return _levels.duplicate()


func desk_offices() -> Array[int]:
	_index_desks()
	return _desk_offices.duplicate()


func workstations(floor_number: int = 1) -> Array[Vector2i]:
	var seats: Array[Vector2i] = []
	for seat in desk_positions():
		if seat.z == floor_number:
			seats.append(Vector2i(seat.x, seat.y))
	return seats


func room_size(desk: int, employees: Dictionary) -> int:
	var seats := desk_positions()
	if desk < 0 or desk >= seats.size():
		return 0
	var seat := seats[desk]
	var pos := Vector2i(seat.x, seat.y)
	var level := _owned_level(pos, seat.z)
	var room: int = level.occupied[pos].room
	if room < 0:
		return 0
	var count := 0
	for employee: Variant in employees.values():
		if employee.desk < 0 or employee.desk >= seats.size():
			continue
		var other := seats[employee.desk]
		var other_pos := Vector2i(other.x, other.y)
		if other.z == seat.z and level.occupied.has(other_pos) and level.occupied[other_pos].room == room:
			count += 1
	return count


func find_path(start: Vector2i, end: Vector2i, floor_number: int = 1) -> Array[Vector2i]:
	var level := _owned_level(start, floor_number)
	if level.is_empty() or not level.tiles.has(end):
		return []
	return Navigation.find_path(level, start, end)


func find_route(start: Vector3i, end: Vector3i) -> Array[Vector3i]:
	var route: Array[Vector3i] = []
	var pos := Vector2i(start.x, start.y)
	var floor_number := start.z
	var step := signi(end.z - start.z)
	while true:
		var level := _owned_level(pos, floor_number)
		if level.is_empty():
			return []
		var target := Vector2i(end.x, end.y)
		var exit_pos := target
		var transition := target
		if floor_number != end.z:
			var stairs: Dictionary = {}
			for item: Dictionary in level.objects:
				if item["class"] == "staircase" and item.get("upper", false) == (step < 0):
					stairs = item
					break
			if stairs.is_empty():
				return []
			var direction: Vector2i = STEPS[SIDES.find(stairs.rotation)]
			var center := Vector2i(stairs.x, stairs.y) + direction.abs()
			var lower := center - 2 * direction
			var upper := center + direction
			target = lower if step > 0 else upper
			transition = center - direction
			exit_pos = upper if step > 0 else lower
		var segment := Navigation.find_path(level, pos, target)
		if segment.is_empty():
			return []
		for cell in segment:
			route.append(Vector3i(cell.x, cell.y, floor_number))
		if floor_number == end.z:
			break
		route.append(Vector3i(transition.x, transition.y, mini(floor_number, floor_number + step)))
		floor_number += step
		pos = exit_pos
	return route


func server_capacity() -> int:
	return Rooms.server_capacity(buildings)


func drive_bonus(employees: int) -> float:
	return Rooms.drive_bonus(buildings, employees)


func drive_effects(desks: Array[int]) -> Dictionary:
	return preload("res://sim/office/drive.gd").effects(buildings, desks)


func amenities() -> Dictionary:
	return Rooms.amenities(buildings)


func construction_counts() -> Dictionary:
	var rooms := {"OFFICE": 0, "TOILET": 0}
	var objects: Dictionary[String, int] = {}
	var workplaces := 0
	for building in buildings:
		if not building.owned:
			continue
		for level: Dictionary in building.levels:
			var counted := {}
			for item: Dictionary in level.objects:
				if item.get("upper", false):
					continue
				var id: String = item["class"]
				objects[id] = objects.get(id, 0) + 1
				if not item.valid or not item.get("contributes", false):
					continue
				if id == "workplace":
					workplaces += 1
				if id in ["workplace", "toilet"] and not counted.has(item.room):
					var kind := "OFFICE" if id == "workplace" else "TOILET"
					rooms[kind] += 1
					counted[item.room] = true
	return {"rooms": rooms, "workplaces": workplaces, "objects": objects}


static func _add_costs(target: Dictionary, costs: Dictionary) -> void:
	for category: String in costs:
		target[category] = target.get(category, 0) + costs[category]


func monthly_costs(employees: Dictionary = {}) -> Dictionary:
	var counts: Dictionary[String, int] = {}
	var assigned: Dictionary[Vector3i, bool] = {}
	var desks := desk_positions()
	for employee: Variant in employees.values():
		if employee.desk >= 0 and employee.desk < desks.size():
			assigned[desks[employee.desk]] = true
	for building in buildings:
		if not building.owned:
			continue
		for level: Dictionary in building.levels:
			for item: Dictionary in level.objects:
				var id: String = item["class"]
				counts[id] = counts.get(id, 0) + 1

	var totals := {}
	for building in buildings:
		if not building.owned:
			continue
		var people := 0
		for seat in assigned:
			if building.levels[0].tiles.has(Vector2i(seat.x, seat.y)):
				people += 1
		for floor_index in building.levels.size():
			var level: Dictionary = building.levels[floor_index]
			var costs := {}
			for tile: Dictionary in level.tiles.values():
				_add_costs(costs, Catalog.FLOORS[tile.id].monthly)
			for item: Dictionary in level.objects:
				var id: String = item["class"]
				var definition := Catalog.OBJECTS[id]
				var active := true
				if id == "workplace":
					var seat: Vector2i = Vector2i(item.x, item.y) + CHAIR_OFFSET[item.rotation]
					active = assigned.has(Vector3i(seat.x, seat.y, floor_index + 1))
				_add_costs(costs, definition.active if active else definition.inactive)
				for rule: Dictionary in definition.rules:
					if people == 0 and rule.get("disableWithNoEmployees", false):
						continue
					var amount: float = rule.cost
					if rule.get("divideByObjectCount", false):
						amount /= counts[id]
					if rule.get("multiplyByEmployeeCount", false):
						amount *= people
					costs[rule.type] = costs.get(rule.type, 0) + amount
			costs.communal = costs.get("communal", 0) + 30 * people if people > 0 else 0
			# The original rounds each expense category per floor, before summing offices.
			for category: String in costs:
				totals[category] = totals.get(category, 0) + roundi(costs[category])
	return totals


func snapshot() -> Dictionary:
	var owned: Dictionary[int, Dictionary] = {}
	for index in buildings.size():
		var building := buildings[index]
		if not building.owned:
			continue
		var levels: Array[Dictionary] = []
		for level: Dictionary in building.levels:
			levels.append({"tiles": level.tiles.duplicate(true), "objects": level.objects.duplicate(true)})
		owned[index] = {"levels": levels, "expandable": building.expandable.duplicate()}
	var state := {"map_id": _map_id, "owned": owned, "day": current_day, "weather": weather.snapshot()}
	state.owned_books = library.owned.duplicate(true)
	if _map_id.is_empty():
		state.map_data = map_data.duplicate(true)
	return state


func restore(data: Dictionary) -> void:
	current_day = data.day
	library.owned.assign(data.owned_books)
	_load_prefabs(data.map_data.duplicate(true) if data.map_id == "" else MAPS[data.map_id].DATA)
	weather.restore(data.weather)
	_map_id = data.map_id
	for index: int in data.owned:
		var building := buildings[index]
		building.owned = true
		building.expandable = data.owned[index].expandable.duplicate()
		building.levels = data.owned[index].levels.duplicate(true)
		for level: Dictionary in building.levels:
			reindex(level)
	layout_changed.emit()
