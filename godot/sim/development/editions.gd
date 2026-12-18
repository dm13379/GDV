extends RefCounted

const PREPAID_COPIES := 10000
const MAX_EDITIONS := 7
const PARTS := {
	"tshirt": {"name": "T-shirt", "value": 10, "produce_cost": 3,
		"desire": {"action":0.05,"adventure":0.05,"horror":0.05,"simulation":0.05,"fighting":0.05,"strategy":0.05,"rpg":0.05,"sandbox":0.05,"racing":0.05}},
	"making_of": {"name": "'Making of' CD", "value": 8, "produce_cost": 2.5,
		"desire": {"action":0.05,"adventure":0.1,"horror":0.1,"simulation":0.1,"fighting":0.05,"strategy":0.1,"rpg":0.15,"sandbox":0.1,"racing":0.1}},
	"world_map": {"name": "Game world map", "value": 20, "produce_cost": 5,
		"desire": {"adventure":0.1,"horror":0.05,"simulation":0.05,"strategy":0.15,"rpg":0.15}},
	"amulet": {"name": "Amulet", "value": 50, "produce_cost": 15,
		"desire": {"action":0.1,"adventure":0.1,"horror":0.05,"fighting":0.05,"rpg":0.1}},
	"trinkets": {"name": "Trinkets", "value": 15, "produce_cost": 6,
		"desire": {"action":0.05,"adventure":0.05,"horror":0.05,"simulation":0.05,"fighting":0.05,"strategy":0.05,"rpg":0.05,"sandbox":0.05,"racing":0.05}},
	"stickers": {"name": "Stickers", "value": 10, "produce_cost": 3,
		"desire": {"action":0.1,"adventure":0.05,"horror":0.05,"strategy":0.1,"rpg":0.05,"racing":0.15}},
	"manual": {"name": "Game manual", "value": 10, "produce_cost": 3,
		"desire": {"action":0.05,"adventure":0.05,"horror":0.05,"simulation":0.1,"fighting":0.05,"strategy":0.1,"rpg":0.05,"sandbox":0.1,"racing":0.05}},
	"artbook": {"name": "Artbook", "value": 10, "produce_cost": 3,
		"desire": {"action":0.05,"adventure":0.05,"horror":0.15,"fighting":0.1,"strategy":0.1,"rpg":0.1,"racing":0.05}},
	"item_replica": {"name": "Item replica", "value": 15, "produce_cost": 6,
		"desire": {"action":0.1,"adventure":0.1,"horror":0.1,"simulation":0.05,"fighting":0.05,"strategy":0.05,"rpg":0.1,"sandbox":0.05,"racing":0.05}},
	"statue": {"name": "Protagonist bust", "value": 30, "produce_cost": 15,
		"desire": {"action":0.05,"adventure":0.05,"horror":0.05,"simulation":0.05,"fighting":0.05,"strategy":0.05,"rpg":0.05,"sandbox":0.05,"racing":0.05}},
}
const PRESETS := {
	"regular": {"name": "Regular edition", "markup": 0, "parts": []},
	"special": {"name": "Special edition", "markup": 10, "parts": ["tshirt", "making_of"]},
	"deluxe": {"name": "Deluxe edition", "markup": 20,
		"parts": ["tshirt", "making_of", "manual", "stickers"]},
	"super": {"name": "Super edition", "markup": 40,
		"parts": ["tshirt", "making_of", "manual", "stickers", "artbook", "world_map", "trinkets"]},
	"collectors": {"name": "Collectors edition", "markup": 70,
		"parts": ["tshirt", "making_of", "manual", "stickers", "artbook", "world_map", "trinkets",
			"amulet", "statue", "item_replica"]},
}


static func setup(game: Dictionary) -> void:
	if not game.has("editions"):
		game.editions = []
	if game.editions.is_empty():
		add(game, "regular")
	else:
		var delta := float(game.price) - float(game.editions[0].price)
		for edition: Dictionary in game.editions:
			edition.price += delta
		allocate(game)


