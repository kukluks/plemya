class_name Human extends RefCounted
# Один человек из симуляции: только его данные и общий ход одного тика.
# Тело меняется само (body.gd), дело человек выбирает по нуждам и привычкам
# (choice.gd и habits.gd), а выбранное дело исполняют actions.gd.
# Картинка тут не нужна: если выключить экран, человек живёт точно так же.

const STEP := Balance.WALK_M_PER_HOUR * WorldTime.MINUTES_PER_TICK / 60.0   # метров за тик
const RUN_STEP := Balance.RUN_M_PER_HOUR * WorldTime.MINUTES_PER_TICK / 60.0   # бегом, когда совсем острая нужда
const WALK_AREA := 34.0          # если всё хорошо, бродить не дальше этого от центра

const HumanSave = preload("res://simulation/people/human_save.gd")
const BodyComponent = preload("res://simulation/people/components/body_state.gd")
var body := BodyComponent.new()

const MovementComponent = preload("res://simulation/people/components/movement_state.gd")
var movement := MovementComponent.new()

const ActionComponent = preload("res://simulation/people/components/action_state.gd")
var action := ActionComponent.new()

const HabitComponent = preload("res://simulation/people/components/habit_state.gd")
var habits := HabitComponent.new()

const PersonalityComponent = preload("res://simulation/people/components/personality.gd")

const MemoryComponent = preload("res://simulation/people/components/human_memory.gd")
const ExperienceComponent = preload("res://simulation/people/components/experience.gd")

var memory := MemoryComponent.new()
var experience := ExperienceComponent.new()

var personality := PersonalityComponent.new()

var id := 0
var name := ""
var pos: Vector2:
	get:
		return movement.pos
	set(value):
		movement.pos = value
var prev_pos: Vector2:
	get:
		return movement.prev_pos
	set(value):
		movement.prev_pos = value
var facing: float:
	get:
		return movement.facing
	set(value):
		movement.facing = value

# Потребности: 0 = совсем плохо, 100 = всё хорошо.
var food: float:
	get:
		return body.food
	set(value):
		body.food = value
var thirst: float:
	get:
		return body.thirst
	set(value):
		body.thirst = value
var energy: float:
	get:
		return body.energy
	set(value):
		body.energy = value
var warmth: float:
	get:
		return body.warmth
	set(value):
		body.warmth = value
var health: float:
	get:
		return body.health
	set(value):
		body.health = value
var age_ticks: int:
	get:
		return body.age_ticks
	set(value):
		body.age_ticks = value

# Что человек сейчас делает. phase: idle (думает/ждёт) | seek (идёт) | do (занят делом)
var phase: String:
	get:
		return action.phase
	set(value):
		action.phase = value
var verb: String:
	get:
		return action.verb
	set(value):
		action.verb = value
var need_name: String:
	get:
		return action.need_name
	set(value):
		action.need_name = value
var source: String:
	get:
		return action.source
	set(value):
		action.source = value
var target_kind: String:
	get:
		return action.target_kind
	set(value):
		action.target_kind = value
const TargetComponent = preload("res://simulation/people/components/action_target.gd")

var action_target: TargetComponent:
	get:
		return action.target

var thing_index: int:
	get:
		return action_target.object_index
	set(value):
		action_target.object_index = value

var target_pos: Vector2:
	get:
		return action_target.position
	set(value):
		action_target.position = value

var stand_pos: Vector2:
	get:
		return movement.stand_pos
	set(value):
		movement.stand_pos = value
var path: Array[Vector2]:
	get:
		return movement.path
	set(value):
		movement.path = value
var path_step: int:
	get:
		return movement.path_step
	set(value):
		movement.path_step = value
var wait_ticks: int:
	get:
		return action.wait_ticks
	set(value):
		action.wait_ticks = value
var work_left: int:
	get:
		return action.work_left
	set(value):
		action.work_left = value
var hurried: bool:
	get:
		return movement.hurried
	set(value):
		movement.hurried = value
var last_verb: String:
	get:
		return action.last_verb
	set(value):
		action.last_verb = value
var last_choice: Dictionary = {} # последнее решение и его причина (для проверки, не для игрока)
var why := ""                     # причина последнего решения простыми словами
# Только для панели «Почему?»: в сохранение не идёт и на решения не влияет.
var considered: Array = []        # из чего выбирал в прошлый раз: [{verb, score}]
var pending_command: Dictionary = {}  # намерение игрока, ждёт своей очереди

# Привычка: дело, которое уже получалось. Человек делает его снова,
# пока не появится причина поменять (см. habits.gd).
var habit_verb: String:
	get:
		return habits.habit_verb
	set(value):
		habits.habit_verb = value
var habit_count: int:
	get:
		return habits.habit_count
	set(value):
		habits.habit_count = value

# Несёное мясо в рационах и охота: кого гоним и когда можно ударить снова.
const InventoryComponent = preload("res://simulation/people/components/inventory.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")
const ActivityComponent = preload("res://simulation/people/components/activity_state.gd")
const EmotionComponent = preload("res://simulation/people/components/emotion_state.gd")
const RelationshipsComponent = preload("res://simulation/people/components/relationships.gd")

