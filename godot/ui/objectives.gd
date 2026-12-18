extends Control

signal closed

const Session = preload("res://sim/session.gd")
const Catalog = preload("res://sim/campaign/objectives/catalog.gd")

var content := VBoxContainer.new()

func bind(session: Session) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.06, 0.11, 0.6)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var layout := VBoxContainer.new()
	panel.add_child(layout)
	var header := HBoxContainer.new()
	layout.add_child(header)
	var title := Label.new()
	title.text = tr("Objectives")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "×"
	close.pressed.connect(closed.emit)
	header.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(480, 340)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	var goals := session.campaign.objectives
	if goals.active.is_empty():
		_line(tr("No active objectives"))
		return
	var definition: Dictionary = Catalog.DEFINITIONS[goals.active.id]
	_line(tr(definition.get("name", goals.active.id.capitalize())), true)
	var description := tr(definition.get("description", ""))
	for track: Array in definition.tracks:
		for step: Dictionary in track:
			match step.id:
				"have_employees": description = description.replace("EMPLOYEES", str(step.employeeCount))
				"reach_reputation": description = description.replace("REP", str(step.requiredReputation))
				"get_platform_funds": description = description.replace("MONEY", "$%d" % step.amount)
				"get_funds": description = description.replace("DEBT", str(step.amount))
	if definition.has("failState"):
		description = description.replace("TIME", "%d %s" % [definition.failState.timeLimit, tr("days")])
	_line(description)
	var steps := goals.progress()
	if not steps.is_empty() and steps[0].has("remaining"):
		_line("%s    %d %s" % [tr("Time left"), ceili(steps[0].remaining), tr("days")], true)
	for step: Dictionary in steps:
		content.add_child(HSeparator.new())
		var task: String = step.get("event", step.id).get_slice(".", step.get("event", step.id).count(".")).capitalize()
		if step.has("objectClass"):
			task += " • " + step.objectClass.capitalize()
		if not step.required:
			task += "  (" + tr("Optional") + ")"
		_line(tr(task), true)
		for role: Array in step.get("requiredRoles", []):
			_line("%s    %d / %d" % [role[0].capitalize(), step.roles.get(role[0], 0), role[1]])
		for room: String in step.get("roomTypes", {}):
			_line("%s    × %d" % [room.get_slice(".", 2).capitalize(), step.roomTypes[room]])
		for key: String in ["amount", "employeeCount", "requiredReputation", "expansions", "time"]:
			if step.has(key):
				var bar := ProgressBar.new()
				bar.max_value = step[key]
				bar.value = step.count
				content.add_child(bar)
				_line("%d / %d" % [step.count, step[key]])

func _line(text: String, highlighted: bool = false) -> void:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = text
	if highlighted:
		label.modulate = Color("ffc471")
	content.add_child(label)
