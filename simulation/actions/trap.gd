extends RefCounted
# "make_tool" — сделать орудие, "set_trap" — поставить силок, "check_trap" — проверить его.
const Balance = preload("res://simulation/balance.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")

static func build(h: Human, land: Land, _view: AgentView, ctx: Dictionary) -> Array:   # make_tool
	if h.wood < 1.0 or h.tool >= 0.2:
		return []
	return _at(h, land, h.pos, "make_tool", 28.0)

static func build_set(h: Human, land: Land, view: AgentView, ctx: Dictionary) -> Array:
	if h.wood < 1.0 or view.has_trap() or int(ctx.fire_i) < 0:
		return []
	var fire: Vector2 = land.things[int(ctx.fire_i)].pos
	for turn in 8:   # в стороне от стоянки, на своём берегу
		var p := land.free_spot_near(fire + Vector2(Balance.TRAP_DISTANCE, 0).rotated(turn * PI / 4.0))
		if ActionChoice.same_bank(land, h.pos, p):
			return _at(h, land, p, "set_trap", 24.0)
	return []

static func build_check(h: Human, land: Land, view: AgentView, _ctx: Dictionary) -> Array:
	if not view.trap_ready() or not ActionChoice.same_bank(land, h.pos, view.trap_pos()):
		return []
	return _at(h, land, view.trap_pos(), "check_trap", 32.0)

static func _at(h: Human, land: Land, place: Vector2, verb: String, score: float) -> Array:
	var stand := land.free_spot_near(place)
	var dist := h.pos.distance_to(stand)
	return [{verb = verb, need = "craft", cell = -1, thing_index = -1, target_kind = "", target_pos = place,
		stand_pos = stand, dist_m = dist, benefit = 1.0, score = maxf(5.0, score - dist * 0.1)}]

static func start(h: Human, best: Dictionary, _view: AgentView, land: Land, _reach: Dictionary, cause: String) -> bool:
	if not HumanActions.start_at_point(h, best.stand_pos, best.target_pos, best.verb, "craft", land, "ai", cause, float(best.score), 1.0):
		return false
	h.work_left = (120 if best.verb == "make_tool" else 48) / WorldTime.MINUTES_PER_TICK
	return true

static func work(h: Human, world: WorldState, rng: RandomNumberGenerator, _fish_factor: float, _land: Land, _active_land: Land) -> bool:
	h.work_left -= 1
	if h.work_left > 0:
		return true
	var done := false
	if h.verb == "make_tool":
		done = h.wood >= 1.0
		if done:
			h.wood -= 1.0
			h.tool = 0.6 + 0.4 * h.skill("craft")
			h.skill_set.practice("craft")
	elif h.verb == "set_trap":
		done = h.wood >= 1.0
		if done:
			h.wood -= 1.0
			world.traps[h.id] = {x = h.pos.x, y = h.pos.y, age = h.age_ticks}
	elif world.traps.has(h.id):
		var chance := Balance.TRAP_CHANCE + 0.4 * h.skill("trap")
		var breaks := Balance.TRAP_BREAKS
		if world.bad_winter:
			chance *= Balance.BAD_WINTER_TRAP
			breaks *= Balance.BAD_WINTER_BREAKS
		if rng.randf() < chance:
			h.meat += 1.0
			h.inventory.add_item("hide", Balance.HIDE_PER_MEAT)
			done = true
		h.practice("trap", done)
		if rng.randf() < breaks:
			world.traps.erase(h.id)
		else:
			world.traps[h.id].age = h.age_ticks
	if h.verb != "make_tool":   # поставил или осмотрел: теперь знает, как оно есть
		AgentView.new(h, world, _land).remember_trap()
	h.finish_action(done)
	return false
