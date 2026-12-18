extends Control

signal closed
signal play_map(data: Dictionary)

const Session = preload("res://sim/session.gd")
const View = preload("res://ui/office_view.gd")
const Prefab = preload("res://ui/prefab.gd")
const MAPS = {
	"Tutorial": preload("res://sim/office/maps/tutorial.gd").DATA,
	"Story mode": preload("res://sim/office/maps/story_mode.gd").DATA,
	"Back in the game": preload("res://sim/office/maps/back_in_the_game.gd").DATA,
	"Console domination": preload("res://sim/office/maps/console_domination.gd").DATA,
	"Pay debts": preload("res://sim/office/maps/pay_denbts.gd").DATA,
	"Ravioli and pepperoni": preload("res://sim/office/maps/ravioli_and_pepperoni.gd").DATA,
}
const MAP_MODES = ["Floors", "Prefabs", "Moving floor tiles", "Decor objects", "Tilegrid objects"]
const OFFICE_MODES = ["Floors", "Walls", "Objects", "Roofs", "Roof objects"]
const DIRECTORY = "user://maps/"

var session := Session.new()
var view := View.new()
var data: Dictionary
var catalog: Dictionary = {}
var map_values: Array = [{}, {}, {}, {}, {}]
var office_values: Array = [{}, {}, {}, {}, {}]
var prefab_mode := false
var mode := OptionButton.new()
var tabs := HBoxContainer.new()
var brush := OptionButton.new()
var document := OptionButton.new()
var title := LineEdit.new()
var w := SpinBox.new()
var h := SpinBox.new()
var status := Label.new()
var tools := VBoxContainer.new()
var turn := 0
var selection := Rect2i()
var moving := false
var origin := Vector2i.ZERO
var last := Vector2i.ZERO
var painting := false
var dirty := false
var brush_size := Vector2i.ONE
var values: Array

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for source: Dictionary in MAPS.values():
		map_values[0][source.baseTileType] = true
		for id: int in source.tiles.values():
			map_values[0][id] = true
		for house: Dictionary in source.prefabs:
			catalog[house.id] = house
			for tile: Dictionary in house.tiles:
				office_values[0][tile.id] = true
				if tile.has("roof"):
					office_values[3][tile.roof] = true
				for wall: Variant in tile.get("walls", []):
					if wall is int and wall > 0:
						office_values[1][wall] = true
			for obj: Dictionary in house.get("objects",[]):
				office_values[2][obj["class"]] = true
			for obj: Dictionary in house.get("roofObjects",[]):
				office_values[4][obj["class"]] = true
		for obj: Dictionary in source.get("decorationEntities",[]):
			map_values[3][obj["class"]] = true
		for obj: Dictionary in source.get("decorationObjects",[]):
			map_values[4][obj["class"]] = true
	map_values[1] = catalog
	view.editing_map = true
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	session.new_game()
	view.bind(session)
	view.gui_input.connect(_mouse)
	var panel := PanelContainer.new()
	add_child(panel)
	panel.position = Vector2(10,10)
	panel.custom_minimum_size.x = 235
	panel.add_child(tools)
	var kind := OptionButton.new()
	kind.add_item(tr("Map editor"))
	kind.add_item(tr("Office prefab editor"))
	tools.add_child(kind)
	kind.item_selected.connect(_switch)
	tools.add_child(document)
	_button("Load", _load_selected)
	tools.add_child(title)
	title.placeholder_text = tr("Name")
	var dimensions := HBoxContainer.new()
	tools.add_child(dimensions)
	for box: SpinBox in [w,h]:
		box.min_value = 1
		box.max_value = 999
		box.value = 100
		dimensions.add_child(box)
	_button("New", _new)
	add_child(tabs)
	tabs.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tabs.position = Vector2(size.x/2 - 132,20)
	tabs.add_theme_constant_override("separation",5)
	for i in 5:
		var tab := Button.new()
		tab.custom_minimum_size = Vector2(48,48)
		tab.expand_icon = true
		tab.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab.toggle_mode = true
		tab.pressed.connect(_select.bind(i))
		tabs.add_child(tab)
	tools.add_child(mode)
	mode.item_selected.connect(_select)
	tools.add_child(brush)
	_button("Rotate", _rotate)
	_button("Save", _save)
	_button("Play", _play)
	_button("Back", closed.emit)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(220,100)
	tools.add_child(status)
	_switch(0)

