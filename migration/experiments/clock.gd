extends RefCounted

signal dispatched(event: String)

const PERIODS: Array[String] = ["day", "week", "month", "year"]
const SPEED := 3
const FRAME := 1.0 / 48.0
const STEP := FRAME * 0.75

var _trace: Array[String] = []


func run() -> Dictionary:
	dispatched.connect(_observe)
	var results: Dictionary = {}
	for boundary: int in [20, 240]:
		var start: float = boundary - STEP
		var direct := _advance(start, SPEED, _observe)
		var synchronous := _advance(start, SPEED, dispatched.emit)
		var merged := _advance(start, 1, _observe)
		results[str(boundary)] = {
			"start": start,
			"frame_seconds": FRAME,
			"speed": SPEED,
			"direct": direct,
			"signal": synchronous,
			"merged": merged,
			"signal_matches_direct": synchronous == direct,
			"merged_matches_direct": merged == direct,
		}
	dispatched.disconnect(_observe)
	return results


func _observe(event: String) -> void:
	_trace.append(event)


func _advance(start: float, steps: int, dispatch: Callable) -> Dictionary:
	_trace = []
	var time := start
	var changes := 0
	for index: int in steps:
		var previous := _calendar(time)
		time += STEP * SPEED / steps
		var current := _calendar(time)
		for period: int in PERIODS.size():
			if previous[period] != current[period]:
				dispatch.call(PERIODS[period])
				changes += 1
		_trace.append("studio.update")
		if previous != current:
			dispatch.call("new_timeline")
	_trace.append("studio.postTimelineUpdate")
	return {"time": time, "changes": changes, "trace": _trace}


# timeline.lua 的日和周在整周和整月边界会取零。
func _calendar(time: float) -> Vector4i:
	return Vector4i(
		ceili(time - floorf(time / 5.0) * 5.0),
		ceili(time / 5.0 - floorf(time / 20.0) * 4.0),
		maxi(1, ceili((time - floorf(time / 240.0) * 240.0) / 20.0)),
		floori(1988.0 + time / 240.0)
	)
