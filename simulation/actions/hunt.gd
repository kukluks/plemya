extends RefCounted
# Действие "hunt": когда предлагается и что делает.

const Balance = preload("res://simulation/balance.gd")
const Score = preload("res://simulation/people/score.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")

static func build(h: Human, land: Land, view: AgentView, ctx: Dictionary) -> Array:
	var result: Array = []
	for prey in view.known_prey():
		# Впрок далеко не ходят: мёрзнуть ради запаса незачем.
		if h.is_stocking() and land.from_fire(view.seen_place(prey)) > Balance.STOCK_RANGE:
			continue
		var hunt := {verb = "hunt", need = "food", cell = -1, thing_index = -1, target_kind = prey.species, target_pos = view.seen_place(prey), stand_pos = view.seen_place(prey), dist_m = h.pos.distance_to(view.seen_place(prey)), benefit = clampf(prey.stat("meat") / Balance.PREY_MEAT_DIVISOR, Balance.HUNT_BENEFIT_MIN, 1.0) * Balance.HUNT_BENEFIT_SCALE, animal_id = prey.id}
		hunt["score"] = Score.score_for(h, hunt)
		result.append(hunt)
	return result
