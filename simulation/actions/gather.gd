extends RefCounted
# Действие "gather": когда предлагается и что делает.

const Balance = preload("res://simulation/balance.gd")
const Util = preload("res://simulation/people/candidate_util.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")

static func build(h: Human, land: Land, view: AgentView, ctx: Dictionary) -> Array:
	var gc := Util.make_candidate(h, ctx.reach, "gather", "wood", land, view, true, ctx.amounts)
	if gc.is_empty(): return []
	var gc_benefit := float(gc.get("benefit", 0.5))
	var fire_level := float(ctx.fire_level)
	var gc_score := (Balance.FIRE_TARGET_TOP - fire_level) * Balance.GATHER_FIRE_WEIGHT + gc_benefit * Balance.GATHER_BENEFIT_WEIGHT - float(gc.get("dist_m", 0.0)) / Balance.METERS_PER_COST * Balance.DISTANCE_PENALTY
	gc_score = minf(gc_score, Balance.GATHER_CAP_HALF if fire_level >= Balance.WOOD_LOW else Balance.GATHER_CAP_LOW)
	if h.warmth < Balance.WIDE_SEARCH_URGENT or fire_level < Balance.FIRE_OUT * 2.0:
		gc_score = maxf(gc_score, Balance.GATHER_EMERGENCY_SCORE)
	elif h.food < Balance.FOOD_STARVING:
		gc_score *= Balance.GATHER_STARVING_MULT
	gc["score"] = gc_score
	return [gc]

# false — дело уже закрыто или прервано здесь же.
static func work(h: Human, world: WorldState, rng: RandomNumberGenerator, fish_factor: float, land: Land, active_land: Land) -> bool:
	# Дрова у дерева: ломать сухие ветки, пока охапка не полная.
	if h.wood >= Balance.WOOD_TARGET:
		h.finish_action(true)
		return false
	if h.thing_index < 0:
		h.finish_action(h.wood >= Balance.GATHER_MIN_YIELD)
		return false
	var got := world.spend_amount(h.thing_index, minf(Balance.GATHER_WOOD_BITE, Balance.WOOD_TARGET - h.wood))
	h.memory.observe(h.thing_index, "wood", h.pos, h.age_ticks, active_land, world)
	if got <= 0.0:
		h.finish_action(h.wood >= Balance.GATHER_MIN_YIELD)
		return false
	h.wood = minf(Balance.WOOD_TARGET, h.wood + got)
	h.work_left -= 1
	if h.work_left <= 0:
		h.finish_action(true)
		return false
	return true
