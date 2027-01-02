extends RefCounted
# Действие "eat": когда предлагается и что делает.

const Balance = preload("res://simulation/balance.gd")
const Score = preload("res://simulation/people/score.gd")
const Util = preload("res://simulation/people/candidate_util.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")
const Inventory = preload("res://simulation/people/eat_inventory.gd")

static func build(h: Human, land: Land, view: AgentView, ctx: Dictionary) -> Array:
	var c := Util.make_candidate(h, ctx.reach, "eat", "food", land, view, false, ctx.amounts)
	if c.is_empty(): return []
	return [c]

static func build_eat_inventory(h: Human, land: Land, view: AgentView, ctx: Dictionary) -> Array:
	if h.meat > Balance.CARRIED_FOOD_MIN:
		var carried := {verb = "eat", need = "food", cell = -1, thing_index = -1, item_id = "meat", target_kind = "meat", target_pos = h.pos, stand_pos = h.pos, dist_m = 0.0, benefit = clampf(h.meat / Balance.CARRIED_FOOD_SPAN, Balance.CARRIED_BENEFIT_MIN, 1.0)}
		carried["score"] = Score.score_for(h, carried)
		return [carried]
	if h.inventory.amount_of("plants") > Balance.CARRIED_FOOD_MIN:
		var roots := {verb = "eat", need = "food", cell = -1, thing_index = -1, item_id = "plants", target_kind = "plants", target_pos = h.pos, stand_pos = h.pos, dist_m = 0.0, benefit = clampf(h.inventory.amount_of("plants") / Balance.CARRIED_FOOD_SPAN, Balance.CARRIED_BENEFIT_MIN, 1.0)}
		roots["score"] = Score.score_for(h, roots)
		return [roots]
	if h.dry_meat > Balance.CARRIED_FOOD_MIN:
		var stored := {verb = "eat", need = "food", cell = -1, thing_index = -1, item_id = "dry_meat", target_kind = "dry_meat", target_pos = h.pos, stand_pos = h.pos, dist_m = 0.0, benefit = clampf(h.dry_meat / Balance.CARRIED_FOOD_SPAN, Balance.CARRIED_BENEFIT_MIN, 1.0)}
		stored["score"] = Score.score_for(h, stored)
		return [stored]
	return []

# false — дело уже закрыто или прервано здесь же.
static func work(h: Human, world: WorldState, rng: RandomNumberGenerator, fish_factor: float, land: Land, active_land: Land) -> bool:
	if h.action_target.is_inventory():
		Inventory.eat(h)
		return false
	if h.thing_index < 0:
		h.cancel_action()
		return false
	var resource_land := active_land
	var taken := world.take_food(resource_land, h.thing_index, Balance.BUSH_BITE_PER_HOUR * WorldTime.MINUTES_PER_TICK / 60.0)
	h.memory.observe(h.thing_index, "food", h.pos, h.age_ticks, active_land, world)
	if taken <= 0.0:
		h.cancel_action()
		return false
	h.add_need("food", taken * Balance.EAT_BUSH_FOOD_MULT)
	h.work_left -= 1
	return true