static func add(game: Dictionary, preset: String) -> bool:
	if not PRESETS.has(preset) or game.editions.size() >= MAX_EDITIONS:
		return false
	var base: Dictionary = PRESETS[preset]
	game.editions.append({"sales": 0, "desire": 1.0, "parts": []})
	return configure(game, game.editions.size() - 1, base.name, game.price + base.markup, base.parts)


static func remove(game: Dictionary, index: int) -> bool:
	if index <= 0 or index >= game.editions.size():
		return false
	game.editions.remove_at(index)
	allocate(game)
	return true


static func configure(game: Dictionary, index: int, title: String, price: float, parts: Array) -> bool:
	if index < 0 or index >= game.editions.size():
		return false
	price = float(game.price) if index == 0 else floorf(price) + 0.99
	if index != 0 and (price < 0.99 or price > 200.99):
		return false
	var edition: Dictionary = game.editions[index]
	var value := 0
	var cost := 0.0
	var desire := float(edition.desire)
	var content: Array = []
	for id: String in parts:
		if not PARTS.has(id) or content.has(id):
			return false
		content.append(id)
		var part: Dictionary = PARTS[id]
		value += int(part.value)
		cost += float(part.produce_cost)
		if not edition.parts.has(id):
			desire += float(part.desire.get(game.genre, 0.0))
	# The original removePart also increases desire when a part is removed.
	for id: String in edition.parts:
		if not content.has(id):
			desire += float(PARTS[id].desire.get(game.genre, 0.0))
	edition.name = title if not title.is_empty() else "Edition #%d" % (index + 1)
	edition.parts = content
	edition.price = price
	edition.produce_cost = cost
	edition.value = value
	edition.desire = desire
	edition.free_buffer = PREPAID_COPIES if cost > 0 else 0
	edition.icon = "game_edition_regular"
	for threshold: int in [2, 4, 7, 9]:
		if content.size() >= threshold:
			edition.icon = "game_edition_" + str({2: "special", 4: "deluxe", 7: "limited", 9: "collectors"}[threshold])
	allocate(game)
	return true


static func allocate(game: Dictionary) -> void:
	var editions: Array = game.get("editions", [])
	if editions.is_empty():
		return
	var exponent := log(100.0) / log(float(game.price) + 10.0)
	var total := 0.0
	var payment := 0.0
	for edition: Dictionary in editions:
		# A discount can yield NaN here, as in the original purchase calculation.
		var drop: float = pow(edition.price - game.price, exponent) - edition.value * 0.07 * edition.desire
		edition.divider = maxf(drop, 1.0) if drop >= 0.0 else -0.5 / drop
		total += float(edition.divider)
		payment += PREPAID_COPIES * float(edition.produce_cost)
		if not edition.has("free_buffer"):
			edition.free_buffer = PREPAID_COPIES if edition.produce_cost > 0 else 0
	for edition: Dictionary in editions:
		edition.fraction = (1.0 - edition.divider / total) / (editions.size() - 1) if editions.size() > 1 else 1.0
	game.edition_payment = roundi(payment)
	var regular: Dictionary = editions[0]
	var max_value := 0.0
	for part: Dictionary in PARTS.values():
		max_value += float(part.value) - float(part.produce_cost)
	game.edition_boost = 1.0 + minf(0.4, sqrt(regular.value / max_value * regular.desire))


static func reaction(game: Dictionary, reputation: float) -> Dictionary:
	var penalty := pow(maxi(0, game.editions.size() - 5) * 2, 2)
	var rep := -reputation * penalty / 50.0
	var opinion := -penalty / 0.32
	var bad := 0
	for edition: Dictionary in game.editions:
		var excess: float = edition.price - game.price - edition.value
		if excess > 0:
			rep -= excess * 250
			opinion -= 2
			bad += 1
		else:
			rep -= excess * 40
			opinion -= excess * 0.2
	return {"reputation": rep, "opinion": opinion, "good": game.editions.size() - bad, "bad": bad}
