class_name Simulation extends RefCounted
# Сердце игры. Один вызов step() = мир прожил один тик (6 игровых минут).
# Здесь нельзя использовать Node, delta, обычный randf() и всё из presentation/.

const SimProfiler = preload("res://simulation/diagnostics/simulation_profiler.gd")

const ActionRecorder = preload("res://simulation/history/action_recorder.gd")
const SaveCheck = preload("res://simulation/save_check.gd")
const Balance = preload("res://simulation/balance.gd")
const NAMES := ["Аран", "Бера", "Тол", "Уна", "Кай", "Ила", "Ром", "Сая"]
const SAVE_VERSION := 10   # с 10-й версии год 120 дней; старые сохранения не годятся
const FIRE_DECAY := 0.35 / WorldTime.TICKS_PER_DAY   # уровень костра за тик: полный костёр живёт без дров почти три дня

var land := Land.get_shared()            # карта, она не меняется
var time := WorldTime.new()
var world := WorldState.new()
var journal := EventJournal.new()
var environment := EnvironmentProvider.new()   # погода и плодородие по сезонам
var rng := RandomNumberGenerator.new()   # единственный источник случайности
var _person_rng := RandomNumberGenerator.new()   # заново засевается из rng перед каждым человеком

static func create(seed_value: int, people := 1) -> Simulation:
	var sim := Simulation.new()
	sim.rng.seed = seed_value
	sim.time.tick = WorldTime.START_TICK
	for i in people:   # в игре пока один; больше — для тестов и замеров
		var human := Human.new(i, NAMES[i % NAMES.size()], seed_value)
		if i > 0:
			human.pos = sim.land.free_spot_near(sim.world.people[0].pos + Vector2(2.0, 0).rotated(i * TAU / people))
			human.prev_pos = human.pos
		_give_start_skills(human, seed_value)
		human.family = i % 2   # два очага
		sim.world.people.append(human)
	sim.world.ensure_amounts(sim.land)
	sim.world.ensure_fires(sim.land)
	AnimalWorld.spawn(sim.land, sim.world, sim.rng, sim.environment.game(sim.time.season()))
	sim.journal.add(sim.time.tick, &"world_created")
	return sim

func step() -> void:
	var profile_active := SimProfiler.enabled
	var profile_start := 0
	var profile_mark := 0

	if profile_active:
		SimProfiler.begin_tick()
		profile_start = Time.get_ticks_usec()
	time.tick += 1
	if time.is_season_start():
		if time.season() == 2:
			world.refresh_acorns()
		journal.add(time.tick, &"season_started", {season = WorldTime.SEASONS[time.season()]})
	if time.tick % WorldTime.TICKS_PER_DAY == 0:
		regrow_food()
		spoil_daily()
	var season_now := time.season()

	if profile_active:
		profile_mark = Time.get_ticks_usec()
		SimProfiler.tick_environment = profile_mark - profile_start
	world.bad_winter = season_now == 3 and environment.bad_winter(rng.seed, time.day() / WorldTime.DAYS_PER_YEAR)
	_update_people(season_now)
	if profile_active:
		SimProfiler.tick_people = Time.get_ticks_usec() - profile_mark
		profile_mark = Time.get_ticks_usec()

	AnimalWorld.update_all(self)

	if profile_active:
		SimProfiler.tick_animals = Time.get_ticks_usec() - profile_mark
		profile_mark = Time.get_ticks_usec()
	for animal in world.animals:
		if animal.dead and not animal.logged:
			animal.logged = true
			journal.add(time.tick, &"animal_died", {species = animal.species, cause = animal.death_cause, meat = animal.carcass}, animal.id)
	burn_fires()

	if profile_active:
		var profile_end := Time.get_ticks_usec()
		SimProfiler.tick_environment += profile_end - profile_mark
		SimProfiler.end_tick(time.tick, profile_end - profile_start)

# Жребий на каждый тик решает, кто раньше дотянется до общей вещи.
# Место в списке ни на что не влияет; вся случайность — из rng мира.
func _update_people(season_now: int) -> void:
	var tick_seed := rng.randi()
	var turns: Array = world.people.duplicate()
	turns.sort_custom(func(a: Human, b: Human) -> bool:
		var ka := hash([tick_seed, a.id])
		var kb := hash([tick_seed, b.id])
		return a.id < b.id if ka == kb else ka < kb)
	var cold := environment.cold(season_now)
	var fish := environment.fish(season_now)
	if world.bad_winter:
		cold *= Balance.BAD_WINTER_COLD
		fish *= Balance.BAD_WINTER_FISH
	var was_busy := {}
	world.animal_index.begin_update(world.animals)
	for human: Human in turns:
		was_busy[human.id] = human.phase != "idle"
		_person_rng.seed = hash([tick_seed, human.id, 0])   # у каждого свои кости
		human.think(land, world, _person_rng, time.hour(), cold, season_now, environment.fish(season_now))   # о плохом годе заранее не знают
	for human: Human in turns:
		_person_rng.seed = hash([tick_seed, human.id, 1])
		human.act(land, world, _person_rng, fish)
	world.animal_index.finish_update()
	for human: Human in turns:
		ActionRecorder.record(journal, time.tick, human, was_busy[human.id])
		if human.dead and human.starving == Human.Feelings.DEATH_TICKS:
			journal.add(time.tick, &"death", {cause = "истощение"}, human.id)
			human.starving += 1

