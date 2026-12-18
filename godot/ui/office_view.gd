extends Control

const Session = preload("res://sim/session.gd")
const Catalog = preload("res://sim/office/catalog.gd")
const Atlas = preload("res://ui/office/atlas.gd")
const FloorVariants = preload("res://ui/office/floor_variants.gd")
const Avatar = preload("res://ui/office/avatar.gd")
const Preferences = preload("res://ui/preferences.gd")
const LibraryView = preload("res://ui/office/library_view.gd")
const TILE := 48.0
const SIDES := [1, 2, 4, 8]
const DIRECTIONS := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
const COMPUTER_OFFSETS := [Vector2(-4, 6), Vector2(-7, 2), Vector2(-10, 0), Vector2(-10, 2), Vector2(-10, 0), Vector2(-10, 0), Vector2(0, 3), Vector2(0, 2), Vector2(0, -2)]

var session: Session
var editing_map := false
var editing_roof := false
var rain := preload("res://ui/office/rain.gd").new()
var sunlight := Color.WHITE
var illumination := Color.WHITE
var last_frame := -1
var library_window: LibraryView
var shading := preload("res://ui/office/shading.gd").new()
var pedestrians := preload("res://ui/office/pedestrians.gd").new()
var light_grid: Dictionary[Vector2i, Color] = {}
var floor_number := 1
var focus_cell := Vector2.ZERO
var zoom := 1.0
var revision := -1
var cursor := Vector2i.ZERO
var panel := PanelContainer.new()
var choices := VBoxContainer.new()
var feedback := Label.new()
var category := ""
var selection: Variant
var side := 0
var dragging := false
var previous_positions: Dictionary = {}


func bind(value: Session) -> void:
	if session and session.campaign.effect_requested.is_connected(_campaign_effect):
		session.campaign.effect_requested.disconnect(_campaign_effect)
	session = value
	session.campaign.effect_requested.connect(_campaign_effect)
	rain.bind(self, session.office.weather)
	pedestrians.bind(session)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	floor_number = 1
	revision = -1
	focus_cell = Vector2(session.office.map_data.width, session.office.map_data.height) * 0.5
	if not panel.get_parent():
		_setup_panel()
	close_build()
	for building: Dictionary in session.office.buildings:
		if building.owned:
			_center_on(building)
			break
	queue_redraw()


func _center_on(building: Dictionary) -> void:
	var bounds := Rect2i()
	for pos: Vector2i in building.levels[0].tiles:
		if not bounds.has_area():
			bounds = Rect2i(pos, Vector2i.ONE)
		else:
			bounds = bounds.merge(Rect2i(pos, Vector2i.ONE))
	focus_cell = Vector2(bounds.get_center()) + Vector2.ONE * 0.5
	queue_redraw()


func _process(delta: float) -> void:
	if not session:
		return
	if shading.invalidate([session.office.get_instance_id(), session.office.revision, floor_number, Preferences.cast_shadows, Preferences.lightmap_size, Preferences.ao_samples]):
		queue_redraw()
	if not editing_map and pedestrians.advance(delta):
		queue_redraw()
	var weather := session.office.weather
	var clock := session.clock
	var lit := Color.WHITE if editing_map else weather.sunlight(clock.time)
	var frame := int(clock.time * 20)
	if not editing_map:
		rain.advance(0 if clock.paused else delta * clock.speed, size, zoom)
	if sunlight.to_rgba32() != lit.to_rgba32() or weather.intensity > 0 or not weather.puddles.is_empty() or (frame != last_frame and not session.staff.employees.is_empty()):
		sunlight = lit
		last_frame = frame
		queue_redraw()
	if revision != session.office.revision or previous_positions != session.staff.positions:
		revision = session.office.revision
		previous_positions = session.staff.positions.duplicate()
		queue_redraw()


func cell_at(local: Vector2) -> Vector2i:
	return Vector2i(((local - size * 0.5) / (TILE * zoom) + focus_cell).floor())


func screen_at(cell: Vector2) -> Vector2:
	return (cell - focus_cell) * TILE * zoom + size * 0.5


