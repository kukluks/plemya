extends RefCounted
# Действие "rest": когда предлагается и что делает.

const Balance = preload("res://simulation/balance.gd")
const Score = preload("res://simulation/people/score.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")

static func build(h: Human, land: Land, view: AgentView, ctx: Dictionary) -> Array:
	var result: Array = []
	var rest := {verb = "rest", need = "energy", cell = -1, thing_index = -1, target_kind = "", target_pos = h.pos, stand_pos = h.pos, dist_m = 0.0, benefit = clampf((Balance.REST_ENERGY_TOP - h.energy) / Balance.REST_ENERGY_SPAN, Balance.REST_BENEFIT_MIN, 1.0)}
	rest["score"] = Score.score_for(h, rest)
	result.append(rest)
	var hut_pos := land.nearest_hut(h.pos)
	if hut_pos != Vector2.INF and h.pos.distance_to(hut_pos) < Balance.HUT_SEARCH_RADIUS:
		var hut_stand := hut_pos + (h.pos - hut_pos).normalized() * 3.4 if h.pos.distance_to(hut_pos) > 0.5 else hut_pos + Vector2(3.4, 0)
		var hut_rest := {verb = "rest", need = "energy", cell = -1, thing_index = -1, target_kind = "hut", target_pos = hut_pos, stand_pos = hut_stand, dist_m = h.pos.distance_to(hut_stand), benefit = float(rest.benefit) * Balance.HUT_BENEFIT_BOOST, hut = true}
		hut_rest["score"] = Score.score_for(h, hut_rest)
		var hut_social := 0.0
		for other in view.nearby_people(hut_pos, Balance.HUT_SOCIAL_RADIUS):
			if other.id == h.id: continue
			if other.pos.distance_to(hut_pos) < Balance.HUT_SOCIAL_RADIUS:
				var rel := h.relationships.get_relation(other.id)
				hut_social += float(rel.get("attachment", 0.0)) * Balance.HUT_SOCIAL_FACTOR
				hut_social -= float(rel.get("resentment", 0.0)) * Balance.HUT_SOCIAL_FACTOR
		hut_rest["social"] = clampf(hut_social, -1.0, 1.0)
		result.append(hut_rest)
	return result

# false — дело уже закрыто или прервано здесь же.
static func work(h: Human, world: WorldState, rng: RandomNumberGenerator, fish_factor: float, land: Land, active_land: Land) -> bool:
	var rest_gain := Balance.REST_HUT_GAIN if land != null and land.from_hut(h.pos) < Balance.HUT_RADIUS else Balance.REST_GROUND_GAIN
	h.add_need("energy", rest_gain)   # в хижине отдых крепче
	h.work_left -= 1
	if h.energy >= Balance.REST_SATISFIED:
		h.finish_action(true)
		return false
	return true

static func start(h: Human, best: Dictionary, _view: AgentView, land: Land, reach: Dictionary, cause: String) -> bool:
	if not bool(best.get("hut", false)):
		HumanActions.start_candidate(h, best, reach, land, "ai", cause)
		return true
	return HumanActions.start_at_point(h, best.stand_pos, best.target_pos, "rest", "energy", land, "ai", cause, float(best.get("score", 0.0)), float(best.get("benefit", 1.0)))
