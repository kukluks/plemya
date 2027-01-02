extends RefCounted
# Действие "fish": когда предлагается и что делает.

const Balance = preload("res://simulation/balance.gd")
const Score = preload("res://simulation/people/score.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")

static func build(h: Human, land: Land, view: AgentView, ctx: Dictionary) -> Array:
	var found_all: Dictionary = ctx.reach.get("found", {})
	if not found_all.has("thirst"): return []
	var fish_cell := int(found_all.thirst)
	var fish_steps := land.dist_of(ctx.reach, fish_cell)
	if fish_steps < 0: return []
	var fishing := {verb = "fish", need = "food", cell = fish_cell, thing_index = -1, target_kind = "water", target_pos = ctx.reach.get("water_point", h.pos), stand_pos = land.cell_center(land.index_cell(fish_cell)), dist_m = float(fish_steps) * Land.CELL, benefit = Balance.FISH_BENEFIT * h.fishing_factor(ctx.fish_factor)}
	fishing["score"] = Score.score_for(h, fishing)
	return [fishing]

# false — дело уже закрыто или прервано здесь же.
static func work(h: Human, world: WorldState, rng: RandomNumberGenerator, fish_factor: float, land: Land, active_land: Land) -> bool:
	# Ловля у берега: сидеть и ждать рыбу, смотря по сезону.
	if rng.randf() < Balance.FISH_BASE_CHANCE * h.fishing_factor(fish_factor):
		if h.food > 70.0 and h.meat < Balance.MEAT_FOR_BUTCHER:
			h.meat += 0.5   # сытый откладывает улов: высушит впрок
		else:
			h.add_need("food", Balance.FISH_CAUGHT_FOOD)
		h.fish_caught = true
	h.work_left -= 1
	if h.work_left <= 0:
		h.practice("fish", h.fish_caught)
		h.finish_action(h.fish_caught)
		return false
	return true
