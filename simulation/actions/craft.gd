extends RefCounted
# "sew" — сшить одежду из шкур у костра, "repair" — подлатать хижину ветками.
const Balance = preload("res://simulation/balance.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")

static func build(h: Human, land: Land, view: AgentView, ctx: Dictionary) -> Array:
	if h.inventory.amount_of("hide") < Balance.HIDE_PER_SEW or h.clothes >= 0.95 or int(ctx.fire_i) < 0:
		return []
	return _at(h, land, land.things[int(ctx.fire_i)].pos, "sew")

static func build_repair(h: Human, land: Land, view: AgentView, _ctx: Dictionary) -> Array:
	var hut := land.nearest_hut(h.pos)
	if h.wood < 1.0 or hut == Vector2.INF or view.hut_condition(hut) >= 0.9:
		return []
	return _at(h, land, hut, "repair")

static func _at(h: Human, land: Land, place: Vector2, verb: String) -> Array:
	if not ActionChoice.same_bank(land, h.pos, place):
		return []
	var stand := land.free_spot_near(place + (h.pos - place).normalized() * 3.4)
	var dist := h.pos.distance_to(stand)
	return [{verb = verb, need = "craft", cell = -1, thing_index = -1, target_kind = "", target_pos = place,
		stand_pos = stand, dist_m = dist, benefit = 1.0, score = maxf(5.0, 30.0 - dist * 0.1)}]

static func start(h: Human, best: Dictionary, _view: AgentView, land: Land, _reach: Dictionary, cause: String) -> bool:
	if not HumanActions.start_at_point(h, best.stand_pos, best.target_pos, best.verb, "craft", land, "ai", cause, float(best.score), 1.0):
		return false
	h.work_left = (180 if best.verb == "sew" else 120) / WorldTime.MINUTES_PER_TICK
	return true

static func work(h: Human, world: WorldState, _rng: RandomNumberGenerator, _fish_factor: float, land: Land, _active_land: Land) -> bool:
	h.work_left -= 1
	if h.work_left > 0:
		return true
	var done := false
	if h.verb == "sew":
		done = h.inventory.take_item("hide", Balance.HIDE_PER_SEW) > 0.0
		if done:
			h.clothes = minf(1.0, h.clothes + 0.3 + 0.2 * h.skill("craft"))
			h.skill_set.practice("craft")
	elif h.wood >= 1.0:
		h.wood -= 1.0
		world.mend_hut(land.nearest_hut(h.pos), 0.25)
		done = true
	h.finish_action(done)
	return false
