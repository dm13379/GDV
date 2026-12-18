extends Window

const Session = preload("res://sim/session.gd")
const Library = preload("res://sim/office/library.gd")
const ICONS := {
	"book_concept": Rect2(195, 195, 63, 60),
	"book_development": Rect2(423, 0, 62, 63),
	"book_graphics": Rect2(259, 132, 63, 61),
	"book_management": Rect2(359, 0, 63, 62),
	"book_software": Rect2(259, 194, 62, 61),
	"book_sound": Rect2(449, 119, 61, 61)
}

var session: Session
var library: Library
var shelf: Dictionary
var status := Label.new()
var boosts := Label.new()
var slots := VBoxContainer.new()
var shop := VBoxContainer.new()
var inventory := VBoxContainer.new()


func open(game: Session, selected: Dictionary) -> void:
	session = game
	library = game.office.library
	shelf = selected
	title = tr("Book management")
	transient = true
	exclusive = true
	close_requested.connect(queue_free)
	var background := PanelContainer.new()
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body := VBoxContainer.new()
	background.add_child(body)
	var tools := HBoxContainer.new()
	body.add_child(tools)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(status)
	_button(tools, tr("Fill"), library.fill.bind(shelf))
	_button(tools, tr("Clear"), library.clear.bind(shelf))
	body.add_child(slots)
	body.add_child(boosts)
	boosts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(tabs)
	for list: VBoxContainer in [shop, inventory]:
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tabs.add_child(scroll)
		tabs.set_tab_title(scroll.get_index(), tr("Book store") if list == shop else tr("Inventory"))
		scroll.add_child(list)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	library.changed.connect(_refresh, CONNECT_DEFERRED)
	_refresh()
	popup_centered_clamped(Vector2i(610, 580))


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		set_input_as_handled()
		queue_free()


func _button(container: Control, text: String, action: Callable, blocked := "") -> void:
	var button := Button.new()
	button.text = text
	button.disabled = not blocked.is_empty()
	button.tooltip_text = blocked
	button.pressed.connect(action)
	container.add_child(button)


func _refresh() -> void:
	for list: VBoxContainer in [slots, shop, inventory]:
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
	var allocated: Array = shelf.get("books", [])
	status.text = tr("Bookshelf  %d / %d    $%d") % [allocated.size(), Library.CAPACITY, session.finance.funds]
	for id: String in allocated:
		var row := HBoxContainer.new()
		slots.add_child(row)
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.text = tr(Library.BOOKS[id].display)
		label.clip_text = true
		label.tooltip_text = label.text
		row.add_child(label)
		_button(row, tr("Remove"), library.remove.bind(id, shelf))
	var index := session.office.building_at(Vector2i(shelf.x, shelf.y))
	var bonuses := library.boosts(index)
	var lines := PackedStringArray()
	for skill: String in bonuses:
		lines.append("%s +%d%%" % [tr(skill.capitalize()), roundi((bonuses[skill] - 1) * 100)])
	boosts.text = tr("Office experience bonus") + "   " + "   ".join(lines)
	for id: String in Library.BOOKS:
		var info: Dictionary = Library.BOOKS[id]
		var placement := ""
		if allocated.size() >= Library.CAPACITY:
			placement = tr("Bookshelf is full")
		elif not library.can_allocate(id, shelf):
			placement = tr("This book is already on a bookshelf in this office")
		var blocked := ""
		if library.buyable(id) <= 0:
			blocked = tr("You already own a copy for each office")
			for required: String in info.requires:
				if not library.owned.has(required):
					blocked = tr("Requires %s") % tr(Library.BOOKS[required].display)
					break
		elif session.finance.funds < info.cost:
			blocked = tr("Insufficient funds")
		var actions := _entry(shop, info)
		_button(actions, tr("Buy $%d") % info.cost, library.purchase.bind(id), blocked)
		_button(actions, tr("Buy & place $%d") % info.cost, _buy_and_place.bind(id), blocked if not blocked.is_empty() else placement)
		var count := library.available(id)
		if count > 0:
			var stock := _entry(inventory, info)
			_button(stock, tr("Place  (%d available)") % count, library.allocate.bind(id, shelf), placement)
	if inventory.get_child_count() == 0:
		var empty := Label.new()
		empty.text = tr("No books in inventory")
		inventory.add_child(empty)


func _entry(list: VBoxContainer, info: Dictionary) -> HBoxContainer:
	var panel := PanelContainer.new()
	list.add_child(panel)
	var row := HBoxContainer.new()
	panel.add_child(row)
	var cover := TextureRect.new()
	var texture := AtlasTexture.new()
	texture.atlas = preload("res://assets/ui_icons.png")
	texture.region = ICONS[info.icon]
	cover.texture = texture
	cover.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(cover)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(details)
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = "%s  (+%d%%)" % [tr(info.display), roundi(info.boost * 100)]
	label.tooltip_text = tr(info.description)
	cover.tooltip_text = label.tooltip_text
	details.add_child(label)
	var actions := HBoxContainer.new()
	details.add_child(actions)
	return actions


func _buy_and_place(id: String) -> void:
	if library.can_allocate(id, shelf) and library.purchase(id):
		library.allocate(id, shelf)