func _sprite(key: String, center: Vector2, angle := 0.0, scale_factor := Vector2.ONE, color := Color.WHITE) -> void:
	var region: Array = Atlas.REGIONS[key]
	var src: Rect2 = region[1]
	draw_set_transform(center.round(), angle, scale_factor * zoom)
	draw_texture_rect_region(region[0], Rect2(-src.size * 0.5, src.size), src, color * illumination)


func _tile(id: int, center: Vector2) -> void:
	if id == 0:
		return
	var spec: Dictionary = Catalog.FLOORS[id]
	var quad: String = spec.quad
	var angle := 0.0
	if FloorVariants.VARIANTS.has(id):
		var variants: Array = FloorVariants.VARIANTS[id]
		var roll := hash([cell_at(center), id, session.office.weather.rng.seed])
		if not variants[0].is_empty():
			quad = variants[0][roll % variants[0].size()]
		if not variants[1].is_empty():
			angle = deg_to_rad(variants[1][(roll >> 8) % variants[1].size()])
	var src: Rect2 = Atlas.REGIONS[quad][1]
	_sprite(quad, center, angle, Vector2.ONE * TILE / src.size)


func _walls(walls: Array, center: Vector2) -> void:
	for i in 4:
		if not walls[i]:
			continue
		var wall: Dictionary = Catalog.WALLS[walls[i]]
		var at: Vector2 = center + DIRECTIONS[i] * TILE * zoom * 0.5
		if i == 2 and wall.get("southernWall", "") != "":
			_sprite(wall.southernWall, at + Vector2.DOWN * 6 * zoom)
		else:
			_sprite(wall.quad, at, i * PI * 0.5)


func _object(item: Dictionary, pixel := false, tint := Color.WHITE) -> void:
	var id: String = item["class"]
	var spec: Dictionary = Catalog.OBJECTS[id]
	var facing := SIDES.find(item.rotation)
	var extent: Vector2i = spec.size
	if facing % 2:
		extent = Vector2i(extent.y, extent.x)
	var origin := Vector2(item.x, item.y)
	var at := screen_at(origin / TILE if pixel else origin + Vector2(extent) * 0.5)
	if not Rect2(Vector2.ZERO, size).grow(TILE * zoom * 4).has_point(at):
		return
	var angle := facing * PI * 0.5
	var direction: Vector2 = DIRECTIONS[facing]
	if id == "tree_decoration":
		_sprite("tree_trunk", at, angle, Vector2.ONE * 1.25)
	if id == "workplace":
		var level: int = item.get("progressionLevel", 1)
		_sprite("desk", at + direction * 20 * zoom, angle, Vector2.ONE, tint)
		_sprite("chair", at - direction * 10 * zoom, angle + PI, Vector2.ONE, tint)
		_sprite("computer_level_%d" % level, at + (direction * 24 - COMPUTER_OFFSETS[level - 1].rotated(angle)) * zoom, angle, Vector2.ONE, tint)
		return
	var offset := Vector2(sin(angle) * spec.get("xDirectionalOffset", 0), cos(angle) * spec.get("yDirectionalOffset", 0))
	var factor := Vector2(spec.get("scaleX", 1), spec.get("scaleY", 1))
	var key: String = "object_staircase_down" if item.get("upper", false) else spec.quad
	_sprite(key, at + offset * zoom, angle + deg_to_rad(spec.get("addRotation", 0)), factor, tint)


