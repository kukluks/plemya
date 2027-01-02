extends RefCounted
# Действие "forage": набрать жёлудей, ягод и кореньев впрок. Берётся из мира, не из воздуха.
const Balance = preload("res://simulation/balance.gd")
const Util = preload("res://simulation/people/candidate_util.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")

static func build(h: Human, land: Land, view: AgentView, ctx: Dictionary) -> Array:
	if h.carried_stores() >= Balance.CARRY_STORES or h.cache_food() >= Balance.CACHE_FOOD_CAP:
		return []
	var c := Util.make_candidate(h, ctx.reach, "eat", "food", land, view, true, ctx.amounts)
	if c.is_empty():
		return []
	c["verb"] = "forage"
	c["score"] = maxf(8.0, 30.0 - float(c.get("dist_m", 0.0)) * 0.2)
	return [c]

static func work(h: Human, world: WorldState, _rng: RandomNumberGenerator, _fish_factor: float, land: Land, _active_land: Land) -> bool:
	var taken := world.take_food(land, h.thing_index, Balance.FORAGE_BITE)
	h.memory.observe(h.thing_index, "food", h.pos, h.age_ticks, land, world)
	if taken <= 0.0:
		h.finish_action(h.inventory.amount_of("plants") > 0.0)
		return false
	h.inventory.add_item("plants", taken * Balance.FORAGE_YIELD)
	h.work_left -= 1
	if h.work_left <= 0:
		h.finish_action(true)
		return false
	return true