const GoalState = preload("res://simulation/goals/goal_state.gd")
const GoalArbiter = preload("res://simulation/goals/goal_arbiter.gd")

var goal := GoalState.new()

const PlanState = preload("res://simulation/plans/plan_state.gd")
const PlanMonitor = preload("res://simulation/plans/monitor.gd")
var plan := PlanState.new()
const Feelings = preload("res://simulation/people/feelings.gd")
var dead := false
var starving := 0          # тиков подряд на нуле здоровья
const Balance = preload("res://simulation/balance.gd")
const StoresMemory = preload("res://simulation/people/components/stores_memory.gd")
const SkillsComponent = preload("res://simulation/people/components/skills.gd")
const GearComponent = preload("res://simulation/people/components/gear.gd")
const KnowledgeComponent = preload("res://simulation/people/components/knowledge.gd")
var stores_memory := StoresMemory.new()
var skill_set := SkillsComponent.new()
var gear := GearComponent.new()
var knowledge := KnowledgeComponent.new()
var hut_known: Dictionary:
	get:
		return stores_memory.seen
	set(value):
		stores_memory.seen = value
var season_now := 0
var clothes: float:
	get:
		return gear.clothes
	set(value):
		gear.clothes = value
var tool: float:
	get:
		return gear.tool
	set(value):
		gear.tool = value
var trap_known: Dictionary:
	get:
		return stores_memory.trap
	set(value):
		stores_memory.trap = value
var family := 0      # кто живёт одним очагом: у семьи общие запасы
var person_id := -1  # к кому идёт просить
var skills: Dictionary:
	get:
		return skill_set.values
	set(value):
		skill_set.values = value

func skill(kind: String) -> float:
	return skill_set.level(kind)

# Навык растёт от нужды: пока того, что умеешь, хватает, учиться незачем.
# Неудача заставляет задуматься и сытого.
func practice(kind: String, success := true) -> void:
	if not success or wants_to_improve():
		skill_set.practice(kind)

func wants_to_improve() -> bool:
	return food < Balance.LEARN_FOOD or body.reserve < Balance.LEARN_RESERVE or cache_food() < Balance.LEARN_STORES

# Зимой без орудия лёд не пробить; умелый ловит чаще.
func fishing_factor(season_factor: float) -> float:
	var factor := season_factor
	if season_now == 3 and tool > 0.0:
		factor = maxf(factor, Balance.ICE_FISH_FACTOR)
	return factor * (1.0 + 0.6 * skill("fish"))

var winters := 0           # сколько зим пережил: бывалый готовится с лета

func is_stocking() -> bool:
	return goal.type == "stock_meat" or goal.type == "winter_stock"

func is_preparing() -> bool:
	return season_now == 2 or (season_now == 1 and winters > 0)

func carried_stores() -> float:
	return dry_meat + inventory.amount_of("plants")

func cache_food() -> float:
	return known_stored("dry_meat") + known_stored("plants")

# Сколько, по памяти человека, лежит в хижинах.
func known_stored(item: String) -> float:
	return stores_memory.amount(item, family)

var hour_now := 12.0       # час этого тика: ночью видно хуже
var plan_fire := 0.0       # что человек помнит о костре в этом тике (для монитора)
var action_event := -1      # запись в журнале о деле, которое идёт
var last_ok := true         # чем кончилось последнее дело
var inventory := InventoryComponent.new()
var activity := ActivityComponent.new()
var emotion := EmotionComponent.new()
var relationships := RelationshipsComponent.new()

# Compatibility properties for existing gameplay and UI.
var meat: float:
	get:
		return inventory.amount_of("meat")
	set(value):
		inventory.set_amount("meat", value)

var dry_meat: float:
	get:
		return inventory.amount_of("dry_meat")
	set(value):
		inventory.set_amount("dry_meat", value)

var wood: float:
	get:
		return inventory.amount_of("wood")
	set(value):
		inventory.set_amount("wood", value)

var hunt_animal_id: int:
	get:
		return activity.hunt_animal_id
	set(value):
		activity.hunt_animal_id = value

var strike_left: int:
	get:
		return activity.strike_left
	set(value):
		activity.strike_left = value

var hunt_ticks: int:
	get:
		return activity.hunt_ticks
	set(value):
		activity.hunt_ticks = value

var fish_caught: bool:
	get:
		return activity.fish_caught
	set(value):
		activity.fish_caught = value

var wide_search_at := -100000      # когда широкий поиск дороги был в последний раз (age_ticks)
var wide_search_pos := Vector2.INF # откуда он был: пока рядом, широкий поиск не повторяем

func _init(new_id: int, new_name: String, world_seed: int = 0) -> void:
	id = new_id
	name = new_name
	personality.generate(world_seed, new_id)

# Compatibility accessor for existing habit rules.
func is_lazy() -> bool:
	return personality.is_lazy()

