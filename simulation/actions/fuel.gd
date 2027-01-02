extends RefCounted
# Действие "fuel": когда предлагается и что делает.

const Balance = preload("res://simulation/balance.gd")
const Util = preload("res://simulation/people/candidate_util.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")

static func build(h: Human, land: Land, view: AgentView, ctx: Dictionary) -> Array:
	var fc := Util.make_candidate(h, ctx.reach, "warm", "warmth", land, view, true, ctx.amounts)
	if fc.is_empty(): return []
	fc["verb"] = "fuel"
	var fire_level := float(ctx.fire_level)
	fc["score"] = (Balance.FIRE_FUEL_LIMIT - fire_level) * Balance.FUEL_BASE_WEIGHT + BodyNeeds.urgency_of(h, "warmth") * Balance.FUEL_URGENCY_WEIGHT - float(fc.get("dist_m", 0.0)) / Balance.METERS_PER_COST * Balance.DISTANCE_PENALTY
	return [fc]

# false — дело уже закрыто или прервано здесь же.
static func work(h: Human, world: WorldState, rng: RandomNumberGenerator, fish_factor: float, land: Land, active_land: Land) -> bool:
	# Подложить дрова в костёр: одна порция сильно поднимает огонь.
	if h.thing_index < 0 or h.wood <= 0.0 or world.fire_at(h.thing_index) >= Balance.FIRE_FULL:
		h.finish_action(h.thing_index >= 0 and world.fire_at(h.thing_index) > Balance.FIRE_FOR_DRY)
		return false
	var burn := minf(Balance.FIRE_FUEL_BURN, h.wood)
	h.wood -= burn
	world.add_fire(h.thing_index, burn * Balance.FIRE_FUEL_HEAT)
	h.work_left -= 1
	if h.work_left <= 0:
		h.finish_action(true)
		return false
	return true
