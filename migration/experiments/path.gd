extends RefCounted


func run() -> Dictionary:
	# All four tiles are walkable and have the same floor. The two upper
	# tiles face each other across a wall. The lower pair shares a doorway.
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, 2, 2)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
	grid.update()

	var graph := AStar2D.new()
	for id in range(4):
		graph.add_point(id, Vector2(id % 2, id >> 1))
	for a in range(4):
		for b in range(a + 1, 4):
			var start := graph.get_point_position(a)
			var end := graph.get_point_position(b)
			# pathfinder_thread.lua:118 checks both facing sides, including
			# the horizontal component of a diagonal step across this wall.
			if start.x != end.x and (start.y == 0 or end.y == 0):
				continue
			graph.connect_points(a, b)

	var through_door := graph.get_id_path(0, 1)
	var plain_grid := grid.get_id_path(Vector2i.ZERO, Vector2i.RIGHT)
	graph.disconnect_points(2, 3)
	var sealed := graph.get_id_path(0, 1)
	return {
		"layout": "2x2 equal floors, top seam blocked on both sides, bottom seam open then sealed",
		"grid_walkability_only_steps": plain_grid.size() - 1,
		"graph_steps_via_door": through_door.size() - 1,
		"graph_row_major_ids_via_door": Array(through_door),
		"graph_reachable_after_sealing": not sealed.is_empty(),
	}
