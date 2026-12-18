extends RefCounted

const Session = preload("res://sim/session.gd")

var _expected: Array = []
var _cursor := 0
var _inputs: Array[String] = []
var _errors: Array[String] = []


static func bind(session: Session, source: String) -> void:
	var probe := new()
	probe._expected = JSON.parse_string(FileAccess.get_file_as_string(source.path_join("bribes.json")))
	session.set_meta("rival_probe", probe)
	session.market.rivals.bribe_draw = probe._draw
	session.market.rivals.bribe_checked.connect(probe._observe)


static func differences(session: Session) -> Array[String]:
	var probe: RefCounted = session.get_meta("rival_probe")
	if probe._expected.is_empty():
		probe._errors.append("未提供竞争公司媒体曝光轨迹")
	elif probe._cursor < probe._expected.size():
		probe._errors.append("缺少月度媒体检查 " + str(probe._expected[probe._cursor]))
	return probe._errors


func _draw(day: float, id: String, kind: String, generated: Variant) -> Variant:
	_inputs.append(kind)
	if _cursor < _expected.size():
		var row: Dictionary = _expected[_cursor]
		if row.company_id == id and absf(row.day - day) < 1e-9 and row[kind] != null:
			return int(row[kind]) if kind == "reviewer_index" else float(row[kind])
	_errors.append("媒体抽样与基线不符，第 %d 行，日 %.12f，公司 %s，输入 %s" % [_cursor + 1, day, id, kind])
	return generated


func _observe(day: float, id: String, project: bool, already_revealed: bool, reviewer: String,
		known: bool, before: float, after: float, revealed: bool) -> void:
	if _cursor >= _expected.size():
		_errors.append("多余的月度媒体检查，日 %.12f，公司 %s" % [day, id])
	else:
		var row: Dictionary = _expected[_cursor]
		var draws: Array[String] = []
		if row.reviewer_index != null:
			draws.append("reviewer_index")
		if row.roll != null:
			draws.append("roll")
		var observed := {"company_id": id, "project": project, "already_revealed": already_revealed,
			"reviewer_id": reviewer, "player_known": known, "before": before, "after": after, "revealed": revealed}
		for key: String in observed:
			if observed[key] != row[key]:
				_errors.append("媒体曝光第 %d 行，日 %.12f，公司 %s，%s 预期 %s，实际 %s，抽样 %s" %
					[_cursor + 1, day, id, key, row[key], observed[key], row.roll])
		if absf(row.day - day) >= 1e-9 or draws != _inputs:
			_errors.append("媒体检查第 %d 行，预期 %.12f %s，实际 %.12f %s" %
				[_cursor + 1, row.day, draws, day, _inputs])
	_cursor += 1
	_inputs.clear()
