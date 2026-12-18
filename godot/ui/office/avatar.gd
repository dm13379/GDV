extends RefCounted

const Session = preload("res://sim/session.gd")
const Data = preload("res://ui/office/avatar_data.gd")


static func _colors(name: String, id: int) -> Dictionary:
	# Presentation randomness must not consume the studio simulation's random stream.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([name, id])
	var palette: Array = Data.PALETTES[rng.randi_range(0, Data.PALETTES.size() - 1)]
	var hair: Array = palette[1]
	var result := {"skinColor": palette[0], "hairColor": hair[rng.randi_range(0, hair.size() - 1)]}
	for slot: String in Data.CLOTHES:
		var options: Array = Data.CLOTHES[slot]
		result[slot] = options[rng.randi_range(0, options.size() - 1)]
	return result


static func draw(view: Control, session: Session, floor_number: int) -> void:
	var staff := session.staff
	var desks: Array[Vector3i] = session.office.desk_positions()
	var workplaces := {}
	for building: Dictionary in session.office.buildings:
		if not building.owned or building.levels.size() < floor_number:
			continue
		for item: Dictionary in building.levels[floor_number - 1].objects:
			if item["class"] == "workplace" and item.valid:
				var chair: Vector2i = Vector2i(item.x, item.y) + session.office.CHAIR_OFFSET[item.rotation]
				workplaces[chair] = item
	for id: int in staff.positions:
		if staff.absent.has(id):
			continue
		var person := staff.employees[id]
		var point: Vector2 = staff.positions[id]
		var assigned := person.desk >= 0 and person.desk < desks.size()
		var floor_id := desks[person.desk].z if assigned else 1
		if floor_id != floor_number:
			continue
		var pose := "stand"
		var angle := 0.0
		var progress := 0.0
		var center: Vector2 = view.call("screen_at", point + Vector2.ONE * 0.5)
		var zoom: float = view.get("zoom")
		if staff.paths.has(id):
			pose = "walk"
			var next := Vector2(staff.paths[id].front())
			angle = Vector2.UP.angle_to(next - point)
			# One walk cycle spans 96 / 1.5 pixels at the original 48 pixels per cell.
			progress = fposmod((point.x + point.y) * 0.75, 1.0)
		elif assigned and workplaces.has(Vector2i(point)):
			var desk: Dictionary = workplaces[Vector2i(point)]
			angle = [1, 2, 4, 8].find(desk.rotation) * PI * 0.5
			center = view.call("screen_at", Vector2(desk.x, desk.y) + Vector2.ONE)
			center += Vector2.DOWN.rotated(angle) * 10 * zoom
			pose = "sit_idle"
			if staff.training.has(id) or not session.development.active.is_empty():
				pose = "work"
				var tick := floori(session.clock.time * 0.65 * Data.POSES.work[0][1].size())
				progress = float(hash([id, tick])) / 4294967296.0
		if person.female:
			pose += "_f"
		var colors := _colors(person.full_name, id)
		for layer: Array in Data.POSES[pose]:
			var frames: Array = layer[1]
			var frame: Array = frames[floori(progress * frames.size())]
			var offset := Vector2(frame[3], frame[4]) - Vector2(frame[1], frame[2]).rotated(angle)
			view.call("_sprite", frame[0], center + offset * zoom, angle, Vector2.ONE, colors[layer[0]])
