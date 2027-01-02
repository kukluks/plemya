extends RefCounted
# "ask" — попросить еды у того, кого видишь. "give" — самому отдать долг.
# Здесь же то, как поступки меняют отношения.
const Balance = preload("res://simulation/balance.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")
const FOODS := ["dry_meat", "plants"]

static func build_ask(h: Human, land: Land, view: AgentView, _ctx: Dictionary) -> Array:
	if h.food >= Balance.ASK_FOOD or h.carried_stores() + h.meat >= Balance.UNSTASH_BELOW or h.cache_food() >= 0.5:
		return []
	var best: Human = null
	var best_value := 0.0
	for other: Human in view.nearby_people(h.pos, Balance.ASK_RANGE):
		if other.dead or other.verb == "sleep" and other.phase == "do" or not ActionChoice.same_bank(land, h.pos, other.pos):
			continue
		var grudge := h.relationships.value(other.id, "resentment")
		if grudge > Balance.TOO_ANGRY_TO_ASK or _refused_today(h, other.id):
			continue
		# Идут к тому, кому доверяют, а не просто к ближайшему.
		var worth := 30.0 * (h.relationships.value(other.id, "trust") - grudge) + (20.0 if other.family == h.family else 0.0) - h.pos.distance_to(other.pos) * 0.3
		if best == null or worth > best_value:
			best = other
			best_value = worth
	if best == null:
		return []
	return _to_person(h, land, best, "ask", "food", 25.0 + 100.0 * BodyNeeds.urgency_of(h, "food"))

# «Ты меня кормил той зимой»: сытый с излишком несёт еду тому, к кому привязан.
static func build_give(h: Human, land: Land, view: AgentView, _ctx: Dictionary) -> Array:
	# Долг вспоминают в голодную пору, зимой.
	if h.season_now != 3 or h.food < Balance.REPAY_FOOD or h.carried_stores() < Balance.REPAY_STORES:
		return []
	for other: Human in view.nearby_people(h.pos, Balance.ASK_RANGE):
		if other.dead or h.relationships.value(other.id, "debt") < Balance.REPAY_DEBT or not ActionChoice.same_bank(land, h.pos, other.pos):
			continue
		var key := "gave:%d" % other.id
		if h.memory.facts.has(key) and h.age_ticks - int(h.memory.facts[key][1]) < WorldTime.TICKS_PER_DAY:
			continue
		return _to_person(h, land, other, "give", "give", 20.0)
	return []

static func _refused_today(h: Human, other: int) -> bool:
	var key := "refused:%d" % other
	return h.memory.facts.has(key) and h.age_ticks - int(h.memory.facts[key][1]) < WorldTime.TICKS_PER_DAY

static func _to_person(h: Human, land: Land, other: Human, verb: String, need: String, score: float) -> Array:
	var stand := land.free_spot_near(other.pos + (h.pos - other.pos).normalized() * 1.5)
	var dist := h.pos.distance_to(stand)
	return [{verb = verb, need = need, cell = -1, thing_index = -1, target_kind = "", target_pos = other.pos,
		stand_pos = stand, dist_m = dist, benefit = 1.0, person = other.id, score = maxf(5.0, score - dist * 0.1)}]

static func start(h: Human, best: Dictionary, _view: AgentView, land: Land, _reach: Dictionary, cause: String) -> bool:
	if not HumanActions.start_at_point(h, best.stand_pos, best.target_pos, best.verb, best.need, land, "ai", cause, float(best.score), 1.0):
		return false
	h.person_id = int(best.get("person", -1))
	h.memory.forget("follow:%d" % h.person_id)
	return true

