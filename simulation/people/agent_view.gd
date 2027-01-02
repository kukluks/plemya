extends RefCounted
# View of the world through a human's eyes. Human knows about animals,
# carcasses and fires only if it has actually seen them.
# _world is private: use observe/perception_binder/known_* methods.

const Balance = preload("res://simulation/balance.gd")
const Memory = preload("res://simulation/people/components/human_memory.gd")

var human
var _world: WorldState
var land

func _init(h, w, l) -> void:
	human = h
	_world = w
	land = l

func observe(index: int, need: String) -> float:
	return human.memory.observe(index, need, human.pos, human.age_ticks, land, _world)

func perception_binder() -> Callable:
	return human.memory.observe.bind(human.pos, human.age_ticks, land, _world)

# Видно ли отсюда: ночью ближе, деревья и постройки заслоняют.
func can_see(point: Vector2) -> bool:
	var origin: Vector2 = human.pos
	var night: bool = human.hour_now < 6.0 or human.hour_now >= 19.0
	var far := origin.distance_to(point)
	if far > Balance.HUNT_RADIUS * (0.4 if night else 1.0):
		return false
	var hidden := 0
	for i in range(1, int(far / 2.0)):
		var p := origin.lerp(point, i * 2.0 / far)
		if land.is_blocked(p) and not land.is_water(p):
			hidden += 1
			if hidden >= 2:   # уже заслонён, дальше проверять незачем
				return false
	return true

func seen_place(animal) -> Vector2:
	return human.memory.place_of(animal.id, animal.pos)

# Силок и хижину человек знает такими, какими видел в последний раз.
func has_trap() -> bool:
	return not human.trap_known.is_empty()

func trap_pos() -> Vector2:
	return Vector2(human.trap_known.x, human.trap_known.y) if has_trap() else Vector2.INF

func trap_ready() -> bool:
	return has_trap() and human.age_ticks - int(human.trap_known.age) >= Balance.TRAP_WAIT

# Посмотрел на свой силок: если его больше нет, перестаёт на него рассчитывать.
func observe_trap() -> void:
	if not has_trap() or human.pos.distance_to(trap_pos()) > Balance.HUT_SEE or not can_see(trap_pos()):
		return
	remember_trap()

func remember_trap() -> void:
	human.trap_known = (_world.traps.get(human.id, {}) as Dictionary).duplicate()

func hut_condition(pos: Vector2) -> float:
	return float(human.hut_known.get(WorldState.hut_key(pos), {}).get("condition", 1.0))

# Что лежит в хижине, человек узнаёт, только когда он рядом.
func observe_hut() -> void:
	var hut: Vector2 = land.nearest_hut(human.pos)
	if hut != Vector2.INF and human.pos.distance_to(hut) <= Balance.HUT_SEE:
		remember_hut(hut)

func remember_hut(hut: Vector2) -> void:
	var base := WorldState.hut_key(hut)
	human.hut_known[base] = _world.store_of(hut)   # куча семьи 0 и состояние стен
	human.hut_known[base]["condition"] = _world.hut_condition(hut)
	for key: String in _world.stores:   # вошёл — видит и чужие кучи
		if key.begins_with(base + "#"):
			human.hut_known[key] = (_world.stores[key] as Dictionary).duplicate()

# Кто чей, люди знают; где кто сейчас — отдельный вопрос.
func people_of(family: int) -> Array:
	return _world.people.filter(func(other: Human) -> bool: return other.family == family)

func person_by_id(id: int) -> Human:
	for other in _world.people:
		if other.id == id:
			return other
	return null

func observe_surroundings() -> void:
	var origin: Vector2 = human.pos
	var tick: int = human.age_ticks
	var sight_sq: float = Balance.HUNT_RADIUS * Balance.HUNT_RADIUS
	for a in _world.nearby_animals(origin, Balance.HUNT_RADIUS):
		if a.removed:
			continue
		if origin.distance_squared_to(a.pos) > sight_sq or not can_see(a.pos):
			continue
		if a.is_carcass():
			human.memory.forget("animal:" + str(a.id))   # видит: уже не живой
			human.memory.remember("carcass:" + str(a.id), a.carcass, tick)
			human.memory.places["carcass:" + str(a.id)] = [a.pos.x, a.pos.y]
		elif not a.dead:
			human.memory.remember_animal(a.id, tick)
			human.memory.places["animal:" + str(a.id)] = [a.pos.x, a.pos.y]

	_forget_gone_carcasses()

