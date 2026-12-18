extends RefCounted

const Calendar = preload("res://sim/calendar.gd")
const Finance = preload("res://sim/finance.gd")
const Staff = preload("res://sim/staff.gd")
const Market = preload("res://sim/market.gd")
const Development = preload("res://sim/development.gd")
const Awards = preload("res://sim/business/awards.gd")
const WEIGHTS := {"software":1.0, "development":0.25, "management":0.33,
	"graphics":0.5, "sound":0.5, "concept":0.5, "writing":0.5}

var contracts := preload("res://sim/business/contracts.gd").new()
var expo := preload("res://sim/business/expo.gd").new()
var awards := Awards.new()
var events: Array[Dictionary] = []
var _clock: Calendar
var _finance: Finance
var _staff: Staff
var _market: Market
var _development: Development
var _rng: RandomNumberGenerator
var _start_year: int

func bind(clock: Calendar, finance: Finance, staff: Staff, market: Market,
		development: Development, rng: RandomNumberGenerator) -> void:
	_clock = clock
	_start_year = clock.year
	_finance = finance
	_staff = staff
	_market = market
	_development = development
	_rng = rng
	expo.bind(staff, development)
	development.started.connect(_started)
	development.published.connect(_published)
	development.cancelled.connect(_cancelled)
	market.sale.connect(_sale)

func _started(game: Dictionary) -> void:
	var offer := contracts.offer
	if offer.get("state") == "ready" and game.genre == offer.genre and is_equal_approx(game.scale, offer.scale):
		contracts.begin(str(game.id))
		flush_events()

func _published(game: Dictionary) -> void:
	contracts.release(str(game.id), game.rating, floori(_clock.time))
	flush_events()

func _cancelled(game: Dictionary) -> void:
	var id := str(game.id)
	contracts.publishing.erase(id)
	if contracts.projects.has(id):
		contracts.cancel(id, true)
		flush_events()

func _sale(id: String, amount: float, copies: int) -> void:
	if contracts.sale(id, amount, copies):
		# Market posted gross revenue. The publisher remits royalties separately.
		_finance.post(-amount, "game_projects")
		flush_events()

func _studio() -> Dictionary:
	var skill := 0.0
	for person: RefCounted in _staff.employees.values():
		for key: String in WEIGHTS:
			skill += person.skills.get(key, 0) * WEIGHTS[key]
	var games: Array[Dictionary] = []
	for game: Dictionary in _development.released.values():
		games.append({"genre":game.genre, "rating":game.rating, "scale":game.scale,
			"release_day":game.release_date})
	var scales: Array[float] = []
	for id: String in _market.platforms.licenses:
		if _market.platforms.active.has(id):
			scales.append(_market.platforms.max_scale(id))
	var progress := {}
	var active := _development.active
	if not active.is_empty():
		progress[str(active.id)] = clampf(float(active.finished_work) / active.required_work, 0, 1)
	return {"day":floori(_clock.time), "years":_clock.year - _start_year,
		"reputation":_market.reputation, "employees":_staff.employees.size(),
		"games":games, "busy":not active.is_empty(), "skill":skill,
		"has_engine":not _development.engines.owned.is_empty(),
		"max_scale":_market.platforms.max_game_scale(), "platform_scales":scales,
		"progress":progress, "trends":_market.trends.genres}

func on_day() -> void:
	contracts.day(_studio())
	expo.on_day(_clock.time, _market.reputation, _market.platforms.max_game_scale(),
		_clock.time >= Calendar.date_time(2000, 5))
	flush_events()

func on_week() -> void:
	contracts.week()
	for id: String in contracts.projects.keys():
		if _market.products.has(int(id)) and not _market.products[int(id)].active:
			contracts.off_market(id)
	flush_events()

func on_month() -> void:
	contracts.month(_studio(), _rng)
	expo.on_month(_clock.year, _clock.month, _clock.time, _rng)
	var entrants: Array[Dictionary] = []
	if _clock.month == 12 and _clock.year >= 1998:
		for id: String in _market.rivals.companies:
			for game: Dictionary in _market.rivals.companies[id].games:
				if game.year == _clock.year:
					entrants.append(_nominee(game, id, game.year))
	var result := awards.on_month(_clock.year, _clock.month, _market.platforms.max_game_scale(), entrants)
	if not result.is_empty():
		_market.reputation += result.player_reputation
		for id: String in result.rival_reputation:
			if _market.rivals.companies.has(id):
				_market.rivals.companies[id].reputation += result.rival_reputation[id]
		events.append({"kind":"awards", "result":result})
	flush_events()

func _nominee(game: Dictionary, company: String, year: int) -> Dictionary:
	return {"name":game.name, "company":company, "genre":game.genre, "year":year,
		"rating":game.get("real_rating", game.rating), "review_rating":game.rating, "scale":game.scale}

func register_awards(id: int, speech: Array = Awards.DEFAULT_SPEECH) -> bool:
	if not _development.released.has(id):
		return false
	var game: Dictionary = _development.released[id]
	var year := Calendar.BASE_YEAR + floori(float(game.release_date) / Calendar.DAYS_IN_YEAR)
	return awards.register(_nominee(game, "player", year), speech)

func respond_contract(accept: bool) -> bool:
	var changed := contracts.respond(accept)
	flush_events()
	return changed

func request_publishing(id: int, publisher: String) -> bool:
	if _development.active.get("id") != id:
		return false
	return contracts.request_publishing(str(id), publisher, _development.active.scale, _rng)

func respond_publishing(id: int, accept: bool) -> bool:
	var changed := contracts.respond_publishing(str(id), accept)
	flush_events()
	return changed

func book_expo(id: String, booth: int, games: Array, employees: Array) -> bool:
	if not expo.available(_clock.year, _clock.month).has(id):
		return false
	var previous: int = expo.bookings.get(id, {}).get("paid", 0)
	if expo.fee(id, booth, employees.size()) > _finance.funds + previous:
		return false
	var changed := expo.book(id, booth, games, employees, _clock.year, _clock.month, _clock.time)
	flush_events()
	return changed

func cancel_expo(id: String) -> bool:
	var changed := expo.cancel(id)
	flush_events()
	return changed

func flush_events() -> void:
	var pending := contracts.drain_events()
	pending.append_array(expo.drain_events())
	for event: Dictionary in pending:
		var amount := float(event.get("money", 0))
		if amount != 0:
			var category := "marketing" if event.kind.begins_with("expo_") else "contracts"
			if event.kind in ["shortfall", "cancelled"]:
				category = "penalties"
			_finance.post(amount, category)
		_market.reputation += event.get("reputation", 0)
		if event.get("popularity", 0) != 0:
			var id := int(event.project_id)
			var game: Dictionary = _development.released.get(id, _development.active)
			if game.get("id") == id:
				game.popularity += event.popularity
		events.append(event)

func snapshot() -> Dictionary:
	return {"contracts":contracts.snapshot(), "expo":expo.snapshot(), "awards":awards.snapshot(),
		"start_year":_start_year, "events":events.duplicate(true)}

func restore(data: Dictionary) -> void:
	contracts.restore(data.contracts)
	expo.restore(data.expo)
	awards.restore(data.awards)
	_start_year = data.start_year
	events.assign(data.events)