# Свои кости, чтобы не сдвигать rng мира.
static func _give_start_skills(human: Human, seed_value: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([seed_value, human.id, "skills"])
	for kind in Balance.START_SKILLS:
		var span: Array = Balance.START_SKILLS[kind]
		human.skills[kind] = dice.randf_range(span[0], span[1])

# Костёр горит сам по себе и гаснет. Подложенные дрова поднимают уровень
# до этого места в тике, поэтому здесь же видно «погас» и «разжёгся».
func burn_fires() -> void:
	for idx in world.fire_levels.keys():
		var level_now := float(world.fire_levels[idx])
		if level_now > 0.0 and bool(world.fire_was_out.get(idx, false)):
			world.fire_was_out[idx] = false
			journal.add(time.tick, &"fire_lit", {thing_index = float(idx)})
		if level_now <= 0.0:
			continue
		var now := maxf(0.0, level_now - FIRE_DECAY)
		world.fire_levels[idx] = now
		if now <= 0.0:
			world.fire_was_out[idx] = true
			journal.add(time.tick, &"fire_out", {thing_index = float(idx)})

# Намерение игрока идёт тем же путём, что и выбор самого человека.
func command_human(human_id: int, act: String, at := Vector2.INF) -> bool:
	for human in world.people:
		if human.id == human_id:
			var intent := {verb = act, source = "player"}
			if at != Vector2.INF:
				intent.pos = at
			human.command(intent)
			return true
	return false

# Ягоды отрастают раз в сутки, смотря по сезону. Зимой прошлогодние мёрзнут и опадают.
func regrow_food() -> void:
	var season := time.season()
	var growth := environment.growth(season)
	for i in land.bush_indices:
		if i >= world.thing_amounts.size():
			continue
		if season == 3:
			world.thing_amounts[i] = maxf(0.0, world.thing_amounts[i] - 0.5)
		else:
			world.thing_amounts[i] = minf(land.things[i].amount, world.thing_amounts[i] + 0.35 * growth)
	# Дрова на деревьях отрастают тихо: ветки снова появляются за недели.
	for i in land.tree_indices:
		if i < world.thing_amounts.size():
			world.thing_amounts[i] = minf(land.things[i].amount, world.thing_amounts[i] + 0.04)

# Сушёное мясо портится понемногу каждый день; сырое — каждый тик в human.gd (зимой мёрзнет).
func spoil_daily() -> void:
	for human in world.people:
		if human.dry_meat > 0.0:
			human.dry_meat *= 0.995   # сушёное хранится долго, но не вечно
			if human.dry_meat < 0.02:
				human.dry_meat = 0.0

func run_days(days: int) -> void:
	for i in days * WorldTime.TICKS_PER_DAY:
		step()

# --- Сохранение ---

func to_dict() -> Dictionary:
	return {
		version = SAVE_VERSION,
		tick = time.tick,
		# Строками, потому что JSON портит такие большие числа.
		rng_seed = str(rng.seed),
		rng_state = str(rng.state),
		world = world.to_dict(),
		journal = journal.to_array(),
	}

func to_json() -> String:
	return JSON.stringify(to_dict(), "", true, true)

# Возвращает null, если текст не похож на сохранение этой версии.
static func from_json(text: String) -> Simulation:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return null
	var data: Dictionary = json.data
	if not SaveCheck.valid_save(data):
		return null

	# Validation is deliberately completed before constructing runtime objects:
	# malformed nested data must never leave a half-loaded simulation behind.
	var sim := Simulation.new()
	sim.time.tick = int(data.tick)
	sim.rng.seed = int(data.rng_seed)
	sim.rng.state = int(data.rng_state)
	sim.world = WorldState.from_dict(data.world)
	sim.world.ensure_amounts(sim.land)
	sim.world.ensure_fires(sim.land)
	sim.journal = EventJournal.from_array(data.journal)
	return sim

# Отпечаток мира. Два мира одинаковы, только если отпечатки совпали.
func fingerprint() -> String:
	return to_json().sha256_text().left(12)
