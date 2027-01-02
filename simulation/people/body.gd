class_name BodyNeeds extends RefCounted
const Balance = preload("res://simulation/balance.gd")
# Тело человека. Голод, жажда, тепло и усталость меняются сами каждый тик,
# безо всяких решений. Решения (что делать) живут в choice.gd, а тут только числа.

# Один тик тела: хочет есть и пить, устаёт, ночью остывает быстрее.
# У костра тепло прибавляется просто от близости огня.
# Полных запасов хватает примерно на 25 дней голода, набираются они за три недели.
const RESERVE_BURN := 100.0 / (25.0 * WorldTime.TICKS_PER_DAY)
const RESERVE_GAIN := 100.0 / (21.0 * WorldTime.TICKS_PER_DAY)

static func live(h: Human, land: Land, world: WorldState, hour: float, cold := 1.0) -> void:
	var fire_d := INF
	var fire_lv := 0.0
	for i in land.fire_indices:
		var d := h.pos.distance_to(land.things[i].pos)
		if d < fire_d:
			fire_d = d
			fire_lv = world.fire_at(i)
	if fire_d <= 4.5 and fire_lv > 0.0:
		h.add_need("warmth", Balance.FIRE_WARMTH_PER_HOUR * WorldTime.MINUTES_PER_TICK / 60.0 * fire_lv)   # гаснущий костёр греет слабее, погасший — не греет
	else:
		var night := hour < 6.0 or hour >= 19.0
		var shelter := 1.0
		if land.from_hut(h.pos) < 4.5:   # стены держат ветер, пока целы
			shelter = lerpf(1.0, 0.4, world.hut_condition(land.nearest_hut(h.pos)))
		shelter *= 1.0 - Balance.CLOTHES_WARMTH * h.clothes
		h.add_need("warmth", -((Balance.COLD_NIGHT_PER_HOUR if night else Balance.COLD_DAY_PER_HOUR) * WorldTime.MINUTES_PER_TICK / 60.0) * cold * shelter)   # зимой остывает быстрее
	h.tool = maxf(0.0, h.tool - Balance.TOOL_WEAR)
	h.clothes = maxf(0.0, h.clothes - Balance.CLOTHES_WEAR)
	var hut := land.nearest_hut(h.pos)
	if hut != Vector2.INF:
		h.worn_hut = hut   # износ запишется во втором проходе
		h.wear = Balance.HUT_DECAY * cold * cold
	var asleep: bool = h.phase == "do" and h.verb == "sleep"
	h.add_need("food", -(Balance.SLEEP_DRAIN if asleep else 1.0) * Balance.FOOD_PER_HOUR * WorldTime.MINUTES_PER_TICK / 60.0)
	h.add_need("thirst", -(Balance.SLEEP_DRAIN if asleep else 1.0) * Balance.WATER_PER_HOUR * WorldTime.MINUTES_PER_TICK / 60.0)
	if not (h.phase == "do" and h.verb in ["rest", "sleep"]):
		h.add_need("energy", -Balance.ENERGY_PER_HOUR * WorldTime.MINUTES_PER_TICK / 60.0)
	# Пустой желудок — ещё не беда: сначала тело тратит свои запасы.
	if h.food <= 0.1:
		h.body.reserve = maxf(0.0, h.body.reserve - RESERVE_BURN)
	elif h.food > 50.0:
		h.body.reserve = minf(100.0, h.body.reserve + RESERVE_GAIN)
	if h.body.reserve < 40.0 and not (h.phase == "do" and h.verb in ["rest", "sleep"]):
		h.add_need("energy", -Balance.TIRED_EXTRA_PER_HOUR * WorldTime.MINUTES_PER_TICK / 60.0)   # истощённый устаёт быстрее
	if h.body.reserve <= 0.0 or h.thirst <= 0.1 or h.energy <= 0.1 or h.warmth <= 0.1:
		h.health = clampf(h.health - Balance.HARM_PER_HOUR * WorldTime.MINUTES_PER_TICK / 60.0, 0.0, 100.0)
	elif (h.food > 30.0 or h.body.reserve > 40.0) and h.thirst > 30.0 and h.warmth > 30.0:
		h.health = clampf(h.health + Balance.HEAL_PER_HOUR * WorldTime.MINUTES_PER_TICK / 60.0, 0.0, 100.0)

# Ниже этого числа человек уже сам идёт этим заниматься, а не когда-нибудь потом.
static func threshold_of(need: String) -> float:
	match need:
		"thirst": return 55.0
		"food": return 60.0
		"warmth": return 50.0
		"energy": return 45.0
		"wood": return 3.0     # охапка полная — ещё не надо
	return 0.0

# Острая нужда значит намного больше лёгкой, поэтому квадрат.
static func urgency_of(h: Human, need: String) -> float:
	var missing := clampf(1.0 - h.get_need(need) / 100.0, 0.0, 1.0)
	return missing * missing

# Насколько человеку сейчас неудобно: устал, замёрз или болит.
# 0 — всё хорошо, 1 — совсем плохо. По этой цифре привычки слабеют:
# если больно и холодно, человек скорее передохнет, чем будет делать как всегда.
static func discomfort(h: Human) -> float:
	var bad := 0.0
	if h.energy < 40.0:
		bad += (40.0 - h.energy) / 40.0 * 0.5
	if h.warmth < 35.0:
		bad += (35.0 - h.warmth) / 35.0 * 0.3
	if h.health < 50.0:
		bad += 0.2 + (50.0 - h.health) / 250.0
	return clampf(bad, 0.0, 1.0)