static func work(h: Human, world: WorldState, _rng: RandomNumberGenerator, _fish_factor: float, land: Land, _active_land: Land) -> bool:
	var view := AgentView.new(h, world, land)
	var other := view.person_by_id(h.person_id)
	if other == null or other.dead:
		h.finish_action(false)
		return false
	if h.pos.distance_to(other.pos) > Balance.TALK_REACH:
		return _follow(h, other, view, land)
	var done := false
	if h.verb == "ask":
		var got := give(other, h)   # решает тот, кого просят, по своим делам
		done = got > 0.0
		if done:
			_remember_gift(other, h)
			h.relationships.add(other.id, "debt", got * Balance.DEBT_PER_FOOD)
			h.plan.log.append({type = &"gift", from = float(other.id), amount = got})
		else:
			h.memory.remember("refused:%d" % other.id, 1.0, h.age_ticks)
			h.relationships.add(other.id, "resentment", Balance.REFUSAL_GRUDGE * (2.0 if other.family == h.family else 1.0))
			h.plan.log.append({type = &"refused", from = float(other.id)})
	else:
		var given := give(h, other)
		done = given > 0.0
		h.memory.remember("gave:%d" % other.id, 1.0, h.age_ticks)
		if done:
			# Возврат гасит долг и не делает должником того, кому вернули.
			h.relationships.add(other.id, "debt", -given * Balance.DEBT_PER_FOOD)
			other.relationships.add(h.id, "trust", Balance.GIFT_TRUST)
			h.plan.log.append({type = &"gave", to = float(other.id), amount = given})
	h.finish_action(done)
	return false

# Человек отошёл. Пока его видно, идём следом, но не бесконечно.
static func _follow(h: Human, other: Human, view: AgentView, land: Land) -> bool:
	var key := "follow:%d" % other.id
	var tries := h.memory.recall(key, h.age_ticks, 0.0)
	var target := h.person_id
	if tries < Balance.FOLLOW_TRIES and view.can_see(other.pos) and h.pos.distance_to(other.pos) <= Balance.ASK_RANGE:
		var spot := land.free_spot_near(other.pos + (h.pos - other.pos).normalized() * 1.5)
		if HumanActions.start_at_point(h, spot, other.pos, h.verb, h.need_name, land, h.source, h.why, 50.0, 1.0):
			h.person_id = target
			h.memory.remember(key, tries + 1.0, h.age_ticks)
			return false
	h.finish_action(false)
	return false

static func _remember_gift(giver: Human, taker: Human) -> void:
	taker.relationships.add(giver.id, "trust", Balance.GIFT_TRUST)
	taker.relationships.add(giver.id, "attachment", Balance.GIFT_ATTACHMENT)
	# Дар смягчает обиду, но ниже нуля она не опускается.
	taker.relationships.add(giver.id, "resentment", -minf(Balance.GIFT_TRUST, maxf(0.0, taker.relationships.value(giver.id, "resentment"))))
	giver.relationships.add(taker.id, "attachment", Balance.GIFT_ATTACHMENT * 0.3)

# Отдать часть того, что при себе. Возвращает, сколько отдано; 0 — отказ.
static func give(giver: Human, taker: Human) -> float:
	if giver.food < willing_above(giver, taker):
		return 0.0
	var given := 0.0
	for item: String in FOODS:
		var spare := minf(giver.carried_stores() - Balance.KEEP_FOOD, giver.inventory.amount_of(item))
		var part := giver.inventory.take_item(item, clampf(Balance.GIFT_FOOD - given, 0.0, maxf(0.0, spare)))
		if part > 0.0:
			taker.inventory.add_item(item, part)
			given += part
	return given

# Насколько сытым надо быть, чтобы поделиться именно с этим человеком.
static func willing_above(giver: Human, taker: Human) -> float:
	var bar := Balance.GIVE_KIN_FOOD if giver.family == taker.family else Balance.GIVE_STRANGER_FOOD
	bar -= 15.0 * giver.personality.agreeableness
	bar -= 30.0 * giver.relationships.value(taker.id, "attachment") + 20.0 * giver.relationships.value(taker.id, "trust")
	bar += 40.0 * giver.relationships.value(taker.id, "resentment")
	bar -= 30.0 * giver.relationships.value(taker.id, "debt")   # «ты меня кормил»
	return clampf(bar, 15.0, 95.0)
