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


func reset(mode: String, ledger: Finance, initial_objects: Array = []) -> void:
	finance = ledger
	current_day = 0.0
	var map_id := "story_mode" if mode == "freeplay" else mode
	load_map(MAPS[map_id].DATA)
	_map_id = map_id
	for item: Dictionary in initial_objects:
		var pos := Vector2i(item.pos[0], item.pos[1])
		var level := _owned_level(pos, 1)
		level.objects.append({
			"class": item["class"], "x": pos.x, "y": pos.y,
			"rotation": TUTORIAL_ROTATION[item.rotation], "purchase_day": current_day
		})
		reindex(level)


func load_map(data: Dictionary) -> void:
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


func workstations(floor_number: int = 1) -> Array[Vector2i]:
	var seats: Array[Vector2i] = []
	for building in buildings:
		if not building.owned or building.levels.size() < floor_number:
			continue
		for item: Dictionary in building.levels[floor_number - 1].objects:
			if item["class"] == "workplace" and item.valid:
				seats.append(Vector2i(item.x, item.y) + CHAIR_OFFSET[item.rotation])
	return seats


func find_path(start: Vector2i, end: Vector2i, floor_number: int = 1) -> Array[Vector2i]:
	var level := _owned_level(start, floor_number)
	if level.is_empty() or not level.tiles.has(end):
		return []
	return Navigation.find_path(level, start, end)


func server_capacity() -> int:
	return Rooms.server_capacity(buildings)


func drive_bonus(employees: int) -> float:
	return Rooms.drive_bonus(buildings, employees)


func drive_effects(desks: Array[int]) -> Dictionary:
	return preload("res://sim/office/drive.gd").effects(buildings, desks)


func amenities() -> Dictionary:
	return Rooms.amenities(buildings)


static func _add_costs(target: Dictionary, costs: Dictionary) -> void:
	for category: String in costs:
		target[category] = target.get(category, 0) + costs[category]


func monthly_costs(employees: Dictionary = {}) -> Dictionary:
	var counts: Dictionary[String, int] = {}
	var assigned: Dictionary[Vector2i, bool] = {}
	var desks := workstations()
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
			if building.levels[0].tiles.has(seat):
				people += 1
		for level: Dictionary in building.levels:
			var costs := {}
			for tile: Dictionary in level.tiles.values():
				_add_costs(costs, Catalog.FLOORS[tile.id].monthly)
			for item: Dictionary in level.objects:
				var id: String = item["class"]
				var definition := Catalog.OBJECTS[id]
				var active := true
				if id == "workplace":
					var seat: Vector2i = Vector2i(item.x, item.y) + CHAIR_OFFSET[item.rotation]
					active = is_same(level, building.levels[0]) and assigned.has(seat)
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
	if _map_id.is_empty():
		state.map_data = map_data.duplicate(true)
	return state


func restore(data: Dictionary) -> void:
	current_day = data.day
	weather.restore(data.weather)
	load_map(data.map_data.duplicate(true) if data.map_id == "" else MAPS[data.map_id].DATA)
	_map_id = data.map_id
	for index: int in data.owned:
		var building := buildings[index]
		building.owned = true
		building.expandable = data.owned[index].expandable.duplicate()
		building.levels = data.owned[index].levels.duplicate(true)
		for level: Dictionary in building.levels:
			reindex(level)
