extends RefCounted
# "stash" — сложить припасы в хижине, "unstash" — взять оттуда еду и дрова.
# Решает человек по памяти (h.known_stored), а берёт и кладёт по тому, что есть на деле.
const Balance = preload("res://simulation/balance.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")
const FOODS := ["dry_meat", "plants"]

static func build(h: Human, land: Land, _view: AgentView, _ctx: Dictionary) -> Array:
	if h.carried_stores() < 3.0 and h.wood < 2.0:
		return []
	# Не ходить зря: есть что положить и есть куда.
	var food := h.cache_food() < Balance.CACHE_FOOD_CAP and FOODS.any(func(item: String) -> bool: return h.inventory.amount_of(item) > 1.0)
	var wood := h.wood >= 2.0 and h.known_stored("wood") < Balance.CACHE_WOOD_CAP
	if not food and not wood:
		return []
	return _at_hut(h, land, "stash", "stores", 35.0)

static func build_take(h: Human, land: Land, view: AgentView, _ctx: Dictionary) -> Array:
	var hut := land.nearest_hut(h.pos)
	if hut == Vector2.INF:
		return []
	var own := h.cache_food() > 0.0 and _hungry_for_stores(h) and h.food < 60.0
	var other := h.cache_food() < 0.5 and _hungry_for_stores(h) and h.stores_memory.others_food(h.family) > 0.0 and h.food < take_below(h, view, hut)
	var food := own or other
	var wood := h.known_stored("wood") > 0.0 and _needs_wood(h, view)
	if not food and not wood:
		return []
	# Чужое берут неохотнее своего: тот же поступок, но стоит дешевле в выборе.
	var score := (20.0 if own else 10.0) + 100.0 * BodyNeeds.urgency_of(h, "food") if food else 25.0
	return _at_hut(h, land, "unstash", "food" if food else "wood", score)

# Ниже какой сытости этот человек решится взять из чужой кучи.
# У каждого свой порог: характер, обида на хозяев и есть ли они рядом.
static func take_below(h: Human, view: AgentView, hut: Vector2) -> float:
	var bar := Balance.TAKE_OTHER_FOOD - 15.0 * h.personality.agreeableness - 8.0 * h.personality.conscientiousness
	var grudge := 0.0
	var watched := false
	for key: String in h.hut_known:
		var family := WorldState.family_of_pile(key)
		if family != h.family:
			for other: Human in view.people_of(family):
				grudge = maxf(grudge, h.relationships.value(other.id, "resentment"))
	for other: Human in view.nearby_people(hut, Balance.HUT_SEE):
		if not other.dead and other.family != h.family:
			watched = true
	bar += 25.0 * grudge
	if watched:
		bar -= Balance.WATCHED_PENALTY
	return clampf(bar, 3.0, 45.0)

static func _hungry_for_stores(h: Human) -> bool:   # при себе почти ничего
	return h.carried_stores() + h.meat < Balance.UNSTASH_BELOW

# Поленницу не разбирают, пока костёр горит и на дворе не зима.
static func _needs_wood(h: Human, view: AgentView) -> bool:
	return h.wood < 0.5 and not h.is_stocking() and (h.season_now == 3 or view.remembered_fire() < 0.5)

static func _at_hut(h: Human, land: Land, verb: String, need: String, score: float) -> Array:
	var hut := land.nearest_hut(h.pos)
	if hut == Vector2.INF or not ActionChoice.same_bank(land, h.pos, hut):
		return []
	var stand := land.free_spot_near(hut + (h.pos - hut).normalized() * 3.4)
	var dist := h.pos.distance_to(stand)
	return [{verb = verb, need = need, cell = -1, thing_index = -1, target_kind = "", target_pos = hut,
		stand_pos = stand, dist_m = dist, benefit = 1.0, score = maxf(5.0, score - dist * 0.1)}]

static func start(h: Human, best: Dictionary, _view: AgentView, land: Land, _reach: Dictionary, cause: String) -> bool:
	return HumanActions.start_at_point(h, best.stand_pos, best.target_pos, best.verb, best.need, land, "ai", cause, float(best.score), 1.0)

static func work(h: Human, world: WorldState, _rng: RandomNumberGenerator, _fish_factor: float, land: Land, _active_land: Land) -> bool:
	var hut := land.nearest_hut(h.pos)
	var view := AgentView.new(h, world, land)
	view.remember_hut(hut)   # пришёл и увидел, что там есть
	if h.verb == "stash":
		for item: String in FOODS:   # немного еды остаётся с собой
			var room := maxf(0.0, Balance.CACHE_FOOD_CAP - h.cache_food())
			var moved := h.inventory.take_item(item, clampf(h.inventory.amount_of(item) - 1.0, 0.0, room))
			world.store_add(hut, item, moved, h.family)
			view.remember_hut(hut)
		if h.wood >= 2.0 and h.known_stored("wood") < Balance.CACHE_WOOD_CAP:
			world.store_add(hut, "wood", h.wood, h.family)
			h.wood = 0.0
	else:
		if _hungry_for_stores(h):
			_take_food(h, world, view, hut)
		if _needs_wood(h, view):
			h.wood += world.store_take(hut, "wood", 3.0, h.family)
	view.remember_hut(hut)
	h.finish_action(true)
	return false

# Одно действие: сначала своя куча; если пуста и человек решился — чужая.
static func _take_food(h: Human, world: WorldState, view: AgentView, hut: Vector2) -> void:
	var families: Array = [h.family]
	if h.food < take_below(h, view, hut):
		for key: String in world.stores:
			var family := WorldState.family_of_pile(key)
			if family != h.family and key == WorldState.pile_key(hut, family):
				families.append(family)
	for family: int in families:
		for item: String in FOODS:
			var got := world.store_take(hut, item, Balance.TAKE_FOOD, family)
			if got > 0.0:
				h.inventory.add_item(item, got)
				if family != h.family:
					h.plan.log.append({type = &"took", family = float(family), amount = got})
					_seen_taking(h, world, view.land, family)
				return

# Кто это видел, тот запомнил. Хозяева — крепче остальных.
static func _seen_taking(h: Human, world: WorldState, land: Land, family: int) -> void:
	for other in world.people:
		if other == h or other.dead or (other.phase == "do" and other.verb in ["rest", "sleep"]):
			continue
		if other.pos.distance_to(h.pos) > Balance.WITNESS_RANGE or not AgentView.new(other, world, land).can_see(h.pos):
			continue
		var owner: bool = other.family == family
		other.relationships.add(h.id, "resentment", Balance.THEFT_GRUDGE if owner else 0.0)
		other.relationships.add(h.id, "trust", -Balance.THEFT_DISTRUST * (1.0 if owner else 0.25))
		h.plan.log.append({type = &"seen_taking", by = float(other.id)})

