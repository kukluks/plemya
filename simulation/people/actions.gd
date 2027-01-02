class_name HumanActions extends RefCounted
# Facade: start actions, execute them, walk.
# Details:
# - action_start.gd: start_* (how to start)
# - action_work.gd: work (what an action does), eat_inventory
# - action_hunt.gd: hunt_seek, strike
# - wildlife_query.gd: valid_prey, allowed_prey, prey_options, nearest_prey, nearest_carcass, can_dry

const Balance = preload("res://simulation/balance.gd")
const ActionStart = preload("res://simulation/people/action_start.gd")
const ActionWork = preload("res://simulation/people/action_work.gd")
const ActionHunt = preload("res://simulation/people/action_hunt.gd")
const WildlifeQuery = preload("res://simulation/people/wildlife_query.gd")

const HUNT_RADIUS := Balance.HUNT_RADIUS

static func start_forced(h: Human, intent: Dictionary, land: Land, world: WorldState, rng: RandomNumberGenerator, season := 0) -> bool:
	return ActionStart.start_forced(h, intent, land, world, rng, season)

static func start_candidate(h: Human, cand: Dictionary, reach: Dictionary, land: Land, who: String, cause := "") -> void:
	ActionStart.start_candidate(h, cand, reach, land, who, cause)

static func start_wander(h: Human, land: Land, rng: RandomNumberGenerator, who: String, cause := "") -> void:
	ActionStart.start_wander(h, land, rng, who, cause)

static func start_at_animal(h: Human, animal: Animal, act: String, land: Land, who: String, cause: String, score := 100.0, benefit := 0.8) -> bool:
	return ActionStart.start_at_animal(h, animal, act, land, who, cause, score, benefit)

static func start_at_carcass(h: Human, id: int, pos: Vector2, species: String, land: Land, who: String, cause: String, score := 100.0, benefit := 0.8) -> bool:
	return ActionStart.start_at_carcass(h, id, pos, species, land, who, cause, score, benefit)

static func start_at_point(h: Human, stand: Vector2, target: Vector2, act: String, need: String, land: Land, who: String, cause: String, score := 100.0, benefit := 0.8) -> bool:
	return ActionStart.start_at_point(h, stand, target, act, need, land, who, cause, score, benefit)

static func duration_of(act: String) -> int:
	return ActionStart.duration_of(act)

static func work(h: Human, world: WorldState, rng: RandomNumberGenerator, fish_factor := 1.0, land: Land = null) -> void:
	ActionWork.work(h, world, rng, fish_factor, land)

static func valid_prey(animal: Animal, land: Land, origin: Vector2) -> bool:
	return WildlifeQuery.valid_prey(animal, land, origin)

static func allowed_prey(world: WorldState, land: Land, origin: Vector2) -> Animal:
	return WildlifeQuery.allowed_prey(world, land, origin)

static func prey_options(world: WorldState, land: Land, origin: Vector2) -> Array[Animal]:
	return WildlifeQuery.prey_options(world, land, origin)

static func nearest_prey(world: WorldState, from: Vector2, radius: float) -> Animal:
	return WildlifeQuery.nearest_prey(world, from, radius)

static func nearest_carcass(world: WorldState, from: Vector2, radius: float) -> Animal:
	return WildlifeQuery.nearest_carcass(world, from, radius)

static func can_dry(h: Human, world: WorldState, index: int) -> bool:
	return WildlifeQuery.can_dry(h, world, index)

static func seek(h: Human, land: Land, world: WorldState, rng: RandomNumberGenerator) -> void:
	if h.verb == "hunt":
		ActionHunt.hunt_seek(h, land, world, rng)
		return
	if h.wait_ticks > 0:
		h.wait_ticks -= 1
		return
	var speed := Human.RUN_STEP if h.hurried else Human.STEP
	if h.health < Balance.HURT_HEALTH:
		speed *= Balance.HURT_SPEED_MULT
	var budget := speed
	while budget > 0.0 and h.movement.is_moving():
		var point := h.path[h.path_step]
		var dist_m := h.pos.distance_to(point)
		if dist_m <= Balance.ARRIVED_EPS:
			h.path_step += 1
			continue
		h.face_toward(point)
		if dist_m <= budget:
			var candidate := point
			if land.is_blocked(candidate):
				h.cancel_action()
				return
			h.pos = candidate
			budget -= dist_m
			h.path_step += 1
		else:
			var candidate := h.pos.move_toward(point, budget)
			if land.is_blocked(candidate):
				h.cancel_action()
				return
			h.pos = candidate
			budget = 0.0
	if h.path_step >= h.path.size():
		arrive(h)

# Дошёл. Побродить и «пойти туда» на этом заканчиваются, остальные дела начинаются.
static func arrive(h: Human) -> void:
	h.face_toward(h.target_pos)
	if h.verb == "wander" or h.verb == "go_to" or h.verb == "flee":
		h.finish_action(true)
		return
	h.action.begin_work(duration_of(h.verb))

# Делать дело каждый тик, пока оно не кончится или не станет незачем.
# Куст опустел — дело кончилось плохо, привычки из этого не будет.
