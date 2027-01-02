extends RefCounted
# Монитор: следит, не пора ли бросить начатое — опасность или крайняя нужда.

const Feelings = preload("res://simulation/people/feelings.gd")
const GoalProvider = preload("res://simulation/goals/goal_provider.gd")

const HURT_NOTICE := 1.0      # потеря здоровья за тик, которую замечают как удар
const DANGER_TICKS := 120 / WorldTime.MINUTES_PER_TICK   # два часа
const DEFERRABLE := ["gather", "dry", "wander", "forage"]

# До выбора цели: заметить удар.
static func sense(h: Human) -> void:
	if h.plan.seen_health - h.health > HURT_NOTICE:
		h.plan.danger_until = h.age_ticks + DANGER_TICKS
		Feelings.hurt(h, "boar" if h.verb == "hunt" else "wolf")
		if h.phase != "idle" and h.source == "ai" and h.verb != "flee":
			_interrupt(h, "удар")
	h.plan.seen_health = h.health

# После выбора цели: появилась новая срочная цель — бросить постороннее дело.
static func check(h: Human) -> void:
	var rule := GoalProvider.rule_of(h.goal.type)
	var urgent: bool = not rule.is_empty() and GoalProvider.is_urgent(rule, {
		thirst = h.thirst, food = h.food, warmth = h.warmth, energy = h.energy, wood = h.wood,
		fire = h.plan_fire, danger = 1.0 if h.age_ticks < h.plan.danger_until else 0.0})
	if not urgent:
		h.plan.alarm = ""
		return
	if h.plan.alarm == h.goal.type:
		return
	h.plan.alarm = h.goal.type
	if h.phase == "idle" or h.source != "ai" or h.plan.goal == h.goal.type or rule.verbs.has(h.verb):
		return
	# Бросают только то, что можно отложить. Начатую добычу еды и воды доводят
	# до конца: проверка на сидах показала, что иначе человек голодает чаще.
	if DEFERRABLE.has(h.verb):
		_interrupt(h, h.goal.type)

# Прерывание — не провал: опыт и привычка из него не складываются.
static func _interrupt(h: Human, reason: String) -> void:
	h.plan.log.append({type = &"action_interrupted", verb = h.verb, reason = reason})
	h.plan.clear()
	h.action.finish()
	h.activity.reset()
	h.movement.clear_route()
