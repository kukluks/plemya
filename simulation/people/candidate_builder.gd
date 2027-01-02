extends RefCounted
# Build candidates: iterates ACTIONS from actions_data.gd, checks requirements,
# calls a provider. Providers know details of a concrete action; "which actions
# exist and when they are available" lives in data.
# Adding an action: entry in actions_data.gd + _build_xxx + line in _providers().

const Balance = preload("res://simulation/balance.gd")
const Score = preload("res://simulation/people/score.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")
const Registry = preload("res://simulation/actions/registry.gd")
const Util = preload("res://simulation/people/candidate_util.gd")
const ActionsData = preload("res://simulation/actions_data.gd")

static func build(h: Human, land: Land, view: AgentView, season: int, fish_factor: float) -> Dictionary:
	var worst := minf(minf(h.thirst, h.food), minf(h.warmth, h.energy))
	var wanted: Array[String] = ["thirst", "warmth"]
	if h.food < BodyNeeds.threshold_of("food"):
		wanted.append("food")
	if h.wood < Balance.WOOD_TARGET:
		wanted.append("wood")
	var fire_now := view.observe_fire_at(land.fire_indices[0]) if not land.fire_indices.is_empty() else 0.0
	var wide_ok := (worst < Balance.WIDE_SEARCH_URGENT or (fire_now < Balance.FIRE_LOW and h.wood < Balance.WOOD_LOW)) and (h.age_ticks - h.wide_search_at > WorldTime.TICKS_PER_DAY or h.pos.distance_squared_to(h.wide_search_pos) > Balance.WIDE_SEARCH_RETURN_DIST_SQ)
	var perception := view.perception_binder()
	if h.is_preparing() and not wanted.has("food"):
		wanted.append("food")
	var reach := land.reachable_from(
		h.pos, wanted, [], -1,
		Balance.WIDE_SEARCH_STEPS if wide_ok else Balance.NORMAL_SEARCH_STEPS,
		season, {}, perception
	)
	reach["subjective"] = true
	if wide_ok:
		h.wide_search_at = h.age_ticks
		h.wide_search_pos = h.pos
	var amounts: Array = []

	var fire_i := -1
	var fire_d := INF
	for i in land.fire_indices:
		var d_fire := h.pos.distance_to(land.things[i].pos)
		if d_fire < fire_d:
			fire_d = d_fire
			fire_i = i
	var fire_level := view.observe_fire_at(fire_i) if fire_i >= 0 else 0.0

	var ctx := {
		reach = reach,
		amounts = amounts,
		fire_i = fire_i,
		fire_level = fire_level,
		season = season,
		fish_factor = fish_factor,
	}

	var wanted_actions: Array[String] = []
	for w in wanted:
		wanted_actions.append(w)
	if h.energy < BodyNeeds.threshold_of("energy"):
		wanted_actions.append("energy")
	if h.age_ticks < h.plan.danger_until:
		wanted_actions.append("safety")
	# Запас впрок: еду стоит искать и сытому.
	var stocking := h.is_stocking()
	if h.goal.type == "winter_stock" and h.wood < 2.0 and not wanted_actions.has("wood"):
		wanted_actions.append("wood")
	if stocking and h.cache_food() < Balance.CACHE_FOOD_CAP and not wanted_actions.has("food"):
		wanted_actions.append("food")
	wanted_actions.append("craft")
	if h.goal.type in ["fix_hut", "make_tool", "traps"] and not wanted_actions.has("wood"):
		wanted_actions.append("wood")
	if h.is_preparing():
		wanted_actions.append("stores")
	if h.carried_stores() >= Balance.REPAY_STORES and h.food >= Balance.REPAY_FOOD:
		wanted_actions.append("give")
	if h.cache_food() > 0.0 or h.known_stored("wood") > 0.0 or (h.food < 45.0 and h.stores_memory.others_food(h.family) > 0.0):
		wanted_actions.append("cache")
	var candidates: Array[Dictionary] = []
	for action in ActionsData.ACTIONS:
		if not wanted_actions.has(str(action.need)):
			continue
		if not _requirements_met(h, view, ctx, action.requirements) and not (stocking and action.name in ["hunt", "gather"]) and not (h.goal.type in ["fix_hut", "make_tool", "traps"] and action.name == "gather"):
			continue
		var module = Registry.MODULES.get(str(action.verb))
		if module == null:
			continue
		var got: Array = Callable(module, str(action.build)).call(h, land, view, ctx)
		for c in got:
			c["action"] = action.name
			if action.name == "gather" and h.goal.type == "winter_stock" and h.known_stored("wood") < Balance.CACHE_WOOD_CAP:
				c["score"] = maxf(float(c.get("score", 0.0)), 25.0)
			candidates.append(c)
	return {candidates = candidates, reach = reach}

static func _requirements_met(h: Human, view: AgentView, ctx: Dictionary, reqs: Array) -> bool:
	for r in reqs:
		var kind := str(r[0])
		match kind:
			"need_below_threshold":
				var need := str(r[1])
				if h.get_need(need) >= BodyNeeds.threshold_of(need):
					return false
			"meat_below":
				if h.meat >= float(r[1]): return false
			"meat_ge":
				if h.meat < float(r[1]): return false
			"wood_below":
				if h.wood >= float(r[1]): return false
			"wood_ge":
				if h.wood < float(r[1]): return false
			"dry_meat_below":
				if h.dry_meat >= float(r[1]): return false
			"food_below":
				if h.food >= float(r[1]): return false
			"fire_active":
				if int(ctx.get("fire_i", -1)) < 0: return false
			"fire_ge":
				if float(ctx.get("fire_level", 0.0)) < float(r[1]): return false
			"fire_gt":
				if float(ctx.get("fire_level", 0.0)) <= float(r[1]): return false
			"fire_lt":
				if float(ctx.get("fire_level", 0.0)) >= float(r[1]): return false
	return true

static func make_candidate(h: Human, reach: Dictionary, act: String, need: String, land: Land, view: AgentView, ignore_threshold: bool, amounts: Array = []) -> Dictionary:
	return Util.make_candidate(h, reach, act, need, land, view, ignore_threshold, amounts)
