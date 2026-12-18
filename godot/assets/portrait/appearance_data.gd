extends RefCounted

const Catalog = preload("res://assets/portrait/catalog.gd")
const OPTIONAL := {"haircut": 95, "beard": 40, "glasses": 30}

static func options(catalog: Dictionary, appearance: Dictionary, key: String) -> Array[String]:
	var result: Array[String] = []
	if key in OPTIONAL:
		result.append("")
	for part: String in catalog.get(key, []):
		if key == "face" or part not in Catalog.FACES or appearance.face in Catalog.FACES[part]:
			result.append(part)
	return result


static func generate(female: bool, rng: RandomNumberGenerator) -> Dictionary[String, String]:
	var appearance: Dictionary[String, String] = {}
	var catalog: Dictionary = Catalog.FEMALE if female else Catalog.MALE
	for key: String in ["face", "haircut", "hair_color", "beard", "glasses", "eyebrows", "eye", "eye_color", "skin_color", "shirt"]:
		var parts := options(catalog, appearance, key)
		if parts.size() <= 1:
			appearance[key] = "" if parts.is_empty() else parts[0]
		elif key in OPTIONAL:
			var required := female and key == "haircut"
			# The original omits an optional part on rolls at or above its threshold.
			if required or rng.randi_range(1, 100) < OPTIONAL[key]:
				appearance[key] = parts[rng.randi_range(1, parts.size() - 1)]
			else:
				appearance[key] = ""
		else:
			appearance[key] = parts[rng.randi_range(0, parts.size() - 1)]
	return appearance