func _draw() -> void:
	if not session:
		return
	var data: Dictionary = session.office.map_data
	light_grid.clear()
	illumination = sunlight
	var first := cell_at(Vector2.ZERO) - Vector2i.ONE
	var last := cell_at(size) + Vector2i.ONE
	var visible_cells := Rect2i(first, last - first + Vector2i.ONE)
	for y in range(maxi(1, first.y), mini(data.height, last.y) + 1):
		for x in range(maxi(1, first.x), mini(data.width, last.x) + 1):
			var key := str(y * (int(data.width) + 1) + x)
			_tile(data.tiles.get(key, data.baseTileType), screen_at(Vector2(x + 0.5, y + 0.5)))
	for cell: Vector2i in session.office.weather.puddles:
		if visible_cells.has_point(cell):
			var puddle: Vector3 = session.office.weather.puddles[cell]
			var key := "water_puddle" if puddle.y == 1 else "water_puddle_%d" % int(puddle.y)
			_sprite(key, screen_at(cell), deg_to_rad(puddle.x), Vector2.ONE * 2, Color(1, 1, 1, puddle.z))
	for obj: Dictionary in data.decorationObjects:
		_object(obj)
	if not editing_map:
		pedestrians.draw(self)
		if Preferences.cast_shadows:
			for entry: Dictionary in session.office.buildings:
				shading.shadow(self, entry.levels[0].tiles, visible_cells, session.clock.time, zoom)
	for index in session.office.buildings.size():
		var building: Dictionary = session.office.buildings[index]
		var roof: bool = editing_roof or (not building.owned and not editing_map)
		illumination = sunlight
		var levels: Array = building.levels
		var level: Dictionary = levels[mini(floor_number, levels.size()) - 1]
		var tiles: Dictionary = level.tiles
		for cell: Vector2i in tiles:
			if visible_cells.has_point(cell):
				var tile: Dictionary = tiles[cell]
				if not roof:
					var light := 110.0 / 255 if panel.visible else minf(sunlight.v, 30.0 / 255)
					light = maxf(light, level.brightness.get(cell, 0.0))
					illumination = Color.WHITE if editing_map else Color(light, light, light)
					light_grid[cell] = illumination
					illumination = Color.WHITE
				_tile(tile.roof if roof else tile.id, screen_at(Vector2(cell) + Vector2.ONE * 0.5))
		if roof:
			for obj: Dictionary in building.roofObjects:
				_object(obj, true)
			continue
		if not editing_map:
			shading.lightmap(self, index, level, zoom, 110.0 / 255 if panel.visible else minf(sunlight.v, 30.0 / 255))
		for cell: Vector2i in tiles:
			if visible_cells.has_point(cell):
				illumination = light_grid[cell]
				_walls(tiles[cell].walls, screen_at(Vector2(cell) + Vector2.ONE * 0.5))
		for obj: Dictionary in level.objects:
			illumination = light_grid.get(Vector2i(obj.x, obj.y), sunlight)
			var tint := Color.WHITE if obj.get("valid", true) else Color(1, 0.4, 0.4)
			_object(obj, false, tint)
	illumination = sunlight
	for obj: Dictionary in data.decorationEntities:
		_object(obj, true)
	illumination = Color.WHITE
	Avatar.draw(self, session, floor_number)
	if not editing_map:
		rain.draw(self)
	draw_set_transform(Vector2.ZERO)
	if panel.visible and selection != null:
		var box := Rect2(screen_at(cursor), Vector2.ONE * TILE * zoom)
		draw_rect(box, Color(1, 1, 1, 0.35))
		if category == "Objects":
			var valid: bool = session.office.can_place(selection, cursor, SIDES[side], floor_number)
			_object({"class": selection, "x": cursor.x, "y": cursor.y, "rotation": SIDES[side]}, false, Color(1, 1, 1, 0.75) if valid else Color(1, 0.3, 0.3, 0.75))
		elif category in ["Walls", "Expand"]:
			var normal: Vector2 = DIRECTIONS[side] * TILE * zoom * 0.5
			var edge := box.get_center() + normal
			draw_line(edge - normal.orthogonal(), edge + normal.orthogonal(), Color.YELLOW, 4)

func outside(at: Vector2) -> bool:
	return not light_grid.has(cell_at(at))


func _button(parent: Control, title: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)


