class_name WorldState extends RefCounted
# Всё, что существует прямо сейчас. Пока это люди и запасы в предметах карты.
# Карта Land общая и не меняется, поэтому нынешнее количество ягод лежит здесь.

var people: Array[Human] = []
var animals: Array[Animal] = []        # живые звери и туши
const AnimalSpatialIndex = preload("res://simulation/world/spatial/animal_spatial_index.gd")

# Derived runtime data. Not part of the save format.
var animal_index := AnimalSpatialIndex.new()

func nearby_animals(origin: Vector2, radius: float) -> Array[Animal]:
	if animal_index.active:
		return animal_index.query(origin, radius)

	return animals

var next_animal_id := 1
var thing_amounts: Array[float] = []   # нынешнее количество по номеру предмета в Land
var fire_levels := {}                    # номер костра -> насколько горит (0 погас, 1 пылает)
var fire_was_out := {}                   # номер костра -> был ли погашен (для журнала, не сохраняется)

# Acorn stock is independent from wood.
# Missing entry means a full seasonal harvest.
const ACORN_CAPACITY := 2.5

var acorn_amounts: Dictionary = {}

func acorns_at(index: int) -> float:
	if index < 0 or index >= thing_amounts.size():
		return 0.0
	return clampf(
		float(acorn_amounts.get(index, ACORN_CAPACITY)),
		0.0,
		ACORN_CAPACITY
	)

func food_at(land: Land, index: int) -> float:
	if index < 0 or index >= land.things.size():
		return 0.0
	var thing := land.things[index]
	if thing.kind == "oak":
		return acorns_at(index)
	if float(thing.props.get("food", 0.0)) <= 0.0:
		return 0.0
	return amount_at(index, 0.0)

func take_food(land: Land, index: int, wanted: float) -> float:
	if not is_finite(wanted) or wanted <= 0.0:
		return 0.0
	if index < 0 or index >= land.things.size():
		return 0.0
	if index >= thing_amounts.size():
		return 0.0
	var available := food_at(land, index)
	if available <= 0.0:
		return 0.0
	var taken := minf(wanted, available)
	if land.things[index].kind == "oak":
		acorn_amounts[index] = available - taken
		return taken
	return spend_amount(index, taken)

func refresh_acorns() -> void:
	acorn_amounts.clear()

func save_acorns() -> Array:
	var result: Array = []
	var keys := acorn_amounts.keys()
	keys.sort()
	for index in keys:
		result.append([
			index,
			ExactNumbers.encode(float(acorn_amounts[index]))
		])
	return result

func load_acorns(data: Array) -> void:
	acorn_amounts.clear()
	for entry in data:
		if not entry is Array:
			continue
		if entry.size() != 2:
			continue
		var index := int(entry[0])
		if index < 0 or index >= thing_amounts.size():
			continue
		var amount := ExactNumbers.decode(entry[1])
		if is_finite(amount):
			acorn_amounts[index] = clampf(
				amount,
				0.0,
				ACORN_CAPACITY
			)

func ensure_amounts(land: Land) -> void:
	# Дополняем только отсутствующие записи. Ноль здесь значит «предмет пуст»,
	# а не «записи не было», поэтому готовые количества не трогаем.
	for i in range(thing_amounts.size(), land.things.size()):
		thing_amounts.append(land.things[i].amount)
	if thing_amounts.size() > land.things.size():
		thing_amounts.resize(land.things.size())

# У каждого костра в мире свой огонь: карта общая, а горит он по-разному.
func ensure_fires(land: Land) -> void:
	for i in land.fire_indices:
		if not fire_levels.has(i):
			fire_levels[i] = 1.0
		if not fire_was_out.has(i):
			fire_was_out[i] = fire_at(i) <= 0.0

func fire_at(index: int) -> float:
	return float(fire_levels.get(index, 1.0))

func add_fire(index: int, delta: float) -> void:
	fire_levels[index] = clampf(fire_at(index) + delta, 0.0, 1.0)

func amount_at(index: int, fallback: float) -> float:
	if index < 0 or index >= thing_amounts.size():
		return fallback
	return thing_amounts[index]

# Забирает из предмета сколько есть. Возвращает, сколько удалось взять.
func spend_amount(index: int, wanted: float) -> float:
	if index < 0 or index >= thing_amounts.size() or wanted <= 0.0:
		return 0.0
	var taken := minf(wanted, thing_amounts[index])
	thing_amounts[index] -= taken
	return taken

const Balance = preload("res://simulation/balance.gd")
var traps := {}   # id хозяина -> {x, y, age}
var huts := {}   # "x,y" -> целость хижины 0..1

