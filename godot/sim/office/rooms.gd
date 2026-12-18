extends RefCounted

const Catalog = preload("res://sim/office/catalog.gd")
const Lighting = preload("res://sim/office/lighting.gd")
const Drive = preload("res://sim/office/drive.gd")
const DIRECTIONS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const ROTATIONS := [1, 2, 4, 8]
const CAPACITY := [200000, 220000, 250000, 300000, 370000, 430000, 500000, 600000, 750000]

enum { OFFICE = 1, KITCHEN = 2, TOILET = 4, CONFERENCE = 8, SERVER = 16 }
const TYPES := {
	"workplace": OFFICE, "ac_unit": OFFICE, "tv_and_consoles": OFFICE,
	"beanbag": OFFICE, "plant_flower": OFFICE, "sofa": OFFICE,
	"table_tennis": OFFICE, "table_football": OFFICE,
	"staircase": OFFICE | KITCHEN, "water_dispenser": OFFICE | KITCHEN,
	"snack_vending_machine": OFFICE | KITCHEN, "gumball_machine": OFFICE | KITCHEN,
	"bookshelf": CONFERENCE | OFFICE, "whiteboard": CONFERENCE | OFFICE,
	"fridge": KITCHEN, "stove": KITCHEN, "microwave": KITCHEN,
	"kitchen_sink": KITCHEN, "coffee_machine": KITCHEN,
	"toilet": TOILET, "server_rack": SERVER, "conference_table": CONFERENCE,
}
const EXCLUSIONS := {
	"toilet": OFFICE | KITCHEN, "server_rack": OFFICE | KITCHEN | TOILET | CONFERENCE,
	"stove": OFFICE | TOILET, "fridge": OFFICE | TOILET, "microwave": OFFICE | TOILET,
	"coffee_machine": OFFICE | TOILET, "gumball_machine": OFFICE | TOILET,
	"barbell_bench": TOILET, "squat_rack": TOILET,
}
const REQUIRED := {
	"toilet": ["sink", "toilet_paper"], "stove": ["kitchen_sink"], "fridge": ["kitchen_sink"]
}

static func _pos(obj: Dictionary) -> Vector2i:
	return Vector2i(obj.x, obj.y)

static func _side(obj: Dictionary) -> int:
	return ROTATIONS.find(obj.rotation)

static func _wall(tiles: Dictionary, pos: Vector2i, side: int) -> int:
	return tiles[pos].walls[side] if tiles.has(pos) else 0

static func update(level: Dictionary) -> void:
	var tiles: Dictionary = level.tiles
	var doors: Dictionary[Vector2i, int] = {}
	for obj: Dictionary in level.objects:
		if obj["class"] == "door":
			var pos := _pos(obj)
			var side := _side(obj)
			var other: Vector2i = pos + DIRECTIONS[side]
			doors[pos] = doors.get(pos, 0) | (1 << side)
			doors[other] = doors.get(other, 0) | (1 << ((side + 2) % 4))

	var regions: Dictionary[Vector2i, int] = {}
	var rooms: Array[Dictionary] = []
	for start: Vector2i in tiles:
		if regions.has(start):
			continue
		var number := rooms.size()
		var room := {"windows": false, "entries": 0, "objects": []}
		rooms.append(room)
		var stack: Array[Vector2i] = [start]
		regions[start] = number
		while not stack.is_empty():
			var here: Vector2i = stack.pop_back()
			for side in 4:
				var next: Vector2i = here + DIRECTIONS[side]
				var wall := _wall(tiles, here, side)
				var opposite := _wall(tiles, next, (side + 2) % 4)
				if wall == 3 or opposite == 3:
					room.windows = true
				if wall or opposite or (doors.get(here, 0) & (1 << side)):
					continue
				if tiles.has(next) and not regions.has(next):
					regions[next] = number
					stack.append(next)

	for obj: Dictionary in level.objects:
		var pos := _pos(obj)
		obj.room = regions.get(pos, -1)
		obj.issues = [] as Array[String]
		obj.contributes = false
		if obj.room >= 0:
			rooms[obj.room].objects.append(obj)
		else:
			obj.issues.append("Outside the room")
		if obj["class"] == "door":
			var next: Vector2i = pos + DIRECTIONS[_side(obj)]
			var adjacent: int = regions.get(next, -1)
			if adjacent != obj.room:
				if obj.room >= 0:
					rooms[obj.room].entries += 1
				if adjacent >= 0:
					rooms[adjacent].entries += 1

	Lighting.update(level)
	var reach := _reachable_tiles(level)
	for obj: Dictionary in level.objects:
		obj.reachable = _can_reach(obj, reach)
		obj.entrance_valid = _entrance_clear(level, obj)
		if not obj.reachable:
			obj.issues.append("Unreachable")
		if not obj.lit:
			obj.issues.append("Not enough light")
		if not obj.entrance_valid:
			obj.issues.append("Blocked entrance")
		obj.valid = obj.issues.is_empty()
	for room in rooms:
		for obj: Dictionary in room.objects:
			_validate(level, room, obj)
			obj.valid = obj.issues.is_empty()
			obj.contributes = obj.valid and TYPES.has(obj["class"])