func _button(label: String, action: Callable) -> void:
	var button := Button.new()
	button.text = tr(label)
	button.pressed.connect(action)
	tools.add_child(button)

func _switch(index: int) -> void:
	prefab_mode = index == 1
	mode.clear()
	for label: String in (OFFICE_MODES if prefab_mode else MAP_MODES):
		mode.add_item(tr(label))
	var icons := [Rect2(649,135,41,41), Rect2(556,363,37,37), Rect2(509,191,44,44), Rect2(293,256,50,50)]
	var order := [0,1,3,0,2] if prefab_mode else [0,1,0,2,3]
	for i in 5:
		var tab := tabs.get_child(i) as Button
		var icon := AtlasTexture.new()
		icon.atlas = preload("res://assets/ui_icons.png")
		icon.region = icons[order[i]]
		tab.icon = icon
		tab.tooltip_text = mode.get_item_text(i)
	_list()
	_load_selected()
	_select(0)

func _list() -> void:
	document.clear()
	for key: String in (catalog if prefab_mode else MAPS):
		document.add_item(key)
	if DirAccess.dir_exists_absolute(DIRECTORY):
		for file: String in DirAccess.get_files_at(DIRECTORY):
			if file.ends_with(".office"):
				var input := FileAccess.open(DIRECTORY + file, FileAccess.READ)
				if input:
					var item: Variant = input.get_var()
					if item is Dictionary and item.has("tiles") and item.has("id"):
						catalog[item.id] = item
						if prefab_mode:
							document.add_item(file)
			elif not prefab_mode and file.ends_with(".map"):
				document.add_item(file)

func _load_selected() -> void:
	var key := document.text
	var item: Dictionary
	if MAPS.has(key):
		item = MAPS[key].duplicate(true)
	elif catalog.has(key):
		item = catalog[key].duplicate(true)
	else:
		var file := FileAccess.open(DIRECTORY + key, FileAccess.READ)
		if not file:
			status.text = error_string(FileAccess.get_open_error())
			return
		var loaded: Variant = file.get_var()
		if not (loaded is Dictionary and loaded.has("tiles")):
			status.text = tr("Invalid file")
			return
		item = loaded
	title.text = key.get_basename()
	if prefab_mode:
		data = _blank(100,100)
		data.prefabs.append(Prefab.place(item, Vector2i(45,45), 0))
	else:
		data = item
	w.value = data.width
	h.value = data.height
	_center()

func _blank(width: int, height: int) -> Dictionary:
	return {"width":width, "height":height, "tiles":{}, "baseTileType":5,
		"pedestrianTiles":[], "prefabs":[], "decorationObjects":[], "decorationEntities":[],
		"buildingMinX":1, "buildingMinY":1, "buildingMaxX":width, "buildingMaxY":height}

func _new() -> void:
	data = _blank(100,100) if prefab_mode else _blank(int(w.value),int(h.value))
	if prefab_mode:
		data.prefabs.append(Prefab.create(title.text))
	_center()

func _center() -> void:
	for house: Dictionary in data.prefabs:
		house.get_or_add("level",1)
		house.get_or_add("playerOwned",false)
	selection = Rect2i()
	moving = false
	view.focus_cell = Vector2(data.width, data.height) / 2
	dirty = true

func _process(_delta: float) -> void:
	if dirty:
		session.office.load_map(data)
		view.queue_redraw()
		dirty = false

