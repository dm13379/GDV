extends RefCounted

signal time_set(value: float)
signal speed_changed(value: int)
signal timeline_paused
signal timeline_resumed
signal new_day
signal new_week
signal new_month
signal new_year
signal step(delta: float)
signal new_timeline
signal post_update(delta: float, simulated: float)

const BASE_YEAR := 1988
const DAYS_IN_WEEK := 5
const WEEKS_IN_MONTH := 4
const MONTHS_IN_YEAR := 12
const DAYS_IN_MONTH := DAYS_IN_WEEK * WEEKS_IN_MONTH
const DAYS_IN_YEAR := DAYS_IN_MONTH * MONTHS_IN_YEAR

var time := 0.0
var day := 0
var week := 0
var month := 1
var year := BASE_YEAR
var speed := 1
var paused := false
var can_adjust_speed := true
var timescale := 0.75
var time_played := 0.0
var passed_time := 0.0
var simulated_time := 0.0
var time_delta := 0.0
var real_speed := 0
var _reset_speed := -1
var _interrupted := false


static func date_time(target_year: int, target_month: int) -> int:
	return (target_year - BASE_YEAR) * DAYS_IN_YEAR + (target_month - 1) * DAYS_IN_MONTH


func set_time(value: float) -> void:
	time = value
	_update_date()
	time_set.emit(value)


func _update_date() -> void:
	# Exact week and month boundaries can yield day 0 and week 0.
	day = ceili(time - floorf(time / DAYS_IN_WEEK) * DAYS_IN_WEEK)
	week = ceili(time / DAYS_IN_WEEK - floorf(time / DAYS_IN_MONTH) * WEEKS_IN_MONTH)
	month = maxi(1, ceili((time - floorf(time / DAYS_IN_YEAR) * DAYS_IN_YEAR) / DAYS_IN_MONTH))
	year = floori(BASE_YEAR + time / DAYS_IN_YEAR)


func set_speed(value: int) -> void:
	speed = 0 if value > 0 and value == speed else value
	speed_changed.emit(speed)


func pause(reset_speed: int = -1) -> void:
	paused = true
	_reset_speed = reset_speed
	timeline_paused.emit()


func resume() -> void:
	paused = false
	if _reset_speed >= 0:
		set_speed(_reset_speed)
		_reset_speed = -1
	timeline_resumed.emit()


func break_iteration() -> void:
	_interrupted = true


func advance(delta: float) -> void:
	time_played += delta
	real_speed = 0 if paused else speed
	if paused:
		return
	_interrupted = false
	var previous_time := time
	if speed > 0:
		passed_time += delta
	var increment := delta * timescale
	var completed := 0
	for index in range(speed):
		var previous_day := day
		var previous_week := week
		var previous_month := month
		var previous_year := year
		var changed := false
		time += increment
		_update_date()
		if day != previous_day:
			new_day.emit()
			changed = true
		if week != previous_week:
			new_week.emit()
			changed = true
		if month != previous_month:
			new_month.emit()
			changed = true
		if year != previous_year:
			new_year.emit()
			changed = true
		step.emit(delta)
		if changed:
			new_timeline.emit()
		completed += 1
		if _interrupted:
			break
	simulated_time = delta * completed
	post_update.emit(delta, simulated_time)
	time_delta = time - previous_time


func snapshot() -> Dictionary:
	return {
		"time": time,
		"speed": speed,
		"paused": paused,
		"reset_speed": _reset_speed,
		"can_adjust_speed": can_adjust_speed,
		"timescale": timescale,
		"time_played": time_played,
		"passed_time": passed_time,
		"simulated_time": simulated_time,
		"time_delta": time_delta,
		"real_speed": real_speed,
	}


func restore(data: Dictionary) -> void:
	time = data.time
	_update_date()
	speed = data.speed
	paused = data.paused
	_reset_speed = data.reset_speed
	can_adjust_speed = data.can_adjust_speed
	timescale = data.timescale
	time_played = data.time_played
	passed_time = data.passed_time
	simulated_time = data.simulated_time
	time_delta = data.time_delta
	real_speed = data.real_speed
