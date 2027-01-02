extends RefCounted
# "sleep" — ночной сон. Не выбирается по очкам: ночью человек идёт спать сам,
# если его не гонят жажда, голод, холод или опасность.
const Balance = preload("res://simulation/balance.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")

static func is_night(hour: float) -> bool:
	return hour >= Balance.SLEEP_FROM_HOUR or hour < Balance.SLEEP_TO_HOUR

static func _urgent(h: Human, below: float) -> bool:
	return h.thirst < below or h.food < below or h.warmth < below or h.age_ticks < h.plan.danger_until

static func wanted(h: Human) -> bool:
	return is_night(h.hour_now) and not _urgent(h, Balance.SLEEP_NEEDS_ABOVE)

# Ложится у хижины, а если до неё не добраться — где стоит.
static func begin(h: Human, land: Land) -> bool:
	var spot := h.pos
	var hut := land.nearest_hut(h.pos)
	if hut != Vector2.INF and h.pos.distance_to(hut) < Balance.HUT_SEARCH_RADIUS and ActionChoice.same_bank(land, h.pos, hut):
		spot = land.free_spot_near(hut + (h.pos - hut).normalized() * 3.4)
	if not HumanActions.start_at_point(h, spot, spot, "sleep", "energy", land, "ai", "ночь: пора спать", 100.0, 1.0):
		return false
	h.plan.clear()
	return true

static func build(_h: Human, _land: Land, _view: AgentView, _ctx: Dictionary) -> Array:
	return []

static func start(_h: Human, _best: Dictionary, _view: AgentView, _land: Land, _reach: Dictionary, _cause: String) -> bool:
	return false

static func work(h: Human, _world: WorldState, _rng: RandomNumberGenerator, _fish: float, _land: Land, _active: Land) -> bool:
	h.add_need("energy", Balance.SLEEP_ENERGY_PER_HOUR * WorldTime.MINUTES_PER_TICK / 60.0)
	h.work_left = 2   # спит не по счётчику, а до утра или до нужды
	if not is_night(h.hour_now) or _urgent(h, Balance.SLEEP_WAKE_BELOW):
		h.finish_action(true)
		return false
	return true