# --- Потребности: простые числа от 0 до 100 ---
func get_need(need: String) -> float:
	if need == "wood":
		return inventory.amount_of("wood")
	return body.need_value(need)

func set_need(need: String, value: float) -> void:
	body.set_need(need, value)

func add_need(need: String, delta: float) -> void:
	body.add_need(need, delta)

func command(intent: Dictionary) -> void:
	var copy := {verb = str(intent.get("verb", "wander")), source = str(intent.get("source", "player"))}
	if intent.has("pos"):
		var raw: Variant = intent.pos
		if raw is Vector2:
			var p: Vector2 = raw
			copy.pos = [p.x, p.y]
		elif raw is Array and raw.size() == 2:
			copy.pos = raw
	pending_command = copy
	wait_ticks = 0

# --- Один тик человека ---
# Тик идёт в два прохода: сначала все смотрят и решают (think), потом все
# действуют (act). Поэтому решения не зависят от того, кто стоит первым в списке.
var turn := ""          # что делать во втором проходе: "seek" | "do" | ""
var worn_hut := Vector2.INF   # хижина, которую этот тик изнашивает
var wear := 0.0

func update(land: Land, world: WorldState, rng: RandomNumberGenerator, hour: float, cold := 1.0, season := 0, fish_factor := 1.0) -> void:
	think(land, world, rng, hour, cold, season, fish_factor)
	act(land, world, rng, fish_factor)

# Общий мир здесь только читается. Меняется лишь сам человек.
func think(land: Land, world: WorldState, rng: RandomNumberGenerator, hour: float, cold := 1.0, season := 0, fish_factor := 1.0) -> void:
	turn = ""
	worn_hut = Vector2.INF
	if dead:
		return
	hour_now = hour
	if season_now == 3 and season == 0:
		winters += 1
	season_now = season
	if season != 3 and meat > 0.0:
		meat *= 1.0 - Balance.RAW_SPOIL_PER_DAY / WorldTime.TICKS_PER_DAY
	movement.prev_pos = movement.pos
	body.age_ticks += 1
	BodyNeeds.live(self, land, world, hour, cold)
	Feelings.live(self, land)
	if dead:
		return
	PlanMonitor.sense(self)
	var mind := AgentView.new(self, world, land)
	mind.observe_hut()
	mind.observe_trap()
	if _should_rethink():
		GoalArbiter.update(goal, mind)
	plan_fire = mind.remembered_fire()
	PlanMonitor.check(self)
	match action.phase:
		"seek", "do":
			turn = action.phase
		_:
			if wait_ticks > 0:
				wait_ticks -= 1
			else:
				if not pending_command.is_empty():
					var forced := pending_command.duplicate()
					pending_command = {}
					plan.clear()
					if HumanActions.start_forced(self, forced, land, world, rng, season):
						return
				var view := AgentView.new(self, world, land)
				view.observe_surroundings()
				ActionChoice.decide(self, land, view, rng, season, fish_factor)

# Цели пересчитываются не каждый тик: когда человек свободен, в опасности,
# в крайней нужде, а в остальное время раз в несколько тиков (у каждого в свой).
func _should_rethink() -> bool:
	if action.is_idle() and wait_ticks <= 0:
		return true
	if age_ticks < plan.danger_until:
		return true
	if thirst < Balance.CRISIS_THIRST or food < Balance.CRISIS_FOOD or warmth < Balance.CRISIS_WARMTH or energy < Balance.CRISIS_ENERGY:
		return true
	return (age_ticks + id) % Balance.RETHINK_EVERY == 0

# Здесь человек меняет мир: идёт, берёт, кладёт, бьёт.
func act(land: Land, world: WorldState, rng: RandomNumberGenerator, fish_factor := 1.0) -> void:
	if worn_hut != Vector2.INF:
		world.mend_hut(worn_hut, -wear)
		worn_hut = Vector2.INF
	match turn:
		"seek":
			HumanActions.seek(self, land, world, rng)
		"do":
			HumanActions.work(self, world, rng, fish_factor, land)
	turn = ""

# Дело кончилось. Удачное дело становится привычкой, неудачное — нет:
# пустой куст привычкой не станет, человек пойдёт искать другой.
func finish_action(ok := true) -> void:
	last_ok = ok
	if not action.is_idle() and action.source == "ai":
		experience.learn_context(action.verb, action.target_kind, ok)
	if ok:
		Habits.remember(self, action.verb)

	action.finish()
	activity.reset()
	movement.clear_route()

func journal_done(journal: EventJournal, tick: int, causes: Array[int]) -> void:
	journal.add(tick, &"action_done", {verb = action.last_verb, ok = "yes" if last_ok else "no"}, id, causes)
	action_event = -1

func cancel_action() -> void:
	finish_action(false)

func face_toward(point: Vector2) -> void:
	movement.face_point(point)

# Запись и чтение — в human_save.gd.
func to_dict() -> Dictionary:
	return HumanSave.to_dict(self)

static func from_dict(data: Dictionary) -> Human:
	return HumanSave.from_dict(data)
