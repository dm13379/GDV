extends RefCounted

const Catalog = preload("res://sim/office/catalog.gd")
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const EDGES: Array[Vector2i] = [Vector2i.DOWN, Vector2i(1, -1), Vector2i.RIGHT, Vector2i.ONE]


class FloorGraph extends AStar2D:
	var penalties: Array[float] = []

	func _compute_cost(from_id: int, to_id: int) -> float:
		return get_point_position(from_id).distance_to(get_point_position(to_id)) + penalties[to_id]

	func _estimate_cost(from_id: int, to_id: int) -> float:
		var delta := (get_point_position(to_id) - get_point_position(from_id)).abs()
		return delta.x + delta.y


static func find_path(level: Dictionary, start: Vector2i, end: Vector2i) -> Array[Vector2i]:
	var graph := FloorGraph.new()
	var indices: Dictionary[Vector2i, int] = {}
	var tiles: Dictionary = level.tiles
	for pos: Vector2i in tiles:
		var floor_id: int = tiles[pos].id
		if floor_id == 0:
			continue
		var floor_data: Dictionary = Catalog.FLOORS[floor_id]
		if pos != start:
			if not floor_data.pedestrianTile or (pos != end and level.blocked.has(pos)):
				continue
		var index := indices.size()
		indices[pos] = index
		graph.add_point(index, Vector2(pos))
		graph.penalties.append(floor_data.pathScore)
	if not indices.has(start) or not indices.has(end):
		return []
	for pos: Vector2i in indices:
		for delta in EDGES:
			var neighbor := pos + delta
			if indices.has(neighbor) and _open(tiles[pos].walls, tiles[neighbor].walls, delta):
				graph.connect_points(indices[pos], indices[neighbor])
	var path: Array[Vector2i] = []
	for point in graph.get_point_path(indices[start], indices[end]):
		path.append(Vector2i(point))
	return path


static func _open(origin: Array, target: Array, delta: Vector2i) -> bool:
	# 对角移动同时检查两条出边和两条入边。
	for side in SIDES.size():
		var direction := SIDES[side]
		if direction.x * delta.x + direction.y * delta.y <= 0:
			continue
		var outgoing: int = origin[side]
		var incoming: int = target[(side + 2) % 4]
		if outgoing != 0 and not Catalog.WALLS[outgoing].can_pass:
			return false
		if incoming != 0 and not Catalog.WALLS[incoming].can_pass:
			return false
	return true
