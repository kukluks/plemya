extends SceneTree
# GOAP: цепочка без рецепта, обучение, сохранение.

const Goap = preload("res://simulation/plans/goap.gd")
const Planner = preload("res://simulation/plans/planner.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")

var failed := 0

func check(title: String, ok: bool) -> void:
	print(("[ок]   " if ok else "[СБОЙ] ") + title)
	if not ok:
		failed += 1

func _init() -> void:
	WorldView.load_land()
	var chain := ["hunt", "butcher", "eat_inventory"]
	check("нет туши: охота → разделка → еда", Goap.search("fed", {}).has(chain))
	check("туша есть: охота не нужна", Goap.search("fed", {carcass = true}).has(["butcher", "eat_inventory"]))

	# Из всех вариантов только охота: привычные способы поесть ей не начинаются,
	# поэтому убираем их и смотрим, соберёт ли человек цепочку сам.
	var sim := Simulation.create(1)
	var h: Human = sim.world.people[0]
	for method in ["carried_food", "berries", "fishing", "meat_meal"]:
		h.plan.excluded["eat_now/" + method] = 1000000
	h.goal.set_goal("eat_now", h.age_ticks, "food")
	h.food = 30.0
	var view := AgentView.new(h, sim.world, sim.land)
	var hunt := [{action = "hunt", score = 50.0}]
	check("планировщик придумал цепочку", not Planner.choose(h, view, hunt).is_empty() and h.plan.steps == chain and h.plan.origin == "invented")
	for i in chain.size():
		h.plan.running = true
		h.last_ok = true
		Planner._settle(h)
	check("удачная цепочка стала рецептом", h.plan.recipes.size() == 1)
	Planner.choose(h, view, hunt)
	check("в другой раз берёт свой рецепт", h.plan.origin == "learned")
	var copy := Simulation.from_json(sim.to_json())
	check("рецепт переживает сохранение", copy.world.people[0].plan.recipes == h.plan.recipes)
	quit(1 if failed > 0 else 0)
