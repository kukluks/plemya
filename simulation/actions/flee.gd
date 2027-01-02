extends RefCounted
# Действие "flee": после удара уйти в укрытие — к хижине, иначе к костру.
const AgentView = preload("res://simulation/people/agent_view.gd")

const SAFE_DISTANCE := 5.0

static func build(h: Human, land: Land, view: AgentView, ctx: Dictionary) -> Array:
	var shelter := land.nearest_hut(h.pos)
	if shelter == Vector2.INF and int(ctx.fire_i) >= 0:
		shelter = land.things[int(ctx.fire_i)].pos
	if shelter == Vector2.INF or h.pos.distance_to(shelter) <= SAFE_DISTANCE or not ActionChoice.same_bank(land, h.pos, shelter):
		return []
	var stand := shelter + (h.pos - shelter).normalized() * 3.4
	return [{verb = "flee", need = "safety", cell = -1, thing_index = -1, target_kind = "", target_pos = shelter,
		stand_pos = stand, dist_m = h.pos.distance_to(stand), benefit = 1.0, score = 100.0}]

static func start(h: Human, best: Dictionary, _view: AgentView, land: Land, _reach: Dictionary, cause: String) -> bool:
	return HumanActions.start_at_point(h, best.stand_pos, best.target_pos, "flee", "safety", land, "ai", cause, 100.0, 1.0)

static func work(_h: Human, _world: WorldState, _rng: RandomNumberGenerator, _fish_factor: float, _land: Land, _active_land: Land) -> bool:
	return true
