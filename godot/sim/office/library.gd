extends RefCounted

signal changed

const Finance = preload("res://sim/finance.gd")
const BOOKS = preload("res://sim/office/books.gd").DATA
const CAPACITY := 3

var owned: Dictionary[String, int] = {}
var _buildings: Array[Dictionary]
var _finance: Finance


func bind(buildings: Array[Dictionary], ledger: Finance) -> void:
	_buildings = buildings
	_finance = ledger


func shelves(index: int = -1) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in _buildings.size():
		if (index != -1 and i != index) or not _buildings[i].owned:
			continue
		for level: Dictionary in _buildings[i].levels:
			for obj: Dictionary in level.objects:
				if obj["class"] == "bookshelf":
					result.append(obj)
	return result


func _location(shelf: Dictionary) -> int:
	for i in _buildings.size():
		for obj in shelves(i):
			if is_same(shelf, obj):
				return i
	return -1


func boosts(index: int) -> Dictionary:
	var result := {}
	if index >= 0:
		for shelf in shelves(index):
			for id: String in shelf.get("books", []):
				var data: Dictionary = BOOKS[id]
				result[data.skill] = result.get(data.skill, 1.0) + data.boost
	return result


func available(id: String) -> int:
	var copies := owned.get(id, 0) as int
	for shelf in shelves():
		if id in shelf.get("books", []):
			copies -= 1
	return copies


func buyable(id: String) -> int:
	if not BOOKS.has(id):
		return 0
	for prerequisite: String in BOOKS[id].requires:
		if not owned.has(prerequisite):
			return 0
	var count := 0
	for building in _buildings:
		if building.owned:
			count += 1
	return count - owned.get(id, 0)


func purchase(id: String) -> bool:
	if buyable(id) <= 0 or _finance.funds < BOOKS[id].cost:
		return false
	_finance.post(-BOOKS[id].cost, "misc")
	owned[id] = owned.get(id, 0) + 1
	changed.emit()
	return true


func can_allocate(id: String, shelf: Dictionary) -> bool:
	var index := _location(shelf)
	if index < 0 or shelf.get("books", []).size() >= CAPACITY:
		return false
	for other in shelves(index):
		if id in other.get("books", []):
			return false
	return true


func allocate(id: String, shelf: Dictionary) -> bool:
	if available(id) <= 0 or not can_allocate(id, shelf):
		return false
	shelf.get_or_add("books", []).append(id)
	changed.emit()
	return true


func remove(id: String, shelf: Dictionary) -> bool:
	if _location(shelf) < 0 or id not in shelf.get("books", []):
		return false
	shelf.books.erase(id)
	changed.emit()
	return true


func fill(shelf: Dictionary) -> void:
	for id: String in owned:
		if shelf.get("books", []).size() >= CAPACITY:
			break
		allocate(id, shelf)


func clear(shelf: Dictionary) -> void:
	if _location(shelf) >= 0 and shelf.has("books"):
		shelf.books.clear()
		changed.emit()
