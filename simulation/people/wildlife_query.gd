extends RefCounted
# World queries: what prey is available, where is a carcass, can dry.
# Read-only: does not mutate Human.

const Balance = preload("res://simulation/balance.gd")

const HUNT_RADIUS := Balance.HUNT_RADIUS

static func valid_prey(
	animal: Animal,
	land: Land,
	origin: Vector2
) -> bool:
	if animal.dead or animal.removed:
		return false

	if not animal.is_prey() or animal.growth() < Balance.PREY_MIN_GROWTH:
		return false

	if origin.distance_squared_to(animal.pos) >= HUNT_RADIUS * HUNT_RADIUS:
		return false

	return ActionChoice.same_bank(land, origin, animal.pos)

static func allowed_prey(
	world: WorldState,
	land: Land,
	origin: Vector2
) -> Animal:
	var best: Animal = null
	var best_distance := HUNT_RADIUS * HUNT_RADIUS

	for animal in world.animals:
		if not valid_prey(animal, land, origin):
			continue

		var distance := origin.distance_squared_to(animal.pos)

		if distance < best_distance:
			best = animal
			best_distance = distance

	return best

# One nearest eligible representative per species.
static func prey_options(
	world: WorldState,
	land: Land,
	origin: Vector2
) -> Array[Animal]:
	var nearest := {}
	var distances := {}

	for animal in world.animals:
		if not valid_prey(animal, land, origin):
			continue

		var species := str(animal.species)
		var distance := origin.distance_squared_to(animal.pos)
		var previous := float(distances.get(species, INF))

		if distance > previous:
			continue

		if distance == previous and nearest.has(species):
			var other: Animal = nearest[species]
			if other.id <= animal.id:
				continue

		nearest[species] = animal
		distances[species] = distance

	var result: Array[Animal] = []
	var keys := nearest.keys()
	keys.sort()

	for species in keys:
		result.append(nearest[species])

	return result

static func can_dry(h: Human, _world: WorldState, index: int) -> bool:
	if index < 0:
		return false
	return h.memory.recall("fire:" + str(index), h.age_ticks, 0.5) > Balance.FIRE_FOR_DRY

static func nearest_prey(world: WorldState, from: Vector2, radius: float) -> Animal:
	var best: Animal = null
	var best_d := radius
	for a in world.animals:
		if a.dead or a.removed or not a.is_prey() or a.growth() < 0.6:
			continue
		var d := from.distance_to(a.pos)
		if d < best_d:
			best_d = d
			best = a
	return best

static func nearest_carcass(world: WorldState, from: Vector2, radius: float) -> Animal:
	return AnimalWorld.nearest_carcass(world, from, radius)

# Пойти разделывать конкретную тушу: встать рядом и построить дорогу.
