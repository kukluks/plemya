extends RefCounted
# Переводит состояние человека в факты и проверяет по ним правила из данных.

const Balance = preload("res://simulation/balance.gd")
const GoalsData = preload("res://simulation/goals/goals_data.gd")

# Только то, что человек знает сам: тело, запасы и память о костре.
static func facts(view) -> Dictionary:
	var h = view.human
	return {
		thirst = h.thirst, food = h.food, warmth = h.warmth, energy = h.energy,
		wood = h.wood, meat = h.meat, dry_meat = h.dry_meat,
		stored_meat = h.meat + h.dry_meat,
		tool = h.tool,
		trap_due = 1.0 if view.trap_ready() or (not view.has_trap() and h.wood >= 1.0) else 0.0,
		clothes = h.clothes,
		hide = h.inventory.amount_of("hide"),
		hut = view.hut_condition(view.land.nearest_hut(h.pos)),
		preparing = 1.0 if h.is_preparing() else 0.0,
		cache_food = h.cache_food(),
		carried = h.carried_stores(),
		cache_wood = h.known_stored("wood"),
		stores_missing = 1.0 if h.cache_food() < Balance.CACHE_FOOD_CAP or h.known_stored("wood") < Balance.CACHE_WOOD_GOAL else 0.0,
		fire = view.remembered_fire(),
		danger = 1.0 if h.age_ticks < h.plan.danger_until else 0.0,
	}

static func holds(condition: Array, known: Dictionary) -> bool:
	var value := float(known[condition[0]])
	var limit := float(condition[2])
	match str(condition[1]):
		"<": return value < limit
		"<=": return value <= limit
		">": return value > limit
		">=": return value >= limit
	push_error("Неизвестный знак в GOAL_RULES: " + str(condition[1]))
	return false

static func all_hold(conditions: Array, known: Dictionary) -> bool:
	for condition in conditions:
		if not holds(condition, known):
			return false
	return true

static func any_holds(conditions: Array, known: Dictionary) -> bool:
	for condition in conditions:
		if holds(condition, known):
			return true
	return false

static func is_urgent(rule: Dictionary, known: Dictionary) -> bool:
	return not rule.urgent.is_empty() and all_hold(rule.urgent, known)

# Все правила, по которым сейчас может появиться цель.
static func candidates(known: Dictionary) -> Array:
	var result: Array = []
	for rule in GoalsData.GOAL_RULES:
		if all_hold(rule.start, known) and not all_hold(rule.done, known) and not any_holds(rule.drop, known):
			result.append(rule)
	return result

static func rule_of(type: String) -> Dictionary:
	for rule in GoalsData.GOAL_RULES:
		if rule.type == type:
			return rule
	return {}
