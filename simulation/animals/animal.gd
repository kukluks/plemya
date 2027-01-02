class_name Animal extends RefCounted
# Одно животное: только его данные и вид. Что оно делает каждый тик —
# решает AnimalWorld (animals.gd), а картинку рисует animal_view.gd.
# Убитое животное остаётся тут же как туша: мясо можно разделать, пока
# оно не испортилось, и его могут объесть волки.

var id := 0
var species := "deer"
var pos := Vector2.ZERO
var prev_pos := Vector2.ZERO    # где был тик назад, нужно для плавного движения на экране
var facing := 0.0
var state := "graze"            # graze | walk | drink | sleep | flee | hunt | eat | carcass
var state_left := 0             # тиков осталось в этом состоянии
var target_pos := Vector2.ZERO  # куда сейчас идёт
var anchor := Vector2.ZERO      # дом: вокруг него животное живёт
var herd := -1                  # номер стада, -1 = одиночка
var hunger := 80.0              # 100 = сыт, 0 = голоден
var thirst_ticks := 0           # тиков с последнего питья
var stamina := 100.0            # выносливость: долгая гонка утомляет
var health := 3.0               # удары, которые животное выдержит
var age_days := 133             # взрослое к ADULT_DAYS, до того растёт
var breed_cooldown := 0         # дней до следующего потомства
var hurt_left := 0              # тиков до следующего удара охотника/волка
var zigzag_dir := 0.0           # кролик бежит зигзагом
var zigzag_left := 0
# Скорости вида, записанные на животное один раз при рождении:
# каждый тик искать их в общей таблице дольше, чем идти.
var walk_sp := 1.0
var flee_sp := 2.0
var run_sp := 2.0
var eye_r := 20.0
var drain_sp := 0.5
var thirst_limit := 1000           # тиков без воды, потом само идёт к реке
var threat_pos := Vector2.INF     # кого боимся прямо сейчас (проверяется не каждый тик)
var threat_left := 0              # тиков до следующей проверки опасности
var prey_id := -1                 # волчья добыча: кого гоним
var scan_left := 0                # тиков до следующего поиска добычи
var dead := false
var carcass := 0.0              # сколько мяса осталось в туше (рационов)
var death_cause := ""           # human | wolf | winter | old
var logged := false             # смерть уже записана в журнал?
var removed := false            # туша испортилась/объедена — животного больше нет

# Виды одной таблицей: характер, скорость и цена туши.
# Скорости и расход выносливости — в игровой час; drink_after — часов без воды.
# Таблица общая и только читается — врать её на каждый вызов дорого.
const ADULT_DAYS := 180 / WorldTime.YEAR_SQUEEZE   # полтора года
const Balance = preload("res://simulation/balance.gd")
const SPECIES := {
	deer = {hp = 3.0, meat = 8.0, eye = 26.0, walk = 11.0, flee = 29.0, run = 29.0, drain = 5.5, range = 90.0, drink_after = 140, max_age = 867, cap = 36},
	rabbit = {hp = 1.0, meat = 2.0, eye = 20.0, walk = 8.0, flee = 30.5, run = 30.5, drain = 13.0, range = 40.0, drink_after = 260, max_age = 300, cap = 30},
	boar = {hp = 4.0, meat = 6.0, eye = 18.0, walk = 10.0, flee = 25.0, run = 25.0, drain = 8.0, range = 110.0, drink_after = 90, max_age = 733, cap = 12},
	wolf = {hp = 4.0, meat = 5.0, eye = 85.0, walk = 17.0, flee = 30.0, run = 30.5, drain = 3.5, range = 420.0, drink_after = 120, max_age = 800, cap = 6},
}

static func species_of(name: String) -> Dictionary:
	return SPECIES.get(name, SPECIES.deer)

func stat(key: String) -> float:
	return float(species_of(species).get(key, 0.0))

# Записать скорости вида в поля (при рождении и после загрузки).
func cache_stats() -> void:
	var t := species_of(species)
	walk_sp = float(t.walk) * Balance.ANIMAL_PACE * WorldTime.MINUTES_PER_TICK / 60.0
	flee_sp = float(t.flee) * Balance.ANIMAL_PACE * WorldTime.MINUTES_PER_TICK / 60.0
	run_sp = float(t.run) * Balance.ANIMAL_PACE * WorldTime.MINUTES_PER_TICK / 60.0
	eye_r = float(t.eye)
	drain_sp = float(t.drain) * WorldTime.MINUTES_PER_TICK / 60.0
	var jitter := 0.85 + 0.3 * float(id * 37 % 100) / 100.0
	thirst_limit = int(float(t.drink_after) * 10.0 * jitter * (6.0 / WorldTime.MINUTES_PER_TICK))

