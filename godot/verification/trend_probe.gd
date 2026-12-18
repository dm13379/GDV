extends RefCounted

const Session = preload("res://sim/session.gd")

var _draws: Array
var _cursor := 0
var _errors: Array[String] = []


static func bind(session: Session, source: String) -> void:
	var probe := new()
	probe._draws = JSON.parse_string(FileAccess.get_file_as_string(source.path_join("trends.json")))
	session.set_meta("trend_probe", probe)
	session.market.trends.draw = probe._draw


static func differences(session: Session) -> Array[String]:
	var probe: RefCounted = session.get_meta("trend_probe")
	if probe._draws.is_empty():
		probe._errors.append("未提供趋势抽样轨迹")
	elif probe._cursor < probe._draws.size():
		probe._errors.append("缺少趋势抽样，第 %d 次 %s" % [probe._cursor + 1, probe._draws[probe._cursor]])
	return probe._errors


func _draw(low: int, high: int, generated: int) -> int:
	var row: Array = _draws[_cursor] if _cursor < _draws.size() else []
	_cursor += 1
	if row.size() != 3 or row[0] != low or row[1] != high or row[2] < low or row[2] > high:
		_errors.append("趋势抽样第 %d 次，原版 %s，当前区间 [%d, %d]" % [_cursor, row, low, high])
		return generated
	return int(row[2])
