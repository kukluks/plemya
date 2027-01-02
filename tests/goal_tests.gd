extends SceneTree

const GoalsData = preload("res://simulation/goals/goals_data.gd")
const GoalProvider = preload("res://simulation/goals/goal_provider.gd")
const GoalArbiter = preload("res://simulation/goals/goal_arbiter.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")

var failed := false

func check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		print("FAILED: ", message)

func _init() -> void:
	WorldView.load_land()
	var sim := Simulation.create(1)
	var h: Human = sim.world.people[0]
	var view = AgentView.new(h, sim.world, sim.land)

	var known := GoalProvider.facts(view)
	var types := {}
	for rule in GoalsData.GOAL_RULES:
		types[rule.type] = true
		for condition in rule.start + rule.done + rule.drop + rule.urgent:
			check(known.has(condition[0]) and condition[1] in ["<", "<=", ">", ">="], rule.type + ": плохое условие " + str(condition))
	check(types.size() == 14, "должно быть 14 разных целей")

	var calm := func() -> void:
		h.thirst = 100.0; h.food = 100.0; h.warmth = 100.0; h.energy = 100.0
		h.wood = 3.0; h.meat = 0.0; h.dry_meat = 8.0
		h.tool = 1.0
		sim.world.traps[h.id] = {x = 0.0, y = 0.0, age = h.age_ticks}
		h.trap_known = sim.world.traps[h.id].duplicate()   # человек его сам ставил и помнит

	calm.call()
	GoalArbiter.update(h.goal, view)
	check(h.goal.is_empty(), "когда всё хорошо, цели нет")

	h.thirst = 50.0
	GoalArbiter.update(h.goal, view)
	check(h.goal.type == "drink_now", "жажда рождает цель")
	h.thirst = 70.0
	GoalArbiter.update(h.goal, view)
	check(h.goal.type == "drink_now", "цель держится до done")
	h.food = 40.0
	GoalArbiter.update(h.goal, view)
	check(h.goal.type == "drink_now", "несрочная нужда не прерывает")
	h.food = 10.0
	GoalArbiter.update(h.goal, view)
	check(h.goal.type == "eat_now", "срочная нужда прерывает")
	h.thirst = 5.0
	GoalArbiter.update(h.goal, view)
	check(h.goal.type == "eat_now", "срочная цель не прерывается другой срочной")
	calm.call()
	GoalArbiter.update(h.goal, view)
	check(h.goal.is_empty(), "выполненная цель снимается")

	h.thirst = 40.0
	GoalArbiter.update(h.goal, view)
	var restored := Human.from_dict(h.to_dict())
	check(restored.goal.type == "drink_now" and restored.goal.since == h.goal.since, "цель переживает сохранение")

	calm.call()
	GoalArbiter.update(h.goal, view)
	h.dry_meat = 0.0
	GoalArbiter.update(h.goal, view)
	check(h.goal.type == "stock_meat" and h.goal.what == "meat", "у цели есть что")
	h.thirst = 50.0
	GoalArbiter.update(h.goal, view)
	check(h.goal.type == "drink_now", "долгая цель уступает более важной")

	var world := Simulation.create(3)
	world.run_days(3)
	var started := 0
	var explained := 0
	for e in world.journal.events:
		if e.type == &"action_started":
			started += 1
			if not e.causes.is_empty():
				explained += 1
				check(world.journal.events[e.causes[0]].type == &"goal_set", "причина дела — цель")
		elif e.type == &"action_done" and not e.causes.is_empty():
			check(world.journal.events[e.causes[0]].type == &"action_started", "причина конца — начало")
	check(started > 0 and explained > 0, "дела пишутся в журнал с причинами")
	print("journal: started=", started, " with_goal=", explained)
	var loaded := Simulation.from_json(world.to_json())
	check(loaded.fingerprint() == world.fingerprint(), "журнал переживает сохранение")

	if failed:
		quit(1)
	else:
		print("GOAL TESTS PASSED")
		quit(0)