# Смотрит на место, где помнил тушу: если её там нет, забывает.
func _forget_gone_carcasses() -> void:
	for id in human.memory.known_carcass_ids(human.age_ticks):
		var key := "carcass:" + str(id)
		var p: Array = human.memory.places.get(key, [])
		if p.size() != 2 or not can_see(Vector2(p[0], p[1])):
			continue
		var animal := AnimalWorld.animal_by_id(_world, int(id))
		if animal == null or animal.removed or not animal.is_carcass():
			human.memory.forget(key)

# Только читает память и мир (без мутации memory). Забывание происходит в observe_surroundings().
func known_prey() -> Array:
	var known: Array = human.memory.known_animal_ids(human.age_ticks)
	if known.is_empty():
		return []
	known.sort()
	var nearest: Dictionary = {}
	var distances: Dictionary = {}
	var radius_sq: float = Balance.HUNT_RADIUS * Balance.HUNT_RADIUS
	for id in known:
		var a := AnimalWorld.animal_by_id(_world, int(id))
		if a == null or not a.is_prey():
			continue
		# Что зверь умер, человек узнаёт, только увидев место.
		if (a.dead or a.removed) and can_see(seen_place(a)):
			continue
		if a.growth() < Balance.PREY_MIN_GROWTH:
			continue
		var d: float = human.pos.distance_squared_to(seen_place(a))
		if d >= radius_sq:
			continue
		if not _same_bank(land, human.pos, seen_place(a)):
			continue
		var species := str(a.species)
		if d < float(distances.get(species, INF)):
			nearest[species] = a
			distances[species] = d
	var result: Array = []
	var keys := nearest.keys()
	keys.sort()
	for s in keys:
		result.append(nearest[s])
	return result

# Туша такая, какой её запомнили: {id, pos, amount, species} или пусто.
func known_carcass(radius: float) -> Dictionary:
	var best := {}
	var best_d: float = radius
	var ids: Array = human.memory.known_carcass_ids(human.age_ticks)
	ids.sort()
	for id in ids:
		var key := "carcass:" + str(id)
		var animal := AnimalWorld.animal_by_id(_world, int(id))
		var p: Array = human.memory.places.get(key, [])
		if p.size() != 2 and animal == null:
			continue
		var pos: Vector2 = Vector2(p[0], p[1]) if p.size() == 2 else animal.pos
		var d: float = human.pos.distance_to(pos)
		if d < best_d:
			best_d = d
			best = {id = int(id), pos = pos, amount = human.memory.recall(key, human.age_ticks, 0.0), species = str(animal.species) if animal != null else ""}
	return best

func animal_by_id(id: int) -> Animal:
	return AnimalWorld.animal_by_id(_world, id)

# Смотрит на костёр и обновляет память, если он виден.
func observe_fire_at(index: int) -> float:
	return human.memory.observe(index, "fire", human.pos, human.age_ticks, land, _world)

# Только читает память о костре, ничего в неё не пишет.
func known_fire_at(index: int) -> float:
	return human.memory.recall("fire:" + str(index), human.age_ticks, 0.5)

# Что человек помнит о ближайшем костре. Только читает память, ничего в неё не пишет.
func remembered_fire() -> float:
	var nearest := -1
	var best := INF
	for i in land.fire_indices:
		var d: float = human.pos.distance_squared_to(land.things[i].pos)
		if d < best:
			best = d
			nearest = i
	if nearest < 0:
		return 0.0
	return human.memory.recall("fire:" + str(nearest), human.age_ticks, 0.5)

func nearby_people(center: Vector2, radius: float) -> Array:
	var result: Array = []
	for other in _world.people:
		if other.id == human.id:
			continue
		if other.pos.distance_to(center) < radius and can_see(other.pos):
			result.append(other)
	return result

static func _same_bank(l: Land, a: Vector2, b: Vector2) -> bool:
	return signf(a.x - l.river_x(a.y)) == signf(b.x - l.river_x(b.y))