func is_predator() -> bool:
	return species == "wolf"

func is_prey() -> bool:
	return species != "wolf"

# Туша ли это ещё: мертво и мясо осталось.
func is_carcass() -> bool:
	return dead and not removed and carcass > 0.05

# Детёныши меньше взрослых и растут примерно полгода.
func growth() -> float:
	if age_days >= ADULT_DAYS:
		return 1.0
	return 0.42 + 0.58 * float(age_days) / ADULT_DAYS

func is_adult() -> bool:
	return age_days >= ADULT_DAYS and not dead

# Смерть: зимой и от старости туша беднее, чем от охотника или волка.
func die(cause: String) -> void:
	if dead:
		return
	dead = true
	state = "carcass"
	death_cause = cause
	var rich := 1.0
	if cause == "winter" or cause == "old":
		rich = 0.5
	carcass = stat("meat") * rich * growth()
	state_left = 0

# --- Сохранение (числа — только через ExactNumbers) ---
func to_dict() -> Dictionary:
	return {
		id = id, species = species,
		pos = [ExactNumbers.encode(pos.x), ExactNumbers.encode(pos.y)],
		facing = ExactNumbers.encode(facing), state = state, state_left = state_left,
		target_pos = [ExactNumbers.encode(target_pos.x), ExactNumbers.encode(target_pos.y)],
		anchor = [ExactNumbers.encode(anchor.x), ExactNumbers.encode(anchor.y)], herd = herd,
		hunger = ExactNumbers.encode(hunger), thirst_ticks = thirst_ticks, stamina = ExactNumbers.encode(stamina),
		health = ExactNumbers.encode(health), age_days = age_days, breed_cooldown = breed_cooldown,
		hurt_left = hurt_left, zigzag_dir = ExactNumbers.encode(zigzag_dir), zigzag_left = zigzag_left,
		threat_pos = [ExactNumbers.encode(threat_pos.x), ExactNumbers.encode(threat_pos.y)], threat_left = threat_left, prey_id = prey_id, scan_left = scan_left,
		dead = dead, carcass = ExactNumbers.encode(carcass), death_cause = death_cause, logged = logged, removed = removed,
	}

static func from_dict(data: Dictionary) -> Animal:
	var a := Animal.new()
	a.id = int(data.get("id", 0))
	a.species = str(data.get("species", "deer"))
	var p: Array = data.get("pos", [0.0, 0.0])
	a.pos = Vector2(ExactNumbers.decode(p[0]), ExactNumbers.decode(p[1]))
	a.prev_pos = a.pos
	a.facing = ExactNumbers.decode(data.get("facing", 0.0))
	a.state = str(data.get("state", "graze"))
	a.state_left = int(data.get("state_left", 0))
	var t: Array = data.get("target_pos", [a.pos.x, a.pos.y])
	a.target_pos = Vector2(ExactNumbers.decode(t[0]), ExactNumbers.decode(t[1]))
	var home: Array = data.get("anchor", [a.pos.x, a.pos.y])
	a.anchor = Vector2(ExactNumbers.decode(home[0]), ExactNumbers.decode(home[1]))
	a.herd = int(data.get("herd", -1))
	a.hunger = ExactNumbers.decode(data.get("hunger", 80.0), 80.0)
	a.thirst_ticks = int(data.get("thirst_ticks", 0))
	a.stamina = ExactNumbers.decode(data.get("stamina", 100.0), 100.0)
	a.health = ExactNumbers.decode(data.get("health", 3.0), 3.0)
	a.age_days = int(data.get("age_days", 133))
	a.breed_cooldown = int(data.get("breed_cooldown", 0))
	a.hurt_left = int(data.get("hurt_left", 0))
	a.zigzag_dir = ExactNumbers.decode(data.get("zigzag_dir", 0.0))
	a.zigzag_left = int(data.get("zigzag_left", 0))
	var th: Array = data.get("threat_pos", [INF, INF])
	var thx := ExactNumbers.decode(th[0])
	a.threat_pos = Vector2.INF if is_inf(thx) else Vector2(thx, ExactNumbers.decode(th[1]))
	a.threat_left = int(data.get("threat_left", 0))
	a.prey_id = int(data.get("prey_id", -1))
	a.scan_left = int(data.get("scan_left", 0))
	a.dead = bool(data.get("dead", false))
	a.carcass = ExactNumbers.decode(data.get("carcass", 0.0))
	a.death_cause = str(data.get("death_cause", ""))
	a.logged = bool(data.get("logged", false))
	a.removed = bool(data.get("removed", false))
	a.cache_stats()
	return a
