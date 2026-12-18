extends Control

const Objectives = preload("res://sim/campaign/objectives.gd")
const TARGETS := {
	"hudBottom.PROJECTS_BUTTON_ID": "Projects",
	"hudBottom.PROPERTY_AND_RIVALS_BUTTON_ID": "Office Expansion",
	"hudBottom.PROPERTY_BUTTON_ID": "Office Expansion",
	"hudBottom.RIVALS_BUTTON_ID": "Rivals",
	"mainHUD.EMPLOYEES_BUTTON_ID": "Employees and Activities",
	"mainHUD.JOB_SEEKERS_MENU_ID": "Hire employees",
	"developer.EMPLOYEE_INFO_ID": "Employees",
	"projectsMenu.ELEMENT_IDS.ENGINES": "Engines",
	"projectsMenu.ELEMENT_IDS.NEW_GAME": "New game",
	"projectsMenu.ELEMENT_IDS.PROJECTS": "Game Projects",
	"projectsMenu.ELEMENT_IDS.PLATFORMS": "Platforms",
	"projectsMenu.ELEMENT_IDS.NEW_PLATFORM_BUTTON": "New platform",
	"gameProject.RELEASE_GAME_BUTTON_ID": "Release",
	"playerPlatform.LOOK_FOR_DEVS_BUTTON_ID": "Look for developers",
	"studio.expansion.EXIT_EXPANSION_BUTTON_ID": "Close",
	"water_dispenser_icon": "Water dispenser",
	"workplace_icon": "Workplace",
	"active_game": "Record",
	"active_platform": "Platforms"
}

var _objectives: Objectives
var _root: Control
var _arrow: Dictionary = {}
var _target: Control
var _tab := -1
var _focus: Rect2
var _locked := false

func bind(objectives: Objectives, root: Control) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 100
	_objectives = objectives
	_root = root
	objectives.guidance_changed.connect(_refresh)
	get_tree().tree_changed.connect(_invalidate)
	_refresh()

func _invalidate() -> void:
	_target = null

func _refresh() -> void:
	_arrow = {}
	_target = null
	_locked = false
	if not _objectives.active.has("failed"):
		for step: Dictionary in _objectives.progress():
			var rules: Dictionary = step.get("overrides", {})
			if rules.has("arrow"):
				_arrow = rules.arrow
				_locked = rules.has("clickIDs")
				break
	set_process(not _arrow.is_empty())
	visible = false

func _locate() -> void:
	var id: String = _arrow.elementID
	var title := tr(TARGETS.get(id, "Objects"))
	if id == "topHUD.SPEED_ONE_ID":
		title = tr("Set speed to xSPEED").replace("SPEED", "1")
	_tab = -1
	for node: Node in _root.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.is_queued_for_deletion():
			continue
		if control is TabBar:
			var bar := control as TabBar
			for i: int in bar.tab_count:
				if bar.get_tab_title(i) == title:
					_tab = i
					_target = bar
					return
		elif control is BaseButton:
			if control.tooltip_text == title:
				_target = control
				return
			if control is Button:
				var caption := (control as Button).text
				if caption == title or caption.begins_with(title + "  $"):
					_target = control
					return

func _process(_delta: float) -> void:
	if not is_instance_valid(_target) or not _target.is_visible_in_tree():
		_target = null
		_locate()
	visible = _target != null
	if not visible:
		return
	var rect := _target.get_global_rect()
	if _tab >= 0:
		var tab_rect := (_target as TabBar).get_tab_rect(_tab)
		rect = Rect2(rect.position + tab_rect.position, tab_rect.size)
	rect.position -= global_position
	if rect != _focus:
		_focus = rect
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not visible or not _locked:
		return
	if event is InputEventKey or (event is InputEventMouseButton and event.pressed and not _focus.has_point(get_local_mouse_position())):
		get_viewport().set_input_as_handled()

func _draw() -> void:
	if _arrow.is_empty():
		return
	var r := _focus.grow(3).intersection(Rect2(Vector2.ZERO, size))
	if not r.has_area():
		return
	if not _arrow.get("skipBackgroundFade", false):
		var shade := Color(0, 0, 0, 0.5)
		draw_rect(Rect2(0, 0, size.x, r.position.y), shade)
		draw_rect(Rect2(0, r.end.y, size.x, size.y - r.end.y), shade)
		draw_rect(Rect2(0, r.position.y, r.position.x, r.size.y), shade)
		draw_rect(Rect2(r.end.x, r.position.y, size.x - r.end.x, r.size.y), shade)
	var tint := Color("ffce59")
	draw_rect(r, tint, false, 2.0)
	var direction := Vector2.UP.rotated(deg_to_rad(float(_arrow.get("angle", 0))))
	var center := r.get_center()
	var tip := center - direction * (absf(direction.x) * r.size.x * 0.5 + absf(direction.y) * r.size.y * 0.5 + 6.0)
	if not Rect2(Vector2.ZERO, size).has_point(tip - direction * 50):
		direction = -direction
		tip = center * 2 - tip
	draw_set_transform(tip, direction.angle())
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(-24, -18), Vector2(-24, -8), Vector2(-50, -8), Vector2(-50, 8), Vector2(-24, 8), Vector2(-24, 18)]), tint)
