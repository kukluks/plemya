extends RefCounted
# "sit" — дел нет: человек возвращается к стоянке и сидит. Гуляет лишь изредка.
# Не выбирается по очкам, это занятие «когда больше нечем заняться».
const Balance = preload("res://simulation/balance.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")

# true — занял себя; false — пусть идёт пройтись.
static func begin(h: Human, land: Land, rng: RandomNumberGenerator) -> bool:
	if rng.randf() < Balance.STROLL_CHANCE:
		return false
	var spot := h.pos
	var camp := land.nearest_hut(h.pos)
	if camp != Vector2.INF and h.pos.distance_to(camp) > Balance.CAMP_RADIUS and ActionChoice.same_bank(land, h.pos, camp):
		spot = land.free_spot_near(camp + (h.pos - camp).normalized() * 3.4)
	if not HumanActions.start_at_point(h, spot, spot, "sit", "none", land, "ai", "дел нет: можно посидеть у стоянки", 1.0, 1.0):
		return false
	h.plan.clear()
	return true

static func build(_h: Human, _land: Land, _view: AgentView, _ctx: Dictionary) -> Array:
	return []

static func start(_h: Human, _best: Dictionary, _view: AgentView, _land: Land, _reach: Dictionary, _cause: String) -> bool:
	return false

static func work(h: Human, _world: WorldState, _rng: RandomNumberGenerator, _fish: float, _land: Land, _active: Land) -> bool:
	h.work_left -= 1
	# Встаёт, когда насиделся или что-то стало нужно.
	if h.work_left <= 0 or (not h.goal.is_empty() and h.age_ticks % Balance.RETHINK_EVERY == 0):
		h.finish_action(true)
		return false
	return true
