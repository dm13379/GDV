extends SceneTree

var game: Control
var output := ""

func _initialize() -> void:
	_run.call_deferred()

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)

func _press(title: String) -> bool:
	for control: BaseButton in game.find_children("*", "BaseButton", true, false):
		if control.disabled or not control.is_visible_in_tree():
			continue
		var caption: String = control.text if control is Button else control.tooltip_text
		if caption == title:
			control.pressed.emit()
			return true
	_fail("Unavailable button " + title)
	return false

func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event)
	await process_frame

func _capture(stage: String) -> void:
	await process_frame
	await process_frame
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(output.path_join(stage + ".png"))
	if result != OK:
		_fail(error_string(result))

func _run() -> void:
	if DisplayServer.get_name() != "headless":
		if OS.get_cmdline_user_args().is_empty():
			_fail("Pass absolute screenshot directory after --")
			return
		output = OS.get_cmdline_user_args()[0]
		if DirAccess.make_dir_recursive_absolute(output) != OK:
			_fail("Cannot create " + output)
			return
	game = load("res://ui/main.tscn").instantiate()
	root.add_child(game)
	await create_timer(1.0).timeout
	await _capture("menu")
	if not _press("START_NEW_GAME"):
		return
	await process_frame
	var mode := game.tr("FREEPLAY")
	if not _press("Freeplay" if mode == "FREEPLAY" else mode):
		return
	for choice: OptionButton in game.find_children("*", "OptionButton", true, false):
		if choice.text in ["SELECT_MAP", "SELECT_STARTING_YEAR"]:
			choice.select(0)
			choice.item_selected.emit(0)
	await _capture("freeplay")
	if not _press("START_GAME"):
		return
	await process_frame
	for amount: SpinBox in game.modal.find_children("*", "SpinBox", true, false):
		amount.value = 4
	await _capture("character")
	if not _press("CONFIRM_AND_START_GAME"):
		return
	await _capture("name")
	if not game.session or not game.session.staff.founder:
		_fail("Missing player after character confirmation")
		return
	for attribute: String in ["intelligence", "vision", "charisma", "speed"]:
		if game.session.staff.founder.attributes[attribute] != 4:
			_fail("Player attribute mismatch: " + attribute)
			return
	var edit := root.gui_get_focus_owner() as LineEdit
	if not edit:
		_fail("Studio name input missing")
		return
	var studio := "UI flow %d" % OS.get_process_id()
	edit.text = studio
	if not _press("Confirm studio name") or not _press("Yes"):
		return
	await process_frame
	await process_frame
	while not game.session.popup.is_empty():
		print("Opening notice: ", game.session.popup)
		if not _press("OK"):
			return
		await process_frame
		await process_frame
	await _capture("office")
	if game.session.studio_name != studio:
		_fail("Studio name mismatch")
		return
	var before: float = game.session.clock.time
	await _key(KEY_3)
	await process_frame
	if game.session.clock.speed != 3 or game.session.clock.time <= before:
		_fail("Speed or time did not advance")
		return
	await _key(KEY_SPACE)
	if game.session.clock.speed != 0:
		_fail("Pause failed")
		return
	if DisplayServer.get_name() != "headless":
		await create_timer(1.1).timeout
		await _capture("office_visible")
	var funds: float = game.session.finance.funds
	var loan: float = game.session.finance.loan
	await _key(KEY_E)
	if not _press("+ $50,000"):
		return
	await _capture("finance")
	if game.session.finance.funds != funds + 50000 or game.session.finance.loan != loan + 50000:
		_fail("Loan draw did not credit funds and principal")
		return
	if not _press(game.tr("Close")):
		return
	await process_frame
	await _key(KEY_ESCAPE)
	if not _press("Save game"):
		return
	await process_frame
	if not _press("Save game"):
		return
	await process_frame
	if not _press("OK"):
		return
	await process_frame
	await _key(KEY_E)
	if not _press("− $50,000") or not _press(game.tr("Close")):
		return
	if game.session.finance.funds != funds or game.session.finance.loan != loan:
		_fail("Loan repayment failed")
		return
	await process_frame
	await _key(KEY_ESCAPE)
	if not _press("Load game") or not _press(studio):
		return
	await _capture("loaded")
	if game.session.studio_name != studio or game.session.finance.funds != funds + 50000 or game.session.finance.loan != loan + 50000:
		_fail("Saved funds or loan did not restore")
		return
	print(JSON.stringify({"studio": studio, "funds": game.session.finance.funds,
		"loan": game.session.finance.loan, "time": game.session.clock.time, "screens": output}))
	quit()
