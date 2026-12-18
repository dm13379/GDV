extends RefCounted

enum Court { NONE, SCHEDULED, IMMINENT }

const MONTH := 20


static func initialize(c: Dictionary) -> void:
	c.merge({
		"suspicion": 0.0, "can_slander": true, "discovery_multiplier": 1.0,
		"player_action": "", "rival_action": "", "slander_cooldown": 0.0,
		"rival_court": Court.NONE, "player_court": false,
		"player_loss": 0.0, "rival_loss": 0.0,
		"knows_slander": false, "found_player": false, "discovered_at": -1.0,
		"player_successes": 0, "player_failures": 0,
		"rival_successes": 0, "rival_failures": 0,
	})


static func schedule(c: Dictionary, action: Dictionary, _funds: float) -> bool:
	if not c.player_action.is_empty():
		return false
	c.player_action = action.id
	return true


static func sue(c: Dictionary) -> bool:
	if not c.knows_slander or c.player_court:
		return false
	c.player_court = true
	c.rival_action = ""
	c.player_action = ""
	return true


static func can_reconsider(c: Dictionary, cfg: Dictionary) -> bool:
	return (c.player_loss >= 0 and c.rival_loss == 0
		or absf(c.player_loss - c.rival_loss) >= cfg.legalActionReconsiderReputationDifference)


static func provoke(c: Dictionary, cfg: Dictionary, anger: float, intimidation: float,
		relationship: float, day: float, rng: RandomNumberGenerator) -> void:
	c.anger = minf(200, c.anger + anger)
	c.intimidation = minf(200, c.intimidation + intimidation)
	c.relationship = clampf(c.relationship + relationship, -100, 100)
	if anger > 0:
		c.total_anger += anger
		c.restore_cooldown = ceili(c.restore_cooldown + anger * 3)
		if not c.threatened and c.threat_time < 0 and c.total_anger >= cfg.retaliationFactor:
			c.threat_time = day + rng.randi_range(1, 7)


static func _attempt(c: Dictionary, settings: Dictionary, actions: Dictionary,
		day: float, rng: RandomNumberGenerator) -> void:
	var retaliating: bool = c.found_player and c.discovered_at >= 0 and day < c.discovered_at + MONTH
	if not retaliating and (c.rival_court != Court.NONE or c.player_court
			or day <= c.slander_cooldown or not c.rival_action.is_empty()
			or c.anger < settings.minimumAnger):
		return
	var threshold: float = settings.chance + (c.anger - settings.minimumAnger) * settings.chancePerAnger
	threshold += c.intimidation * settings.chancePerIntimidation + c.suspicion * settings.chancePerSuspicion
	# 原版 attemptSlander 在小于等于阈值时放弃行动。
	if rng.randi_range(1, 100) <= threshold:
		return
	var candidates: Array[String] = []
	for action: Dictionary in actions.values():
		if not action.get("unusableByRivals", false) and c.funds - action.cost >= c.salaries * 8:
			candidates.append(action.id)
	if not candidates.is_empty():
		c.rival_action = candidates[rng.randi_range(0, candidates.size() - 1)]
		c.slander_cooldown = day + 2 * MONTH


static func _court(c: Dictionary, player: Dictionary, initiated_by_player: bool) -> Dictionary:
	# 原版先按全部损失计算赔偿，再根据对手掌握的证据裁定胜负。
	var payout := maxf(100000, absf(c.player_loss - c.rival_loss) * 250)
	var evidence: float = c.rival_loss if c.found_player else 0.0
	var verdict := signf(c.player_loss - evidence)
	if evidence == 0 and c.player_loss == 0:
		verdict = 1.0 if initiated_by_player else -1.0
	var amount := verdict * payout
	c.funds -= amount
	player.funds += amount
	var loss := 0.0
	if verdict > 0:
		loss = c.reputation * 0.3
		c.reputation -= loss
	elif verdict < 0:
		loss = player.reputation * 0.3
		player.reputation = maxf(0, player.reputation - loss)
	c.anger = 0.0
	c.player_loss = 0.0
	c.rival_loss = 0.0
	c.knows_slander = false
	return {"kind": "court", "amount": amount, "loss": loss, "player_filed": initiated_by_player}


static func success_chance(action: Dictionary, suspicion: float) -> float:
	return clampf(roundf(action.baseSuccessChance - suspicion * action.chanceDropPerSuspicion),
		action.minimumSuccessChance, 100)


static func discovery_chance(action: Dictionary, suspicion: float) -> float:
	return minf(100, roundf(action.baseAngerChance + action.angerChancePerSuspicion * suspicion))


static func _resolve(c: Dictionary, cfg: Dictionary, action: Dictionary, player: Dictionary,
		day: float, rng: RandomNumberGenerator, by_player: bool, events: Array[Dictionary]) -> void:
	var source := player if by_player else c
	var target := c if by_player else player
	var chance := success_chance(action, source.suspicion)
	var success := rng.randi_range(1, 100) <= chance
	var loss := 0.0
	if success:
		loss = maxf(rng.randi_range(action.reputationDrop[0], action.reputationDrop[1]),
			target.reputation * action.reputationPercentageDrop)
		target.reputation -= loss
		if by_player:
			c.rival_loss += loss
		else:
			player.reputation = maxf(0, player.reputation)
			c.player_loss += loss
	var discovery := discovery_chance(action, source.suspicion)
	if not by_player:
		discovery *= c.discovery_multiplier
	var found := rng.randi_range(1, 100) <= discovery
	source.suspicion = minf(150, source.suspicion + action.suspicionIncrease)
	if by_player:
		c.player_action = ""
		c["player_successes" if success else "player_failures"] += 1
		if found:
			provoke(c, cfg, action.angerChange, action.intimidationChange, action.relationshipChange, day, rng)
			if c.anger >= cfg.angerForLegalAction:
				if c.rival_court != Court.IMMINENT:
					c.rival_court = Court.SCHEDULED
					events.append({"kind": "court_scheduled", "amount": 0})
				c.rival_action = ""
			c.found_player = true
			c.slander_cooldown = 0.0
		if c.found_player:
			c.discovered_at = day
	else:
		c.rival_action = ""
		c["rival_successes" if success else "rival_failures"] += 1
		c.funds -= action.cost
		c.discovered_at = -1.0
		if found:
			c.knows_slander = true
			c.hostile = true
	events.append({"kind": "player_slander" if by_player else "rival_slander",
		"amount": 0, "action": action.id, "loss": loss, "success": success, "found": found})


static func on_week(c: Dictionary, cfg: Dictionary, actions: Dictionary, player: Dictionary,
		day: float, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if c.can_slander:
		_attempt(c, cfg.slander, actions, day, rng)
	if c.rival_court == Court.SCHEDULED:
		c.rival_court = Court.IMMINENT
		events.append({"kind": "court_dialogue", "amount": 0, "dialogue": cfg.legalActionDialogue})
	elif c.rival_court == Court.IMMINENT:
		events.append(_court(c, player, false))
		c.rival_court = Court.NONE
	elif c.player_court:
		events.append(_court(c, player, true))
		c.player_court = false
	if not c.player_action.is_empty():
		_resolve(c, cfg, actions[c.player_action], player, day, rng, true, events)
	if not c.rival_action.is_empty():
		_resolve(c, cfg, actions[c.rival_action], player, day, rng, false, events)
	return events
