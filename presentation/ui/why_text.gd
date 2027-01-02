class_name WhyText extends RefCounted
# Отвечает на «почему?» про одного человека простыми словами.
# Только читает. Методы AgentView не зовёт: они обновляют память.

const GoalProvider = preload("res://simulation/goals/goal_provider.gd")
const HumanMemory = preload("res://simulation/people/components/human_memory.gd")

const FACTS := {thirst = "вода", food = "сытость", warmth = "тепло", energy = "силы", wood = "дров при себе",
	meat = "свежего мяса", dry_meat = "сушёного мяса", stored_meat = "мяса всего", tool = "орудие", trap_due = "пора к силку",
	clothes = "одежда", hide = "шкур", hut = "хижина цела", preparing = "пора готовиться к зиме", cache_food = "еды в запасе",
	carried = "еды при себе", cache_wood = "дров в запасе", stores_missing = "запасы неполны", fire = "костёр", danger = "опасность"}
const YES_NO := ["trap_due", "preparing", "stores_missing", "danger"]
const SHARES := ["tool", "clothes", "hut", "fire"]
const LOG_TYPES := [&"gift", &"refused", &"gave", &"seen_taking"]

static func why(sim: Simulation, h: Human) -> String:
	return "\n\n".join([_goal(h), _choice(h), _memory(sim, h), _others(sim, h)].filter(func(t: String) -> bool: return not t.is_empty()))

static func _goal(h: Human) -> String:
	if h.goal.is_empty():
		return "ЗАЧЕМ\nЦели нет: ничего не беспокоит."
	var text := "ЗАЧЕМ\nХочет " + str(HumanPanel.GOALS.get(h.goal.type, h.goal.type)) + "."
	var seen: Array[String] = []
	for condition: Array in GoalProvider.rule_of(h.goal.type).get("start", []):
		var fact := str(condition[0])
		if h.goal.seen.has(fact):
			seen.append(_fact(fact, float(h.goal.seen[fact])))
	if not seen.is_empty():
		text += " Когда решил: " + ", ".join(seen) + "."
	return text

static func _fact(fact: String, value: float) -> String:
	var name := str(FACTS.get(fact, fact))
	if fact in YES_NO:
		return name if value > 0.5 else "не " + name
	if fact in SHARES:
		return "%s %d%%" % [name, roundi(value * 100.0)]
	return "%s %d" % [name, roundi(value)]

static func _choice(h: Human) -> String:
	var lines: Array[String] = ["ПОЧЕМУ ЭТО ДЕЛО", h.why if not h.why.is_empty() else "ещё не решал"]
	if h.considered.size() > 0:
		var top := maxf(1.0, float(h.considered[0].score))
		lines.append("Выбирал из (привлекательность):")
		for option: Dictionary in h.considered.slice(0, 4):
			lines.append("  %s — %d%%" % [_verb(str(option.verb)), roundi(maxf(0.0, option.score) * 100.0 / top)])
	return "\n".join(lines)

static func _verb(verb: String) -> String:
	return str(HumanPanel.VERBS.get(verb, "ест из запаса" if verb == "eat_inventory" else verb))

static func _memory(sim: Simulation, h: Human) -> String:
	var lines: Array[String] = ["ПОМНИТ"]
	if not h.hut_known.is_empty():
		lines.append("В своих запасах еды %d, дров %d." % [roundi(h.cache_food()), roundi(h.known_stored("wood"))])
		var theirs := h.stores_memory.others_food(h.family)
		if theirs > 0.0:
			lines.append("Видел чужую еду в хижине: %d." % roundi(theirs))
	lines.append("Свой силок стоит." if not h.trap_known.is_empty() else "Силка нет.")
	var animals := 0
	var carcasses := 0
	for key: String in h.memory.facts:
		if h.age_ticks - int(h.memory.facts[key][1]) <= HumanMemory.LIFETIME:
			animals += int(key.begins_with("animal:"))
			carcasses += int(key.begins_with("carcass:"))
	lines.append("Где видел зверей: %d, туши: %d." % [animals, carcasses])
	return "\n".join(lines)

static func _others(sim: Simulation, h: Human) -> String:
	var lines: Array[String] = []
	for other in sim.world.people:
		if other == h:
			continue
		var words: Array[String] = ["своя семья" if other.family == h.family else "чужая семья"]
		if other.dead:
			words.append("умер")
		_feeling(words, h.relationships.value(other.id, "trust"), "немного доверяет", "доверяет", "не доверяет")
		_feeling(words, h.relationships.value(other.id, "attachment"), "чуть привязан", "привязан", "")
		_feeling(words, h.relationships.value(other.id, "resentment"), "слегка обижен", "сильно обижен", "")
		if h.relationships.value(other.id, "debt") >= 0.1:
			words.append("должен за еду")
		lines.append("%s: %s." % [other.name, ", ".join(words)])
		lines.append_array(_deeds(sim, h, other))
	return "" if lines.is_empty() else "К ДРУГИМ\n" + "\n".join(lines)

static func _feeling(words: Array[String], value: float, some: String, much: String, against: String) -> void:
	if value >= 0.5:
		words.append(much)
	elif value >= 0.1:
		words.append(some)
	elif value <= -0.1 and not against.is_empty():
		words.append(against)

# Последние три поступка между двумя людьми.
static func _deeds(sim: Simulation, h: Human, other: Human) -> Array[String]:
	var found: Array[String] = []
	var events := sim.journal.events
	var i := events.size() - 1
	while i >= 0 and found.size() < 3:
		var e: SimEvent = events[i]
		i -= 1
		if not e.type in LOG_TYPES:
			continue
		var partner := int(e.data.get("from", e.data.get("to", e.data.get("by", -1.0))))
		var mine := e.actor == h.id and partner == other.id
		var theirs := e.actor == other.id and partner == h.id
		if not mine and not theirs:
			continue
		var text := ""
		match e.type:
			&"gift": text = "получил еду" if mine else "дал еды"
			&"refused": text = "получил отказ" if mine else "отказал в еде"
			&"gave": text = "отнёс еду" if mine else "получил принесённую еду"
			&"seen_taking": text = "видели, как брал из чужой кучи" if mine else "видел, как тот брал из чужой кучи"
		found.push_front("  %s — %s" % [day_and_hour(e.tick), text])
	return found

static func day_and_hour(tick: int) -> String:
	var time := WorldTime.new()
	time.tick = tick
	return time.text().trim_prefix(time.text().get_slice(", ", 0) + ", ")   # как наверху, без года