func _select(index: int) -> void:
	mode.select(index)
	view.editing_roof = prefab_mode and index >= 3
	view.queue_redraw()
	for i in 5:
		(tabs.get_child(i) as Button).set_pressed_no_signal(i == index)
	brush.clear()
	values = (office_values if prefab_mode else map_values)[index].keys()
	values.sort()
	for value: Variant in values:
		brush.add_item(str(value))
	status.text = tr("Wheel: select   Ctrl+wheel: zoom\nLeft: draw   Right: erase\nMiddle: pan   1–5: mode")
	if not prefab_mode and index == 1:
		status.text = "P: player   R: reserve   U: residential\nL: rival   Z: remove last"
	elif not prefab_mode and index == 2:
		status.text = "Drag a rectangle, then click its new top left corner."
	elif prefab_mode:
		status.text = "F1: reset   F2: copy   F3: undo object\nF4: remove door   F5: clear objects"

func _rotate() -> void:
	turn = (turn + 1) % 4
	status.text = "%d°" % (turn * 90)

func _inside(cell: Vector2i) -> bool:
	return cell.x >= 1 and cell.y >= 1 and cell.x <= data.width and cell.y <= data.height

func _key(cell: Vector2i) -> String:
	return str(cell.y * (int(data.width) + 1) + cell.x)

