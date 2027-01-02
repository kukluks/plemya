extends RefCounted
# Действие "drink": когда предлагается и что делает.

const Balance = preload("res://simulation/balance.gd")
const Util = preload("res://simulation/people/candidate_util.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")

static func build(h: Human, land: Land, view: AgentView, ctx: Dictionary) -> Array:
	var c := Util.make_candidate(h, ctx.reach, "drink", "thirst", land, view, false, ctx.amounts)
	if c.is_empty(): return []
	return [c]

# false — дело уже закрыто или прервано здесь же.
static func work(h: Human, world: WorldState, rng: RandomNumberGenerator, fish_factor: float, land: Land, active_land: Land) -> bool:
	h.add_need("thirst", Balance.DRINK_THIRST_GAIN)
	h.work_left -= 1
	return true
