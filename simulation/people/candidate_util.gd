extends RefCounted
# Общее для действий: кандидат у предмета и проверка берега.

const Score = preload("res://simulation/people/score.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")

static func make_candidate(h: Human, reach: Dictionary, act: String, need: String, land: Land, view: AgentView, ignore_threshold: bool, amounts: Array = []) -> Dictionary:
	if not ignore_threshold and h.get_need(need) >= BodyNeeds.threshold_of(need):
		return {}
	var found: Dictionary = reach.get("found", {})
	if not found.has(need): return {}
	var cell := int(found[need])
	var steps := land.dist_of(reach, cell)
	if steps < 0: return {}
	var thing_index := -1
	var target := h.pos
	var target_kind := "water" if act == "drink" else ""
	var benefit := 1.0
	var stands: Dictionary = land.stands_by_need.get(need, {})
	if stands.has(cell):
		thing_index = int(stands[cell])
		var thing := land.things[thing_index]
		target_kind = thing.kind
		target = thing.pos
		benefit = float(thing.props.get({"drink": "water", "eat": "food", "warm": "heat", "gather": "wood"}[act], 0.0))
		var have := 1.0
		if act == "eat" or act == "gather":
			have = view.observe(thing_index, need)
		if act == "gather":
			benefit = clampf(have / 2.0, 0.1, 1.0)
		if (act == "eat" or act == "gather") and have <= 0.05:
			return {}
	elif act == "drink":
		target = reach.get("water_point", h.pos)
	var cand := {
		verb = act, need = need, cell = cell, thing_index = thing_index, target_kind = target_kind,
		target_pos = target, stand_pos = land.cell_center(land.index_cell(cell)),
		dist_m = float(steps) * Land.CELL, benefit = benefit,
	}
	cand["score"] = Score.score_for(h, cand)
	return cand

static func same_bank(land: Land, a: Vector2, b: Vector2) -> bool:
	return signf(a.x - land.river_x(a.y)) == signf(b.x - land.river_x(b.y))