func _mouse(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	var cell: Vector2i = view.cell_at(view.get_local_mouse_position())
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if event.pressed and not event.ctrl_pressed and not values.is_empty():
				brush.select(wrapi(brush.selected + (1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1), 0, values.size()))
			return
		if event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			return
		painting = event.pressed
		if not prefab_mode and mode.selected == 2:
			if not _inside(cell) or event.button_index == MOUSE_BUTTON_RIGHT:
				moving = false
			elif painting:
				if moving:
					_move(cell)
					painting = false
				else:
					origin = cell
			elif painting == false and not moving and origin != Vector2i.ZERO:
				selection = Rect2i(origin.min(cell), (origin-cell).abs()+Vector2i.ONE)
				moving = true
				origin = Vector2i.ZERO
				status.text = str(selection)
			return
	elif not (event is InputEventMouseMotion and painting and last != cell and (mode.selected == 0 or (prefab_mode and mode.selected == 3))):
		return
	if painting and _inside(cell) and brush.selected >= 0:
		last = cell
		_paint(cell, event.button_mask & MOUSE_BUTTON_MASK_RIGHT != 0)

func _move(dest: Vector2i) -> void:
	if not _inside(dest + selection.size - Vector2i.ONE):
		status.text = tr("Out of bounds")
		return
	var patch: Dictionary = {}
	for y in range(selection.size.y):
		for x in range(selection.size.x):
			var offset := Vector2i(x,y)
			var key := _key(selection.position + offset)
			patch[_key(dest + offset)] = data.tiles.get(key,data.baseTileType)
			data.tiles.erase(key)
	data.tiles.merge(patch,true)
	moving = false
	dirty = true

func _house_at(cell: Vector2i) -> Dictionary:
	for house: Dictionary in data.prefabs:
		for tile: Dictionary in house.tiles:
			if tile.x == cell.x and tile.y == cell.y:
				return house
	return {}

func _paint(cell: Vector2i, erase: bool) -> void:
	var value: Variant = values[brush.selected]
	var index := mode.selected
	if prefab_mode:
		if erase and index in [1,2,4] and not Input.is_key_pressed(KEY_DELETE):
			_rotate()
			return
		if index == 4:
			Prefab.roof_object(data.prefabs[0], _pixel(), str(value), turn, erase)
		else:
			Prefab.paint(data.prefabs[0], index, cell, value, turn, erase)
	elif index == 0:
		for y in range(brush_size.y):
			for x in range(brush_size.x):
				var point := cell + Vector2i(x,y) - brush_size / 2
				if _inside(point):
					if erase:
						data.tiles.erase(_key(point))
					else:
						data.tiles[_key(point)] = value
	elif index == 1:
		if erase:
			data.prefabs.erase(_house_at(cell))
		else:
			var house := Prefab.place(catalog[value], cell, turn)
			for tile: Dictionary in house.tiles:
				var p := Vector2i(tile.x,tile.y)
				if not _inside(p) or not _house_at(p).is_empty():
					status.text = tr("Occupied or out of bounds")
					return
			for field: String in ["playerOwned","reserved","rivalOwner","residential"]:
				house.erase(field)
			house.playerOwned = false
			data.prefabs.append(house)
	elif index in [3,4]:
		var objects: Array = data.decorationEntities if index == 3 else data.decorationObjects
		var scale_factor := 48 if index == 3 else 1
		if erase:
			for obj: Dictionary in objects:
				if Vector2i(int(obj.x / scale_factor),int(obj.y / scale_factor)) == cell:
					objects.erase(obj)
					break
		else:
			var point := _pixel() if index == 3 else cell
			objects.append({"x":point.x,"y":point.y,"class":value,"rotation":1<<turn})
	dirty = true

func _pixel() -> Vector2i:
	return Vector2i((view.get_local_mouse_position()-view.size*0.5)/view.zoom + view.focus_cell*48)

func _save() -> void:
	var filename := title.text.strip_edges()
	if not filename.is_valid_filename():
		status.text = tr("Enter a name")
		return
	var item: Dictionary = data
	if prefab_mode:
		item = data.prefabs[0]
		status.text = Prefab.problem(item)
		if not status.text.is_empty():
			return
		item.id = filename
	var error := DirAccess.make_dir_recursive_absolute(DIRECTORY)
	if error != OK:
		status.text = error_string(error)
		return
	var path := DIRECTORY + filename + (".office" if prefab_mode else ".map")
	var file := FileAccess.open(path,FileAccess.WRITE)
	if not file:
		status.text = error_string(FileAccess.get_open_error())
		return
	file.store_var(item)
	file.flush()
	error = file.get_error()
	file.close()
	status.text = path if error == OK else error_string(error)
	_list()

func _play() -> void:
	if prefab_mode:
		status.text = tr("Place the prefab on a map first.")
		return
	var owners := 0
	for house: Dictionary in data.prefabs:
		if house.get("playerOwned",false):
			owners += 1
	if owners != 1:
		status.text = tr("Use P to assign one player office.")
		return
	play_map.emit(data.duplicate(true))

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var code: int = event.keycode
	var cell: Vector2i = view.cell_at(view.get_local_mouse_position())
	if code >= KEY_1 and code <= KEY_5:
		_select(code - KEY_1)
	elif code == KEY_ESCAPE:
		closed.emit()
	elif prefab_mode:
		var house: Dictionary = data.prefabs[0]
		match code:
			KEY_F1:
				_new()
			KEY_F2:
				status.text = Prefab.problem(house)
				if status.text.is_empty():
					DisplayServer.clipboard_set(var_to_str(house))
					status.text = tr("Copied")
			KEY_F3:
				house.objects.pop_back()
			KEY_F4:
				for obj: Dictionary in house.get("objects",[]):
					if obj.get("main",false):
						house.objects.erase(obj)
						break
			KEY_F5:
				house.objects.clear()
			KEY_F6:
				document.show_popup()
			KEY_DELETE:
				if _inside(cell) and brush.selected >= 0:
					_paint(cell,true)
		dirty = true
	elif code == KEY_F1:
		_tree_dialog()
	elif code == KEY_F3:
		_save()
	elif code == KEY_F4:
		document.show_popup()
	elif code == KEY_F5:
		data.tiles.clear()
		dirty = true
	elif mode.selected == 0:
		if code == KEY_G:
			brush.select(values.find(data.tiles.get(_key(cell),data.baseTileType)))
		elif code in [KEY_KP_ADD,KEY_KP_SUBTRACT]:
			var axis := 1 if event.shift_pressed else 0
			brush_size[axis] = maxi(1,brush_size[axis] + (1 if code == KEY_KP_ADD else -1))
			status.text = str(brush_size)
	elif mode.selected == 1:
		if code == KEY_Z:
			data.prefabs.pop_back()
			dirty = true
			return
		var house := _house_at(cell)
		if house.is_empty() or not (code in [KEY_R,KEY_U,KEY_L,KEY_P]):
			return
		if code == KEY_L:
			var dialog := ConfirmationDialog.new()
			dialog.title = tr("Rival owner")
			var rival := LineEdit.new()
			rival.text = str(house.get("rivalOwner",""))
			dialog.add_child(rival)
			add_child(dialog)
			dialog.confirmed.connect(func() -> void:
				house.erase("reserved")
				house.playerOwned = false
				house.erase("rivalOwner")
				if not rival.text.strip_edges().is_empty():
					house.rivalOwner = rival.text.strip_edges()
				dirty = true
			)
			dialog.close_requested.connect(dialog.queue_free)
			dialog.confirmed.connect(dialog.queue_free)
			dialog.canceled.connect(dialog.queue_free)
			dialog.popup_centered(Vector2i(320,120))
		else:
			var field: String = {KEY_R:"reserved",KEY_U:"residential",KEY_P:"playerOwned"}[code]
			var enable: bool = not bool(house.get(field,false))
			for key: String in ["reserved","playerOwned","rivalOwner","residential"]:
				house.erase(key)
			house.playerOwned = false
			if enable:
				house[field] = true
			status.text = "%s: %s" % [field,enable]
			dirty = true

func _tree_dialog() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = tr("Enter tree amount")
	var form := VBoxContainer.new()
	var count := SpinBox.new()
	count.max_value = data.width * data.height
	count.prefix = tr("Trees")
	var random_seed := SpinBox.new()
	random_seed.allow_greater = true
	random_seed.prefix = tr("Seed")
	form.add_child(count)
	form.add_child(random_seed)
	dialog.add_child(form)
	add_child(dialog)
	dialog.confirmed.connect(func() -> void:
		_trees(int(count.value),int(random_seed.value))
	)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(360,150))

