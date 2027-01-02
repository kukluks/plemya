extends RefCounted
# Планировщик и исполнитель: из цели делает список дел и ведёт по нему.
# Знает только то, что знает человек: его факты и предложенные ему варианты.

const Methods = preload("res://simulation/plans/methods_data.gd")
const Goap = preload("res://simulation/plans/goap.gd")
const ActionsData = preload("res://simulation/actions_data.gd")
const GoalProvider = preload("res://simulation/goals/goal_provider.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")
const Balance = preload("res://simulation/balance.gd")

const MAX_DEPTH := 5
const STEP_DISCOUNT := 0.95    # длинный план чуть менее привлекателен
const MAX_FAILS := 3           # столько провалов подряд — способ откладывается
const EXCLUDE_TICKS := 180 / WorldTime.MINUTES_PER_TICK
const BLOCK_TICKS := 60 / WorldTime.MINUTES_PER_TICK        # цель, для которой сейчас нет ни одного способа
const KEEP_BONUS := 1.15       # начатую цель не бросают из-за мелочи

# Какие из вариантов годятся сейчас. Пусто — плана нет, человек выбирает свободно.
static func choose(h: Human, view: AgentView, candidates: Array) -> Array:
	var plan = h.plan
	_settle(h)
	var known := GoalProvider.facts(view)
	if not plan.is_empty():
		if plan.goal == h.goal.type:
			var next := _matching(candidates, str(plan.steps[plan.step]))
			if _best(next) >= Balance.MIN_MEANINGFUL_SCORE:
				return next
		plan.clear()
	if h.goal.is_empty():
		return []

	# Текущая цель соперничает с прочими срочными и телесными: по дороге
	# за едой стоит напиться, если вода выгоднее, и не ждать, пока станет совсем худо.
	var goals: Array = [h.goal.type]
	for rule in GoalProvider.candidates(known):
		if rule.type != h.goal.type and (rule.get("body", false) or GoalProvider.is_urgent(rule, known)):
			goals.append(rule.type)

	# Сначала привычное: методы и свои рецепты.
	var options: Array = []
	for goal_type: String in goals:
		for method in Methods.METHODS:
			if method.task != goal_type or not GoalProvider.all_hold(method.when, known):
				continue
			for steps: Array in _expand_steps(method.steps, known, 2):
				options.append({goal = goal_type, method = method.name, steps = steps, origin = "habit"})
		for recipe in plan.recipes:
			if recipe.goal == goal_type:
				options.append({goal = goal_type, method = ">".join(PackedStringArray(recipe.steps)), steps = recipe.steps, origin = "learned"})
	var best := _pick(h, options, candidates)
	# Привычное не подходит или провалилось — придумать цепочку.
	if best.is_empty():
		options = []
		var state := _state(h, known, candidates)
		for goal_type: String in goals:
			for steps: Array in Goap.search(str(Goap.WANTS.get(goal_type, "")), state):
				options.append({goal = goal_type, method = ">".join(PackedStringArray(steps)), steps = steps, origin = "invented"})
		best = _pick(h, options, candidates)

	if best.is_empty():
		h.goal.block(h.goal.type, h.age_ticks + BLOCK_TICKS)
		return []
	if best.goal != h.goal.type:
		var rule := GoalProvider.rule_of(best.goal)
		h.goal.set_goal(rule.type, h.age_ticks, rule.what)
	plan.goal = best.goal
	plan.method = best.method
	plan.steps = best.steps.duplicate()
	plan.origin = best.origin
	plan.step = 0
	plan.log.append({type = &"plan_made", goal = plan.goal, method = plan.method, steps = " > ".join(PackedStringArray(plan.steps)), origin = plan.origin})
	return best.first

static func _pick(h: Human, options: Array, candidates: Array) -> Dictionary:
	var best_value := 0.0
	var best := {}
	for option: Dictionary in options:
		if option.steps.is_empty() or h.age_ticks < int(h.plan.excluded.get(option.goal + "/" + option.method, 0)):
			continue
		var first := _matching(candidates, str(option.steps[0]))
		var score := _best(first)
		if score < Balance.MIN_MEANINGFUL_SCORE:
			continue
		var value: float = score * pow(STEP_DISCOUNT, option.steps.size() - 1)
		if option.goal == h.goal.type:
			value *= KEEP_BONUS
		if value > best_value:
			best_value = value
			best = option.duplicate()
			best.first = first
	return best

# Что человек сейчас считает имеющимся.
static func _state(h: Human, known: Dictionary, candidates: Array) -> Dictionary:
	return {wood = known.wood >= 0.5, fire = known.fire >= 0.15, raw_meat = h.meat >= 0.8,
		food_carried = maxf(h.meat, h.carried_stores()) > Balance.CARRIED_FOOD_MIN,
		carcass = not _matching(candidates, "butcher").is_empty()}

# Удачная придуманная цепочка из нескольких дел становится рецептом.
static func _learn(h: Human) -> void:
	var plan = h.plan
	if plan.origin != "invented" or plan.steps.size() < 2:
		return
	var recipe := {goal = plan.goal, steps = plan.steps.duplicate()}
	if plan.recipes.has(recipe):
		return
	plan.recipes.append(recipe)
	plan.log.append({type = &"recipe_learned", goal = plan.goal, steps = " > ".join(PackedStringArray(plan.steps))})

# Дело кончилось: удачный шаг ведёт дальше, провал ломает план.
static func _settle(h: Human) -> void:
	var plan = h.plan
	if not plan.running:
		return
	plan.running = false
	var key: String = plan.goal + "/" + plan.method
	if plan.goal == "get_safe":
		plan.clear()
	elif h.last_ok:
		plan.fails.erase(key)
		plan.step += 1
		if plan.step >= plan.steps.size():
			_learn(h)
			plan.clear()
	else:
		plan.fails[key] = int(plan.fails.get(key, 0)) + 1
		if plan.fails[key] >= MAX_FAILS:
			plan.fails.erase(key)
			plan.excluded[key] = h.age_ticks + EXCLUDE_TICKS
		plan.log.append({type = &"plan_failed", goal = plan.goal, method = plan.method, verb = h.last_verb})
		plan.clear()

# Все цепочки дел, в которые раскрывается список шагов.
static func _expand_steps(steps: Array, known: Dictionary, depth: int) -> Array:
	var result: Array = [[]]
	for name: String in steps:
		var variants := _expand_task(name, known, depth)
		var joined: Array = []
		for head: Array in result:
			for tail: Array in variants:
				joined.append(head + tail)
		result = joined
	return result

static func _expand_task(name: String, known: Dictionary, depth: int) -> Array:
	if not ActionsData.of(name).is_empty():
		return [[name]]
	var result: Array = []
	if depth >= MAX_DEPTH:
		return result
	for method in Methods.METHODS:
		if method.task == name and GoalProvider.all_hold(method.when, known):
			result.append_array(_expand_steps(method.steps, known, depth + 1))
	return result

static func _matching(candidates: Array, action: String) -> Array:
	var result: Array = []
	for c in candidates:
		if c.get("action", "") == action:
			result.append(c)
	return result

static func _best(candidates: Array) -> float:
	var best := -INF
	for c in candidates:
		best = maxf(best, float(c.get("score", 0.0)))
	return best
