extends RefCounted
# Действие "butcher": когда предлагается и что делает.

const Balance = preload("res://simulation/balance.gd")
const Score = preload("res://simulation/people/score.gd")
const Util = preload("res://simulation/people/candidate_util.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")

static func build(h: Human, land: Land, view: AgentView, ctx: Dictionary) -> Array:
	var seen := view.known_carcass(Balance.CARCASS_SEARCH_RADIUS)
	if seen.is_empty() or not Util.same_bank(land, h.pos, seen.pos):
		return []
	var cut := {verb = "butcher", need = "food", cell = -1, thing_index = -1, target_kind = seen.species, target_pos = seen.pos, stand_pos = seen.pos, dist_m = h.pos.distance_to(seen.pos), benefit = clampf(seen.amount / Balance.CARCASS_MEAT_DIVISOR, Balance.BUTCHER_BENEFIT_MIN, 1.0), animal_id = seen.id}
	cut["score"] = Score.score_for(h, cut)
	return [cut]

static func work(h: Human, world: WorldState, rng: RandomNumberGenerator, fish_factor: float, land: Land, active_land: Land) -> bool:
	# Разделка: от туши в запас, сколько унести можно (4 рациона).
	var carcass := AnimalWorld.animal_by_id(world, h.hunt_animal_id)
	if carcass == null or not carcass.is_carcass() or h.meat >= Balance.MEAT_FOR_BUTCHER:
		h.finish_action(carcass != null and h.meat > 0.0)
		return false
	var cut := minf(Balance.BUTCHER_BITE * (1.5 if h.tool > 0.0 else 1.0), minf(carcass.carcass, Balance.MEAT_FOR_BUTCHER - h.meat))
	carcass.carcass -= cut
	h.meat += cut
	h.inventory.add_item("hide", cut * Balance.HIDE_PER_MEAT)
	h.work_left -= 1
	if h.work_left <= 0:
		h.finish_action(true)
		return false
	return true

static func start(h: Human, best: Dictionary, _view: AgentView, land: Land, _reach: Dictionary, cause: String) -> bool:
	return HumanActions.start_at_carcass(h, int(best.animal_id), best.target_pos, str(best.target_kind), land, "ai", cause, float(best.get("score", 0.0)), float(best.get("benefit", 0.8)))
