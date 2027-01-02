extends SceneTree
# Чувства, обобщение опыта, смерть.

const ActionUtility = preload("res://simulation/people/components/action_utility.gd")
const Feelings = preload("res://simulation/people/feelings.gd")

var failed := 0

func check(title: String, ok: bool) -> void:
	print(("[ок]   " if ok else "[СБОЙ] ") + title)
	if not ok:
		failed += 1

func _init() -> void:
	WorldView.load_land()
	var sim := Simulation.create(1)
	var h: Human = sim.world.people[0]
	var hunt := {verb = "hunt", target_kind = "boar", score = 100.0}
	var calm: float = ActionUtility.evaluate(h, hunt.duplicate())
	Feelings.hurt(h, "boar")
	check("удар даёт страх", h.emotion.fear > 0.3)
	check("страх сильнее прежних 30%", ActionUtility.evaluate(h, hunt.duplicate()) < calm * 0.7)
	check("кабан учит опасаться крупного зверя", h.experience.estimate("hunt", "deer") < h.experience.estimate("hunt", "rabbit"))
	var hungry: Human = Simulation.create(2).world.people[0]
	var hungry_days := 0
	while hungry.health > 0.0 and hungry_days < 60:
		for i in WorldTime.TICKS_PER_DAY:
			hungry.food = 0.0
			hungry.thirst = 100.0
			hungry.warmth = 100.0
			hungry.energy = 100.0
			BodyNeeds.live(hungry, sim.land, sim.world, 12.0)
		hungry_days += 1
	check("без еды, но с водой — около месяца (%d дн.)" % hungry_days, hungry_days >= 21 and hungry_days <= 35)
	h.health = 0.0
	for i in Feelings.DEATH_TICKS:
		Feelings.live(h, sim.land)
	check("сутки без здоровья — смерть", h.dead)
	var other := Simulation.create(2)
	var fasting: Human = other.world.people[0]
	var fast_days := 0
	var after_three := 0.0
	while fasting.health > 0.0 and fast_days < 60:
		for i in WorldTime.TICKS_PER_DAY:
			fasting.food = 0.0
			fasting.thirst = 100.0
			fasting.warmth = 100.0
			fasting.energy = 100.0
			BodyNeeds.live(fasting, other.land, other.world, 12.0)
		fast_days += 1
		if fast_days == 3:
			after_three = fasting.health
	check("три дня без еды не вредят здоровью", after_three > 99.0)
	check("без еды живут недели (%d дней)" % fast_days, fast_days >= 21 and fast_days <= 35)
	var a: Human = Simulation.create(3).world.people[0]
	var w := Simulation.create(3)
	var bare: Human = w.world.people[0]
	a.clothes = 1.0
	for who in [a, bare]:
		who.pos = Vector2(200, 200)
		who.warmth = 80.0
		BodyNeeds.live(who, w.land, w.world, 2.0, 3.0)
	check("в одежде остывают медленнее", a.warmth > bare.warmth)
	var door: Vector2 = sim.land.nearest_hut(h.pos)
	sim.world.mend_hut(door, 0.2)
	check("починка хижины сохраняется", Simulation.from_json(sim.to_json()).world.hut_condition(door) == sim.world.hut_condition(door))
	a.tool = 0.0
	a.season_now = 3
	var bare_ice := a.fishing_factor(0.1)
	a.tool = 1.0
	check("с орудием подо льдом ловится лучше", a.fishing_factor(0.1) > bare_ice)
	sim.world.traps[h.id] = {x = 1.0, y = 2.0, age = 5}
	h.practice("trap")
	var back := Simulation.from_json(sim.to_json())
	check("силок и умения сохраняются", back.world.traps == sim.world.traps and back.world.people[0].skills == h.skills)
	var copy := Simulation.from_json(sim.to_json())
	check("смерть и чувства сохраняются", copy.world.people[0].dead and copy.world.people[0].emotion.fear == h.emotion.fear)
	quit(1 if failed > 0 else 0)