func hut_condition(pos: Vector2) -> float:
	return float(huts.get("%d,%d" % [int(pos.x), int(pos.y)], Balance.HUT_START))

func mend_hut(pos: Vector2, delta: float) -> void:
	huts["%d,%d" % [int(pos.x), int(pos.y)]] = clampf(hut_condition(pos) + delta, 0.0, 1.0)

func _saved_huts() -> Dictionary:
	var result := {}
	for key in huts:
		result[key] = ExactNumbers.encode(float(huts[key]))
	return result

# Припасы лежат в хижине и принадлежат миру, а не человеку.
var bad_winter := false   # считается каждый тик из зерна мира и года, не сохраняется
var stores := {}   # "x,y" -> {dry_meat, plants, wood}

static func hut_key(pos: Vector2) -> String:
	return "%d,%d" % [int(pos.x), int(pos.y)]

# В хижине у каждой семьи своя куча. Семья 0 — под ключом самой хижины.
static func pile_key(pos: Vector2, family: int) -> String:
	return hut_key(pos) if family == 0 else "%s#%d" % [hut_key(pos), family]

static func family_of_pile(key: String) -> int:
	return int(key.get_slice("#", 1)) if key.contains("#") else 0

func store_of(pos: Vector2, family := 0) -> Dictionary:   # копия: что там лежит сейчас
	return (stores.get(pile_key(pos, family), {}) as Dictionary).duplicate()

func store_add(pos: Vector2, item: String, amount: float, family := 0) -> void:
	if amount <= 0.0 or not is_finite(amount):
		return
	var key := pile_key(pos, family)
	if not stores.has(key):
		stores[key] = {}
	stores[key][item] = float(stores[key].get(item, 0.0)) + amount

func store_take(pos: Vector2, item: String, wanted: float, family := 0) -> float:
	var key := pile_key(pos, family)
	var taken := minf(wanted, float((stores.get(key, {}) as Dictionary).get(item, 0.0)))
	if taken <= 0.0:
		return 0.0
	stores[key][item] = float(stores[key][item]) - taken
	return taken

func _saved_stores() -> Dictionary:
	var result := {}
	for key in stores:
		result[key] = {}
		for item in stores[key]:
			result[key][item] = ExactNumbers.encode(float(stores[key][item]))
	return result

func _saved_traps() -> Array:
	var result: Array = []
	var ids := traps.keys()
	ids.sort()
	for id in ids:
		var t: Dictionary = traps[id]
		result.append([id, ExactNumbers.encode(float(t.x)), ExactNumbers.encode(float(t.y)), int(t.age)])
	return result

func to_dict() -> Dictionary:
	var fires: Array = []
	var fire_keys := fire_levels.keys()
	fire_keys.sort()
	for idx in fire_keys:
		fires.append([idx, ExactNumbers.encode(float(fire_levels[idx]))])
	return {
		people = people.map(func(h: Human) -> Dictionary: return h.to_dict()),
		animals = animals.map(func(a: Animal) -> Dictionary: return a.to_dict()),
		next_animal_id = next_animal_id,
		fire_levels = fires,
		huts = _saved_huts(),
		stores = _saved_stores(),
		traps = _saved_traps(),
		acorn_amounts = save_acorns(),
		thing_amounts = thing_amounts.map(func(v: float) -> String: return ExactNumbers.encode(v)),
	}

static func from_dict(data: Dictionary) -> WorldState:
	var world := WorldState.new()
	for item: Dictionary in data.people:
		world.people.append(Human.from_dict(item))
	for item: Dictionary in data.get("animals", []):
		world.animals.append(Animal.from_dict(item))
	for t: Array in data.get("traps", []):
		world.traps[int(t[0])] = {x = ExactNumbers.decode(t[1]), y = ExactNumbers.decode(t[2]), age = int(t[3])}
	for key in data.get("huts", {}):
		world.huts[key] = ExactNumbers.decode(data.huts[key])
	for key in data.get("stores", {}):
		world.stores[key] = {}
		for item in data.stores[key]:
			world.stores[key][item] = ExactNumbers.decode(data.stores[key][item])
	world.next_animal_id = int(data.get("next_animal_id", world.animals.size() + 1))
	for pair: Array in data.get("fire_levels", []):
		world.fire_levels[int(pair[0])] = ExactNumbers.decode(pair[1], 1.0)
	for value in data.get("thing_amounts", []):
		world.thing_amounts.append(ExactNumbers.decode(value))
	world.load_acorns(data.get("acorn_amounts", []))
	return world
