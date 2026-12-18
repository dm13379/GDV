extends RefCounted


static func compare(expected: Array, actual: Array) -> Array[String]:
	var errors: Array[String] = []
	if expected.is_empty():
		errors.append("未提供基线记录")
		return errors

	var first := _first_difference("trace", expected, actual)
	if first.is_empty():
		return errors
	errors.append(first)
	var reference := _group(expected)
	var observed := _group(actual)
	for topic: String in observed:
		if not reference.has(topic):
			reference[topic] = []
	for topic: String in reference:
		var difference := _first_difference(topic, reference[topic], observed.get(topic, []))
		if not difference.is_empty():
			errors.append(difference)
	return errors


static func _group(rows: Array) -> Dictionary[String, Array]:
	var groups: Dictionary[String, Array] = {}
	for row: Array in rows:
		var topic: String = row[0]
		if not groups.has(topic):
			groups[topic] = []
		groups[topic].append(row)
	return groups


static func _first_difference(label: String, expected: Array, actual: Array) -> String:
	var common := mini(expected.size(), actual.size())
	for index in range(common):
		var reference: Array = expected[index]
		var observed: Array = actual[index]
		for column in range(mini(reference.size(), observed.size())):
			if not _equal(reference[column], observed[column]):
				return _report(label, index, "字段 %d" % column, expected, actual)
		if reference.size() != observed.size():
			return _report(label, index, "字段数不同", expected, actual)
	if expected.size() != actual.size():
		var reason := "缺少记录" if expected.size() > common else "多出记录"
		return _report(label, common, reason, expected, actual)
	return ""


static func _equal(reference: Variant, observed: Variant) -> bool:
	if reference is not float and reference is not int:
		return typeof(reference) == typeof(observed) and reference == observed
	if observed is not float and observed is not int:
		return false
	if reference == observed:
		return true
	var number := float(reference)
	if not is_finite(number) or number == floorf(number):
		return false
	# LuaJIT tostring 写入 14 位有效数字，最多舍入末位的一半。
	var unit := pow(10.0, floorf(log(absf(number)) / log(10.0)) - 13.0)
	return absf(number - float(observed)) <= unit * 0.5


static func _report(label: String, index: int, reason: String, expected: Array, actual: Array) -> String:
	var message := "%s[%d] %s" % [label, index, reason]
	if index > 0:
		message += "，前一条 %s" % JSON.stringify(expected[index - 1], "", true, true)
	message += "，预期 %s" % (JSON.stringify(expected[index], "", true, true) if index < expected.size() else "无")
	message += "，实测 %s" % (JSON.stringify(actual[index], "", true, true) if index < actual.size() else "无")
	return message
