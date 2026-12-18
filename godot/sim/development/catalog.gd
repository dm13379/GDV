extends "res://sim/development/catalog/registered.gd"


static func mandatory_tasks(dev_type: String = "new_game") -> Array[String]:
	var result: Array[String] = []
	for stage: Array in MANDATORY[dev_type].slice(0, 2):
		for category: String in stage:
			for id: String in TASK_ORDER:
				if TASKS[id].get("category") == category:
					result.append(id)
	return result


static func available_tasks(engine_features: Array, researched: Array = [], dev_type: String = "new_game",
		facts: Array = [], original_type: String = "new_game", original_features: Array = []) -> Array[String]:
	var categories: Array
	match dev_type:
		"new_game": categories = NEW_CATEGORIES
		"new_mmo": categories = MMO_CATEGORIES
		"new_expansion": categories = ["game_content"]
		_: return []
	var enabled: Array[String] = []
	for feature: String in engine_features:
		if IMPLEMENTATIONS.has(feature):
			enabled.append(IMPLEMENTATIONS[feature])
	var result: Array[String] = []
	for id: String in TASK_ORDER:
		var task: Dictionary = TASKS[id]
		if task.get("category") not in categories or task.get("invisible", false):
			continue
		if not task.developmentType.has(dev_type):
			continue
		if task.has("factRequirement") and task.factRequirement not in facts:
			continue
		if task.get("requiresResearch", false) and id not in researched:
			continue
		if task.get("requiresImplementation", false) and id not in enabled:
			continue
		if id == "new_multiplayer_maps" and "multiplayer" not in original_features:
			continue
		if id == "extra_campaign" and original_type == "new_mmo":
			continue
		if id == "new_playable_area" and original_type != "new_mmo":
			continue
		result.append(id)
	return result


static func validate(config: Dictionary, engine_features: Array) -> String:
	if str(config.get("name", "")).strip_edges().is_empty():
		return "name"
	if not GENRES.has(config.get("genre")):
		return "genre"
	if not THEMES.has(config.get("theme")):
		return "theme"
	if not AUDIENCES.has(config.get("audience")):
		return "audience"
	if config.get("price") == null:
		return "price"
	var kind: String = config.get("dev_type", "new_game")
	if not MANDATORY.has(kind):
		return "dev_type"
	var platforms: Array = config.get("platforms", [])
	if platforms.is_empty() or (kind == "new_mmo" and platforms.size() > 2):
		return "platforms"
	if kind == "new_expansion" and not config.has("sequel_to"):
		return "sequel_to"
	var original: Array = config.get("original_features", [])
	var available := available_tasks(engine_features, config.get("researched", []), kind,
			config.get("facts", []), config.get("original_type", "new_game"), original)
	var selected: Array = config.get("tasks", [])
	var categories: Dictionary = {}
	var options: Dictionary = {}
	var seen: Dictionary = {}
	for id: String in selected:
		if id not in available or seen.has(id):
			return "task:" + id
		seen[id] = true
		var task: Dictionary = TASKS[id]
		if task.has("optionCategory"):
			if options.has(task.optionCategory):
				return "option:" + str(task.optionCategory)
			options[task.optionCategory] = id
		categories[task.category] = true
		var requirements: Dictionary = task.get("requirements", {})
		var any_required: bool = task.get("anyRequirement", false)
		var present := 0
		for dependency: String in requirements:
			if dependency in selected or dependency in original:
				present += 1
		if present < (1 if any_required else requirements.size()):
			return "requires:" + id
	if kind == "new_expansion":
		return "" if categories.has("game_content") else "game_content"
	var required: Array = MMO_CATEGORIES if kind == "new_mmo" else NEW_CATEGORIES
	for category: String in required:
		if not OPTIONAL_CATEGORIES.has(category) and not categories.has(category):
			return category
	return ""