func _setup_panel() -> void:
	add_child(panel)
	panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_left = 12
	panel.offset_right = 284
	panel.offset_top = 64
	panel.offset_bottom = -64
	var box := VBoxContainer.new()
	panel.add_child(box)
	var tabs := GridContainer.new()
	tabs.columns = 3
	box.add_child(tabs)
	for tab: String in ["Objects", "Floors", "Walls", "Expand", "Move", "Sell", "Offices"]:
		_button(tabs, tr(tab), _choose.bind(tab))
	_button(tabs, tr("Close"), close_build)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(scroll)
	scroll.add_child(choices)
	choices.size_flags_horizontal = SIZE_EXPAND_FILL
	box.add_child(feedback)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func toggle_build() -> void:
	if panel.visible:
		close_build()
	else:
		panel.show()
		session.dispatch("studio.expansion.EVENTS.ENTER_EXPANSION_MODE")
		_choose("Objects")


func close_build() -> void:
	if panel.visible and panel.is_inside_tree() and category != "":
		session.dispatch("studio.expansion.EVENTS.LEAVE_EXPANSION_MODE")
	panel.hide()
	selection = null
	category = ""
	queue_redraw()


func _choose(tab: String, group: String = "") -> void:
	if group != "" or tab != "Objects":
		session.dispatch("studio.expansion.EVENTS.CONSTRUCTION_MODE_CHANGED", {"category": group, "tab": tab})
	category = tab
	selection = null
	for child in choices.get_children():
		choices.remove_child(child)
		child.queue_free()
	feedback.text = tr("Right click to rotate")
	if tab == "Offices":
		feedback.text = tr("Select an office")
		for index in session.office.buildings.size():
			var building: Dictionary = session.office.buildings[index]
			_button(choices, str(building.id), _center_on.bind(building))
			if not building.owned:
				_button(choices, tr("Buy") + " $%d" % building.cost, _purchase.bind(index, false))
			else:
				for level in building.levels.size():
					_button(choices, tr("Floor") + " %d" % (level + 1), _change_floor.bind(index, level + 1))
				_button(choices, tr("Add floor") + " $%d" % building.floorCost, _purchase.bind(index, true))
	elif tab in ["Sell", "Move"]:
		feedback.text = tr("Select an object")
	else:
		var options: Dictionary = Catalog.FLOORS
		if tab == "Objects":
			options = Catalog.OBJECTS
		elif tab == "Walls":
			options = Catalog.WALLS
		if tab == "Walls":
			_button(choices, tr("Remove wall"), _select.bind(0))
		var groups: Array[String] = []
		for id: Variant in options:
			var option: Dictionary = options[id]
			if not option.purchasable:
				continue
			if tab == "Objects" and group == "":
				if option.category not in groups:
					groups.append(option.category)
					_button(choices, tr(option.category.capitalize()), _choose.bind(tab, option.category))
			elif tab != "Objects" or option.category == group:
				_button(choices, "%s  $%d" % [tr(option.display), option.cost], _select.bind(id))


func _select(value: Variant) -> void:
	selection = value
	if category == "Objects" and selection is String:
		session.dispatch("studio.expansion.EVENTS.CLICKED_OBJECT_OPTION", {"objectClass": selection})
	if category == "Objects" and selection == "staircase":
		side -= side % 2
	queue_redraw()


func _change_floor(index: int, level: int) -> void:
	floor_number = level
	_center_on(session.office.buildings[index])


func _purchase(index: int, add_level: bool) -> void:
	if not session.campaign.config.get("building_purchases", true):
		feedback.text = tr("Purchase unavailable")
		return
	var success: bool = session.office.add_floor(index) if add_level else session.office.buy(index)
	if success:
		if add_level:
			session.dispatch("officeBuilding.EVENTS.FLOOR_PURCHASED", {"building": session.office.buildings[index].id})
		_change_floor(index, session.office.buildings[index].levels.size())
		_choose("Offices")
	else:
		feedback.text = tr("Purchase unavailable")