static func _reachable_tiles(level: Dictionary) -> Dictionary[Vector2i, bool]:
	var reached: Dictionary[Vector2i, bool] = {}
	var stack: Array[Vector2i] = []
	for obj: Dictionary in level.objects:
		if obj.get("main", false):
			stack.append(_pos(obj))
		elif obj.get("upper", false):
			stack.append(_pos(obj) + (Vector2i.DOWN * 2 if obj.rotation == 4 else Vector2i.ZERO))
	while not stack.is_empty():
		var point: Vector2i = stack.pop_back()
		reached[point] = true
		for side in 4:
			var neighbor: Vector2i = point + DIRECTIONS[side]
			if reached.has(neighbor) or not level.tiles.has(neighbor):
				continue
			var wall := _wall(level.tiles, point, side)
			if wall and not Catalog.WALLS[wall].can_pass:
				continue
			# Occupants of a blocked tile are accessible, but movement stops there.
			reached[neighbor] = true
			var object: Dictionary = level.occupied.get(neighbor, {})
			if not level.blocked.has(neighbor) or object.get("class") in ["chair", "ac_unit"]:
				stack.append(neighbor)
	return reached

static func _can_reach(obj: Dictionary, reached: Dictionary[Vector2i, bool]) -> bool:
	var kind: String = obj["class"]
	if kind in ["light_source", "ac_unit"]:
		return true
	var origin := _pos(obj)
	var side := _side(obj)
	if kind == "workplace":
		var seat: Vector2i = [Vector2i.DOWN, Vector2i.ZERO, Vector2i.ZERO, Vector2i.RIGHT][side]
		return reached.has(origin + seat)
	var spec: Dictionary = Catalog.OBJECTS.get(kind, {})
	var size: Vector2i = spec.get("size", Vector2i.ONE)
	if side % 2:
		size = Vector2i(size.y, size.x)
	for x in size.x:
		for y in size.y:
			if reached.has(origin + Vector2i(x, y)):
				return true
	return false

static func _entrance_clear(level: Dictionary, obj: Dictionary) -> bool:
	var spec: Dictionary = Catalog.OBJECTS.get(obj["class"], {})
	if not spec.get("entrance", false):
		return true
	var size: Vector2i = spec["size"]
	var side := _side(obj)
	var offset: Vector2i = [Vector2i(0, size.y), Vector2i.LEFT, Vector2i.UP, Vector2i(size.y, 0)][side]
	var along := Vector2i.RIGHT if side % 2 == 0 else Vector2i.DOWN
	for i in size.x:
		var point := _pos(obj) + offset + i * along
		if not level.tiles.has(point) or level.blocked.has(point):
			return false
		var wall := _wall(level.tiles, point, side)
		if wall and not Catalog.WALLS[wall].can_pass:
			return false
	return true

static func _validate(level: Dictionary, room: Dictionary, obj: Dictionary) -> void:
	var kind: String = obj["class"]
	var excluded: int = EXCLUSIONS.get(kind, 0)
	if excluded:
		for other: Dictionary in room.objects:
			var role: int = TYPES.get(other["class"], 0)
			# A shared facility conflicts only when every one of its roles is excluded.
			if role != 0 and (role & excluded) == role:
				obj.issues.append("Incompatible with " + other["class"])
	for requirement: String in REQUIRED.get(kind, []):
		var found := false
		for other: Dictionary in room.objects:
			if other["class"] == requirement and other.valid:
				found = true
				break
		if not found:
			obj.issues.append("Missing " + requirement)
	match kind:
		"toilet":
			if room.entries > 1:
				obj.issues.append("Too many entrances")
			if room.windows:
				obj.issues.append("Windows in restroom")
		"conference_table":
			_check_conference(level, room, obj)
		"tv_and_consoles":
			if not _facing_sofa(level, obj):
				obj.issues.append("Missing facing sofa")

static func _check_conference(level: Dictionary, room: Dictionary, obj: Dictionary) -> void:
	var size: Vector2i = Catalog.OBJECTS["conference_table"]["size"]
	if _side(obj) % 2:
		size = Vector2i(size.y, size.x)
	var table := Rect2i(_pos(obj), size)
	var area := table.grow(1)
	var chairs := 0
	for other: Dictionary in room.objects:
		if other["class"] == "chair" and table.has_point(_pos(other) + DIRECTIONS[_side(other)]):
			chairs += 1
	if chairs < 3:
		obj.issues.append("Missing chairs: %d" % (3 - chairs))
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var pos := Vector2i(x, y)
			if not level.tiles.has(pos) or level.tiles[pos].walls.max() != 0:
				obj.issues.append("Insufficient space around table")
				return

static func _facing_sofa(level: Dictionary, obj: Dictionary) -> bool:
	var facing := (_side(obj) + 2) % 4
	var along := Vector2i.RIGHT if facing % 2 == 0 else Vector2i.DOWN
	var size: Vector2i = Catalog.OBJECTS["tv_and_consoles"]["size"]
	for distance in range(1, 5):
		var seats := 0
		for offset in size.x:
			var pos: Vector2i = _pos(obj) + DIRECTIONS[facing] * distance + along * offset
			if _wall(level.tiles, pos, _side(obj)):
				break
			var seat: Dictionary = level.occupied.get(pos, {})
			if seat.get("class") == "sofa" and seat.valid and _side(seat) == facing:
				seats += 1
				if seats >= 2:
					return true
	return false

static func server_capacity(buildings: Array[Dictionary]) -> int:
	var total := 0
	for building in buildings:
		if building.owned:
			for level: Dictionary in building.levels:
				for obj: Dictionary in level.objects:
					if obj["class"] == "server_rack" and obj.valid:
						total += CAPACITY[obj.get("progressionLevel", 1) - 1]
	return total

static func amenities(buildings: Array[Dictionary]) -> Dictionary:
	var counts: Dictionary[String, int] = {}
	for building in buildings:
		if building.owned:
			for level: Dictionary in building.levels:
				for obj: Dictionary in level.objects:
					if obj.valid:
						var kind: String = obj["class"]
						counts[kind] = counts.get(kind, 0) + 1
	return counts

static func drive_bonus(buildings: Array[Dictionary], employees: int) -> float:
	return Drive.bonus(buildings, employees)