func _trees(count: int, random_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	var blocked: Dictionary = {}
	for house: Dictionary in data.prefabs:
		for tile: Dictionary in house.tiles:
			blocked[Vector2i(tile.x,tile.y)] = true
	for i in range(data.decorationObjects.size()-1,-1,-1):
		var obj: Dictionary = data.decorationObjects[i]
		if obj["class"] == "tree_decoration":
			data.decorationObjects.remove_at(i)
		else:
			blocked[Vector2i(obj.x,obj.y)] = true
	var candidates: Array[Vector2i] = []
	for y in range(1,data.height):
		for x in range(1,data.width):
			var cell := Vector2i(x,y)
			if data.tiles.get(_key(cell),data.baseTileType) == 5:
				candidates.append(cell)
	var amount := 0
	while amount < count and not candidates.is_empty():
		var index := rng.randi_range(0,candidates.size()-1)
		var point := candidates[index]
		candidates[index] = candidates.back()
		candidates.pop_back()
		if not _tree_fits(point,blocked):
			continue
		for y in 3:
			for x in 3:
				blocked[point + Vector2i(x,y)] = true
		data.decorationObjects.append({"class":"tree_decoration","x":point.x,"y":point.y,"rotation":1})
		amount += 1
	status.text = tr("Placed X trees. Leftover (not enough space for): Y trees").replace("X",str(amount)).replace("Y",str(count-amount))
	dirty = true

func _tree_fits(point: Vector2i, blocked: Dictionary) -> bool:
	for y in 3:
		for x in 3:
			var cell := point + Vector2i(x,y)
			if not _inside(cell) or blocked.has(cell) or data.tiles.get(_key(cell),data.baseTileType) != 5:
				return false
	return true
