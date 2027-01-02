extends RefCounted
# Действие "dry": когда предлагается и что делает.

const Balance = preload("res://simulation/balance.gd")
const Util = preload("res://simulation/people/candidate_util.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")

static func build(h: Human, land: Land, view: AgentView, ctx: Dictionary) -> Array:
	var dc := Util.make_candidate(h, ctx.reach, "warm", "warmth", land, view, true, ctx.amounts)
	if dc.is_empty(): return []
	if view.observe_fire_at(int(dc.thing_index)) <= 0.05: return []
	dc["verb"] = "dry"
	var plan := float([0.7, 0.9, 1.5, 0.8][clampi(ctx.season, 0, 3)])
	dc["score"] = 14.0 * float(plan) + h.meat * Balance.CARCASS_MEAT_DIVISOR - float(dc.get("dist_m", 0.0)) / Balance.METERS_PER_COST * Balance.DISTANCE_PENALTY
	return [dc]

# false — дело уже закрыто или прервано здесь же.
static func work(h: Human, world: WorldState, rng: RandomNumberGenerator, fish_factor: float, land: Land, active_land: Land) -> bool:
	# Сушка у костра: две порции свежего дают одну сухую, зато хранится долго.
	if h.meat <= Balance.MEAT_MIN or h.dry_meat >= Balance.DRY_MEAT_CAP:
		h.finish_action(true)
		return false
	var piece := minf(Balance.DRY_BITE, minf(h.meat, (Balance.DRY_MEAT_CAP - h.dry_meat) * Balance.DRY_PIECE_MULT))
	h.meat -= piece
	h.dry_meat = minf(Balance.DRY_MEAT_CAP, h.dry_meat + piece * Balance.DRY_MEAT_LOSS)
	h.work_left -= 1
	if h.work_left <= 0:
		h.finish_action(true)
		return false
	return true
