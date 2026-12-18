extends RefCounted

signal popup_requested(title: String, body: String)

const Calendar := preload("res://sim/calendar.gd")
const Staff := preload("res://sim/staff.gd")
const Employee := preload("res://sim/staff/employee.gd")
const Development := preload("res://sim/development.gd")
const Catalog := preload("res://sim/development/catalog.gd")
const Features := preload("res://sim/development/engines/catalog.gd").FEATURES
const HIRE := "have_n_employees"
const REVIEW := "create_game_with_rating"
const TECH := "implement_n_features_in_engine"

var tracking := false
var active: bool:
	get:
		return not _kind.is_empty()
var _kind := ""
var _previous := ""
var _year: int
var _start: int
var _target: int
var _duration: int
var _months: int
var _category: String
var _subject: String
var _implemented: Dictionary = {}
var _clock: Calendar
var _staff: Staff
var _development: Development
var _rng: RandomNumberGenerator


func bind(clock: Calendar, staff: Staff, development: Development, rng: RandomNumberGenerator) -> void:
	_clock = clock
	_staff = staff
	_development = development
	_rng = rng
	clock.new_month.connect(_month)
	clock.new_year.connect(_year_changed)
	development.market.reviewed.connect(_reviewed)
	development.engines.completed.connect(_engine)


func start() -> void:
	# 原版 game.startNewGame 在 game.setGametype 和招募初始员工之前抽取首个目标。
	tracking = false
	_previous = ""
	_choose(Calendar.BASE_YEAR, 1, 0)


func _year_changed() -> void:
	_choose(_clock.year, _clock.month, _staff.employees.size())


func _choose(year: int, month: int, employees: int) -> void:
	_year = year
	_start = Calendar.date_time(year, month)
	_implemented.clear()
	_months = 0
	var finish := Calendar.date_time(year, mini(12, month + _rng.randi_range(2, 4)))
	var available := 0
	for feature: Dictionary in Features.values():
		if feature.taskID == "engine_task" and feature.has("releaseDate"):
			var date := Calendar.date_time(feature.releaseDate.year, feature.releaseDate.month)
			if _start <= date and date <= finish:
				available += 1
	var candidates := [HIRE, REVIEW]
	if available > 0:
		candidates.append(TECH)
	candidates.erase(_previous)
	_kind = candidates[_rng.randi_range(0, candidates.size() - 1)]
	_previous = _kind
	match _kind:
		HIRE:
			_target = ceili((employees + _rng.randi_range(5, 10)) / 5.0) * 5
			_duration = _rng.randi_range(3, 9)
		REVIEW:
			var highest := 0.0
			var count := 0
			for game: Dictionary in _development.released.values():
				if game.real_rating > highest:
					highest = game.real_rating
					count = 1
				elif game.real_rating == highest:
					count += 1
			_category = "theme" if _rng.randi_range(1, 2) == 1 else "genre"
			var choices := Catalog.THEMES.keys() if _category == "theme" else Catalog.GENRES.keys()
			_subject = choices[_rng.randi_range(0, choices.size() - 1)]
			var minimum := clampf(highest + 2.0, 5.0, 9.0)
			_target = floori(minimum + _rng.randi_range(0, floori(minf(9.0, minimum + count) - minimum)))
		TECH:
			_target = maxi(1, available - _rng.randi_range(1, 2))


func _month() -> void:
	if _kind != HIRE:
		return
	if _staff.employees.size() >= _target:
		_months += 1
		if _months >= _duration:
			_finish(ceili(clampf(_target * 0.025 + _duration * (1.5 / 9.0), 1.0, 3.0)))
	elif _duration > 12 - (_clock.month + _months):
		_kind = ""


func _reviewed(game: Dictionary, rating: float) -> void:
	if _kind == REVIEW and game.year == _year and game[_category] == _subject and rating >= _target:
		_finish(ceili(maxf(1, 3.0 * (_target - 5) / 4.0)))


func _engine(title: String, mode: String) -> void:
	if _kind != TECH or mode == "engine_revamp":
		return
	var engine: Dictionary = _development.engines.owned[title]
	if engine.get("licensed", false):
		return
	for id: String in engine.features:
		var feature: Dictionary = Features[id]
		if feature.taskID == "engine_task" and feature.has("releaseDate"):
			var date: Dictionary = feature.releaseDate
			if Calendar.date_time(date.year, date.month) > _start:
				_implemented[id] = true
	if _implemented.size() >= _target:
		_finish(1)


func _finish(levels: int) -> void:
	for person: Employee in _staff.employees.values():
		var main: String = Employee.Recruitment.MAIN_SKILL.get(person.role, "")
		var level: int = person.skills.get(main, 0)
		for index in levels:
			var skill := main
			if main.is_empty():
				for candidate: String in Employee.Recruitment.MAIN_SKILL.values():
					if skill.is_empty() or person.skills[candidate] < level:
						skill = candidate
						level = person.skills[candidate]
			person.increase_skill(skill, maxf(500, Employee.required_experience(level)))
			level += 1
	var reward := tr("YEARLY_GOAL_REWARD_LEVELS" if levels > 1 else "YEARLY_GOAL_REWARD_LEVEL")
	var body := tr("YEARLY_GOAL_ACHIEVED_DESCRIPTION") + "\n" + tr("YEARLY_GOAL_THOROUGH").replace("GOAL", _title())
	_kind = ""
	popup_requested.emit(tr("YEARLY_GOAL_ACHIEVED_TITLE"), body + "\n" + reward.replace("LEVEL", str(levels)))


func _title() -> String:
	match _kind:
		HIRE:
			return tr("HAVE_N_EMPLOYEES_GOAL_DESCRIPTION").replace("COUNT", str(_target)).replace("MONTHS", str(_duration))
		REVIEW:
			var subject := tr("THEME_GOAL_CREATION_TYPE").replace("THEME", Catalog.THEMES[_subject].display) if _category == "theme" else tr("GENRE_GOAL_CREATION_TYPE").replace("GENRE", Catalog.GENRES[_subject].display)
			return tr("GAME_CREATION_GOAL_BASE_TEXT").replace("TYPE", subject).replace("RATING", str(_target))
		TECH:
			return tr("IMPLEMENT_N_FEATURES_INTO_ENGINE_DESCRIPTION").replace("COUNT", str(_target))
	return ""


func text() -> String:
	var progress := ""
	match _kind:
		HIRE:
			progress = tr("HAVE_N_EMPLOYEES_PROGRESS_TEXT").replace("CUR_EMPLOYEES", str(_staff.employees.size())).replace("REQUIRED_EMPLOYEES", str(_target)).replace("MONTHS_PASSED", str(_months)).replace("REQUIRED_MONTHS", str(_duration))
		TECH:
			progress = tr("IMPLEMENT_N_FEATURES_INTO_ENGINE_PROGRESS_TEXT").replace("IMPLEMENTED", str(_implemented.size())).replace("REQUIRED", str(_target))
	return _title() + progress


func snapshot() -> Dictionary:
	return {"tracking": tracking, "kind": _kind, "previous": _previous, "year": _year, "start": _start,
		"target": _target, "duration": _duration, "months": _months, "category": _category,
		"subject": _subject, "implemented": _implemented.duplicate()}


func restore(data: Dictionary) -> void:
	tracking = data.tracking
	_kind = data.kind
	_previous = data.previous
	_year = data.year
	_start = data.start
	_target = data.target
	_duration = data.duration
	_months = data.months
	_category = data.category
	_subject = data.subject
	_implemented = data.implemented.duplicate()
