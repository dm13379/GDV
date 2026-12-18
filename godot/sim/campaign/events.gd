extends RefCounted

signal triggered(item: Dictionary)

const CalendarData := preload("res://sim/campaign/events/calendar_data.gd")
const Incidents := preload("res://sim/campaign/events/incidents.gd")

var incidents := Incidents.new()
var activated: Dictionary = {}
var cancelled: Dictionary = {}
var unlocked: Dictionary = {}
var parts: Dictionary = {}
var platforms: Dictionary = {}
var presenters: Dictionary = {}
var conventions: Dictionary = {}
var capacity: int = 0
var pending: Array[Dictionary] = []
var cursor: int = 0


func start(year: int, month: int) -> Array[Dictionary]:
	incidents = Incidents.new()
	activated.clear()
	cancelled.clear()
	unlocked.clear()
	parts.clear()
	platforms.clear()
	presenters.clear()
	conventions.clear()
	capacity = 0
	cursor = 0
	pending.clear()
	return _calendar(year, month, {})


func _calendar(year: int, month: int, context: Dictionary) -> Array[Dictionary]:
	var notices: Array[Dictionary] = []
	while cursor < CalendarData.DATES.size():
		var entry: Dictionary = CalendarData.DATES[cursor]
		if entry.year > year or (entry.year == year and entry.month > month):
			break
		cursor += 1
		if cancelled.has(entry.id):
			continue
		activated[entry.id] = true
		if entry.has("unlockID"):
			unlocked[entry.unlockID] = true
		if entry.has("factToSet"):
			unlocked[entry.factToSet] = true
		var item := entry.duplicate()
		match entry.kind:
			"platform_part_advance":
				parts[entry.partID] = entry.level
			"server_capacity_increase":
				capacity = entry.capacity
			"release_platform_event":
				platforms[entry.platformID] = true
			"lets_player_availability":
				presenters[entry.letsPlayerID] = true
			"convention_availability":
				conventions[entry.conventionID] = true
			"console_expiration_heads_up":
				var consoles: Dictionary = context.get("platforms", {})
				var console: Dictionary = consoles.get(entry.platformID, {})
				if console.get("player_games", 0) > 0 and console.has("manufacturer"):
					item.title = "Console expiration heads-up"
					item.text = "'%s' has notified you that their '%s' game platform will not be supported after %s/%s. After the support for it is dropped, it will stay on market for %s." % [console.manufacturer, console.name, console.expiry_year, console.expiry_month, console.remaining_period]
		triggered.emit(item)
		if item.has("title") and item.has("text"):
			notices.append(item)
	return notices


func schedule(id: String, due: float, payload: Dictionary) -> void:
	var item := payload.duplicate(true)
	item.id = id
	item.due = due
	pending.append(item)


func cancel(id: String) -> bool:
	for i in pending.size():
		if pending[i].id == id:
			pending.remove_at(i)
			cancelled[id] = true
			return true
	for i in range(cursor, CalendarData.DATES.size()):
		if CalendarData.DATES[i].id == id and not cancelled.has(id):
			cancelled[id] = true
			return true
	return false


func advance(period: String, year: int, month: int, context: Dictionary, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var notices: Array[Dictionary] = []
	if period == "week" or period == "year":
		notices = _calendar(year, month, context)
		var time: float = context.get("time", 0.0)
		# The original queue stops at the first event that cannot yet run.
		var count := pending.size()
		for i in count:
			if pending.is_empty() or pending.front().due > time:
				break
			var item: Dictionary = pending.pop_front()
			activated[item.id] = true
			_resolve(item, context)
			triggered.emit(item)
			if item.has("title") and item.has("text"):
				notices.append(item)
	notices.append_array(incidents.advance(period, context, rng))
	return notices


func _resolve(item: Dictionary, context: Dictionary) -> void:
	var reputation: float = context.get("reputation", 0.0)
	match item.id:
		"mmo_shutdown_penalty":
			var cutoff := 10000 if item.announced else 2000
			var rate := 1.0 / 12.0 if item.announced else 1.0 / 6.0
			var extra := 0.0
			if item.longevity / 2400.0 >= 0.9:
				cutoff = 0
				rate *= 2.0
				extra = 3000.0
			item.reputation_loss = minf(reputation * 0.9, maxf(0, item.subscribers - cutoff) * rate + extra)
		"platform_discontinue_penalty":
			var rate := 0.4 * maxf(0.0, item.remaining_time) / 80.0
			if item.early:
				rate = maxf(0.1, rate * 2.0)
			item.reputation_loss = minf(reputation * 0.95, rate * item.sales)
		"cancelled_game_disappointment":
			item.title = "Fans Upset"
			item.text = "Having heard about the cancellation of '%s' your fans were disappointed and upset. Cancelling announced & hyped-up games is not a good idea.\nYou've lost %s reputation points." % [item.game_name, item.reputation_loss]
		"mmo_expansion_cooldown":
			item.title = "Overwhelmed by Content"
			item.text = "The recent influx of expansions packs for the '%s' MMO has left players overwhelmed with the content amount, with a large portion of players choosing not to buy the latest expansion packs, due to the abundance of content." % item.game_name
	if item.has("reputation_loss"):
		context.reputation = maxf(reputation - item.reputation_loss, 0.0)


func choose(item: Dictionary, index: int, context: Dictionary = {}) -> Dictionary:
	return incidents.choose(item, index, context)


func snapshot() -> Dictionary:
	return {
		"activated": activated, "cancelled": cancelled, "unlocked": unlocked,
		"parts": parts, "platforms": platforms, "presenters": presenters,
		"conventions": conventions, "capacity": capacity, "cursor": cursor,
		"pending": pending, "incidents": incidents.snapshot()
	}.duplicate(true)


func restore(data: Dictionary) -> void:
	activated = data.activated.duplicate()
	cancelled = data.cancelled.duplicate()
	unlocked = data.unlocked.duplicate()
	parts = data.parts.duplicate()
	platforms = data.platforms.duplicate()
	presenters = data.presenters.duplicate()
	conventions = data.conventions.duplicate()
	capacity = data.capacity
	cursor = data.cursor
	pending.assign(data.pending.duplicate(true))
	incidents.restore(data.incidents)
