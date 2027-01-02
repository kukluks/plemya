class_name ActionChoice extends RefCounted

const ActionUtility = preload("res://simulation/people/components/action_utility.gd")

const PersonalityInfluence = preload("res://simulation/people/components/personality_influence.gd")
const Balance = preload("res://simulation/balance.gd")
const CauseExplainer = preload("res://simulation/people/cause_explainer.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")
const Registry = preload("res://simulation/actions/registry.gd")
const CandidateBuilder = preload("res://simulation/people/candidate_builder.gd")
const Planner = preload("res://simulation/plans/planner.gd")
# Выбор дела. Человек смотрит на свои нужды и выбирает то, что сейчас нужнее
# и выгоднее. Просто так, без причины, он ничего не меняет: старое дело
# получает прибавку за привычку. Причина поменять дело — нужда стала сильнее,
# идти далеко дорого, а если устал, замёрз или болит, то и вовсе не до дел.

# Свободный человек думает, что ему делать. Сюда же приходит намерение игрока:
# оно исполняется точно так же, как собственное решение человека.
const Sit = preload("res://simulation/actions/sit.gd")
const Sleep = preload("res://simulation/actions/sleep.gd")

static func decide(h: Human, land: Land, view: AgentView, rng: RandomNumberGenerator, season := 0, fish_factor := 1.0) -> void:
	var built := CandidateBuilder.build(h, land, view, season, fish_factor)
	var candidates: Array[Dictionary] = built.candidates
	var reach: Dictionary = built.reach

	for option in candidates:
		option["base_score"] = float(option.get("score", 0.0))
		option["score"] = PersonalityInfluence.evaluate(h, option)
		option["personality_score"] = option["score"]
		option["score"] = ActionUtility.evaluate(h, option)

	var preserve_routes := false
	for option in candidates:
		if option.get("verb", "") == "butcher" or option.get("hut", false):
			preserve_routes = true
			break
	if preserve_routes:
		for option in candidates:
			var route_cell := int(option.get("cell", -1))
			if route_cell >= 0 and not option.has("path"):
				option["path"] = land.build_path(reach, route_cell, h.pos)
	# Есть цель — выбираем только среди шагов плана. Нет — свободно, как раньше.
	if Sleep.wanted(h) and Sleep.begin(h, land):
		return
	if _head_home(h, land):
		return
	var planned: Array = Planner.choose(h, view, candidates)
	_remember_options(h, candidates)
	var started := false
	if h.thirst < Balance.RIVER_THIRST and not candidates.any(func(c: Dictionary) -> bool: return c.get("verb", "") == "drink") and _head_to_river(h, land):
		return
	while not started:
		var pool: Array = planned if not planned.is_empty() else candidates
		var best: Dictionary = {}
		if Balance.SATISFICING_ENABLED:
			for cand in pool:
				if float(cand.get("score", 0.0)) >= Balance.GOOD_ENOUGH:
					best = cand
					break
			if best.is_empty():
				for cand in pool:
					if best.is_empty() or float(cand.score) > float(best.score):
						best = cand
		else:
			for cand in pool:
				if best.is_empty() or float(cand.score) > float(best.score):
					best = cand
		if best.is_empty() or float(best.get("score", 0.0)) < Balance.MIN_MEANINGFUL_SCORE:
			h.plan.clear()
			var cause := "всё не так плохо, можно просто побродить"
			if BodyNeeds.discomfort(h) > Balance.DISCOMFORT_THRESHOLD:
				cause = "устал или замёрз: далеко идти не будет"
			if BodyNeeds.discomfort(h) > Balance.DISCOMFORT_THRESHOLD or not Sit.begin(h, land, rng):
				HumanActions.start_wander(h, land, rng, "ai", cause)
			started = true
		elif Registry.MODULES.get(str(best.get("verb", ""))).has_method("start"):
			if Registry.MODULES[str(best.verb)].start(h, best, view, land, reach, CauseExplainer.cause_for(h, best)):
				started = true
				h.plan.running = not planned.is_empty()
			else:
				planned.erase(best)
				candidates.erase(best)   # туша пропала или до цели не дойти — следующее дело
		else:
			h.plan.running = not planned.is_empty()
			HumanActions.start_candidate(h, best, reach, land, "ai", CauseExplainer.cause_for(h, best))
			started = true

# Воды рядом не нашлось: где река, человек знает — идёт к своему берегу.
static func _head_to_river(h: Human, land: Land) -> bool:
	var side := 1.0 if h.pos.x >= land.river_x(h.pos.y) else -1.0
	var bank := land.free_spot_near(AnimalWorld.bank_point(land, h.pos.y, side))
	if h.pos.distance_to(bank) < Balance.RIVER_NEAR:
		return false
	# Далеко идёт отрезками: весь путь разом не проложить.
	for leg: float in [150.0, 90.0, 40.0]:
		var spot := land.free_spot_near(h.pos.move_toward(bank, leg))
		if HumanActions.start_at_point(h, spot, spot, "wander", "thirst", land, "ai", "пить хочется: идёт к реке", 50.0, 1.0):
			h.plan.clear()
			return true
	return false

# Лучший вариант каждого дела — чтобы потом показать, из чего он выбирал.
static func _remember_options(h: Human, candidates: Array) -> void:
	var best := {}
	for option in candidates:
		var verb := str(option.get("verb", ""))
		best[verb] = maxf(float(best.get(verb, 0.0)), float(option.get("score", 0.0)))
	h.considered = best.keys().map(func(verb: String) -> Dictionary: return {verb = verb, score = best[verb]})
	h.considered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)

# Ближайшее достижимое место под нужду: у воды, у куста со ягодами, у костра.
# Если куст уже пустой, дела «есть» тут просто не появится — это и есть причина
# пойти куда-то ещё, а не упрямо стоять у пустого куста.

static func make_candidate(h: Human, reach: Dictionary, act: String, need: String, land: Land, view: AgentView, ignore_threshold: bool, amounts: Array = []) -> Dictionary:
	return CandidateBuilder.make_candidate(h, reach, act, need, land, view, ignore_threshold, amounts)

static func same_bank(land: Land, a: Vector2, b: Vector2) -> bool:
	return signf(a.x - land.river_x(a.y)) == signf(b.x - land.river_x(b.y))

# Замёрз вдали от стоянки — сначала вернуться, отрезок за отрезком.
static func _head_home(h: Human, land: Land) -> bool:
	if h.warmth >= 8.0 or h.thirst < 15.0 or land.from_fire(h.pos) <= Balance.LOST_DISTANCE:
		return false
	var fire := Vector2.INF
	for i in land.fire_indices:
		var p: Vector2 = land.things[i].pos
		if fire == Vector2.INF or h.pos.distance_to(p) < h.pos.distance_to(fire):
			fire = p
	for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var point := land.free_spot_near(h.pos + (fire - h.pos).normalized().rotated(turn) * Balance.HOME_LEG)
		if HumanActions.start_at_point(h, point, fire, "go_to", "warmth", land, "ai", "замёрз: домой к костру", 100.0, 1.0):
			h.plan.clear()
			return true
	return false