func _apply() -> void:
	var office = session.office
	var success := false
	if category == "Sell":
		success = office.sell(cursor, floor_number)
	elif category == "Move":
		if selection == null:
			_select(cursor)
			feedback.text = tr("Choose a destination")
			return
		success = office.move(selection, cursor, SIDES[side], floor_number)
		if success:
			_select(null)
	elif selection == null:
		return
	elif category == "Objects":
		success = office.place(selection, cursor, SIDES[side], floor_number)
	elif category == "Floors":
		success = office.paint(selection, cursor, floor_number)
	elif category == "Walls":
		success = office.wall(selection, cursor, SIDES[side], floor_number)
	elif category == "Expand":
		var index: int = office.building_at(cursor)
		success = index >= 0 and office.expand(index, SIDES[side], selection)
	if success and category != "Expand":
		var action: String = {"Objects": "PLACED_OBJECT", "Floors": "BOUGHT_TILE", "Walls": "BOUGHT_WALL", "Move": "FINISHED_MOVING_OBJECT", "Sell": "POST_REMOVED_OBJECT"}[category]
		if category == "Walls" and selection == 0:
			action = "REMOVED_WALL"
		session.dispatch("studio.expansion.EVENTS." + action, session.office.construction_counts())
		if category == "Objects":
			session.dispatch("studio.expansion.EVENTS.POST_PLACED_OBJECT")
	feedback.text = "" if success else tr("Cannot build here")
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not session:
		return
	if event is InputEventMouseMotion:
		if dragging:
			focus_cell -= event.relative / (TILE * zoom)
			queue_redraw()
		elif panel.visible and cursor != cell_at(event.position):
			cursor = cell_at(event.position)
			queue_redraw()
	elif event is InputEventMouseButton:
		cursor = cell_at(event.position)
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			dragging = event.pressed
		elif event.pressed:
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				if editing_map and not event.ctrl_pressed:
					return
				var previous := zoom
				zoom = clampf(zoom * (1.25 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8), 0.25, 3.0)
				focus_cell += (event.position - size * 0.5) * (1.0 / previous - 1.0 / zoom) / TILE
				queue_redraw()
			elif not editing_map and event.button_index == MOUSE_BUTTON_LEFT:
				if panel.visible:
					_apply()
				else:
					var index: int = session.office.building_at(cursor)
					if index >= 0 and session.office.buildings[index].owned:
						_open_shelf(session.office.buildings[index])
					elif index >= 0:
						panel.show()
						_choose("Offices")
			elif event.button_index == MOUSE_BUTTON_RIGHT and panel.visible:
				side = (side + (2 if category == "Objects" and selection == "staircase" else 1)) % 4
				queue_redraw()


func _get_tooltip(at_position: Vector2) -> String:
	if not session or editing_map:
		return ""
	var cell := cell_at(at_position)
	var index: int = session.office.building_at(cell)
	if index < 0:
		return ""
	var building: Dictionary = session.office.buildings[index]
	if not building.owned:
		return "%s   $%d" % [building.id, building.cost]
	var levels: Array = building.levels
	for obj: Dictionary in levels[mini(floor_number, levels.size()) - 1].objects:
		var spec: Dictionary = Catalog.OBJECTS[obj["class"]]
		var extent: Vector2i = spec.size
		if obj.rotation in [2, 8]:
			extent = Vector2i(extent.y, extent.x)
		if Rect2i(Vector2i(obj.x, obj.y), extent).has_point(cell):
			var lines := PackedStringArray([tr(spec.display)])
			for issue: String in obj.get("issues", []):
				lines.append(tr(issue))
			return "\n".join(lines)
	return ""



func _campaign_effect(effect: Dictionary) -> void:
	if effect.has("moveCameraToBuilding"):
		for building in session.office.buildings:
			if building.id == effect.moveCameraToBuilding:
				_center_on(building)
				session.dispatch.call_deferred("camera.EVENTS.APPROACH_FINISHED")
				return

func library_open() -> bool:
	return is_instance_valid(library_window) and library_window.visible


func _open_shelf(building: Dictionary) -> void:
	if floor_number > building.levels.size() or library_open():
		return
	for item: Dictionary in building.levels[floor_number - 1].objects:
		if item["class"] != "bookshelf":
			continue
		var extent: Vector2i = Catalog.OBJECTS.bookshelf.size
		if item.rotation in [2, 8]:
			extent = Vector2i(extent.y, extent.x)
		if Rect2i(Vector2i(item.x, item.y), extent).has_point(cursor):
			library_window = LibraryView.new()
			add_child(library_window)
			library_window.open(session, item)
			return

