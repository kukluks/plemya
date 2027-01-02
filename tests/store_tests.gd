extends SceneTree
# Склад в хижине принадлежит миру, человек знает о нём только увиденное.
const AgentView = preload("res://simulation/people/agent_view.gd")
const Stash = preload("res://simulation/actions/stash.gd")

var failed := 0

func check(label: String, ok: bool) -> void:
	print(("[ок]   " if ok else "[FAIL] ") + label)
	if not ok:
		failed += 1

func _init() -> void:
	WorldView.load_land()
	var sim := Simulation.create(1)
	var h: Human = sim.world.people[0]
	var hut: Vector2 = sim.land.nearest_hut(h.pos)
	var view = AgentView.new(h, sim.world, sim.land)

	h.pos = hut + Vector2(30, 0)
	sim.world.store_add(hut, "dry_meat", 10.0)
	view.observe_hut()
	check("издалека человек не знает, что в хижине", h.cache_food() == 0.0)
	h.pos = hut + Vector2(3, 0)
	view.observe_hut()
	check("рядом видит и запоминает", h.cache_food() == 10.0)

	var back := Simulation.from_json(sim.to_json())
	check("склад переживает сохранение", back != null and back.world.stores == sim.world.stores)
	check("память о складе переживает сохранение", back != null and back.world.people[0].hut_known == h.hut_known)

	var old: Dictionary = JSON.parse_string(sim.to_json())
	old.version = 9
	check("сохранение со старым календарём не загружается", Simulation.from_json(JSON.stringify(old)) == null)

	sim.world.store_add(hut, "dry_meat", 200.0)
	view.observe_hut()
	h.dry_meat = 8.0
	h.wood = 0.0
	check("в полный склад не ходят", Stash.build(h, sim.land, view, {}).is_empty())
	var Data = preload("res://simulation/knowledge_data.gd")
	check("все знают базовый способ", h.knowledge.knows("fish_hands") and not h.knowledge.knows("fish_net"))
	check("дело требует свойство, а не предмет", Data.has_properties(["long", "sharp"], ["stick", "flint"]) and not Data.has_properties(["curved"], ["stick"]))
	var fed: Human = Simulation.create(5).world.people[0]
	fed.food = 90.0
	fed.body.reserve = 100.0
	fed.hut_known = {"0,0": {dry_meat = 100.0}}
	var before := fed.skill("fish")
	fed.practice("fish")
	check("сытому с запасом учиться незачем", fed.skill("fish") == before)
	fed.practice("fish", false)
	check("неудача учит и сытого", fed.skill("fish") > before)
	var others := Simulation.create(5, 8).world.people
	check("взрослые начинают умелыми и разными", others[0].skill("fish") >= 0.2 and others[0].skill("fish") != others[1].skill("fish"))
	var env := EnvironmentProvider.new()
	var bad := 0
	for year in 400:
		bad += int(env.bad_winter(7, year))
	check("плохие зимы случаются, но не каждый год", bad > 60 and bad < 140 and env.bad_winter(7, 3) == env.bad_winter(7, 3))
	# Человек решает по памяти: чужие изменения он не видит, пока не подойдёт.
	var w := Simulation.create(2, 2)
	var owner: Human = w.world.people[0]
	var door: Vector2 = w.land.nearest_hut(owner.pos)
	var eyes = AgentView.new(owner, w.world, w.land)
	w.world.store_add(door, "dry_meat", 20.0)
	owner.pos = door + Vector2(3, 0)
	eyes.observe_hut()
	owner.pos = door + Vector2(60, 0)
	w.world.store_take(door, "dry_meat", 20.0)   # взяли без него
	w.world.mend_hut(door, -0.5)
	eyes.observe_hut()
	check("издалека не знает, что склад обчистили", owner.cache_food() == 20.0)
	check("издалека не знает, что хижина обветшала", eyes.hut_condition(door) > w.world.hut_condition(door))
	owner.pos = door + Vector2(3, 0)
	eyes.observe_hut()
	check("подошёл и увидел", owner.cache_food() == 0.0 and eyes.hut_condition(door) == w.world.hut_condition(door))

	var place := door + Vector2(0, 25)
	w.world.traps[owner.id] = {x = place.x, y = place.y, age = 0}
	eyes.remember_trap()
	owner.pos = door + Vector2(60, 0)
	w.world.traps.erase(owner.id)   # забрали без него
	eyes.observe_trap()
	check("издалека не знает, что силка нет", eyes.has_trap())
	var again := Simulation.from_json(w.to_json())
	check("память о силке переживает сохранение", again != null and again.world.people[0].trap_known == owner.trap_known)
	owner.pos = place
	eyes.observe_trap()
	check("подошёл — силка нет", not eyes.has_trap())

	var other: Human = w.world.people[1]
	owner.pos = door + Vector2(200, 200)
	other.pos = owner.pos + Vector2(500, 0)
	check("людей вне видимости не замечает", eyes.nearby_people(owner.pos, 1000.0).is_empty())
	other.pos = owner.pos + Vector2(1, 0)
	check("рядом стоящего видит", eyes.nearby_people(owner.pos, 1000.0).size() == 1)
	# Звери, туши и предметы: знает только увиденное.
	var z := Simulation.create(4)
	var hunter: Human = z.world.people[0]
	var look = AgentView.new(hunter, z.world, z.land)
	var animal: Animal = null
	for a in z.world.animals:
		if a.species == "deer":
			animal = a
			break
	hunter.hour_now = 12.0
	hunter.pos = z.land.free_spot_near(animal.pos + Vector2(2, 0))
	look.observe_surroundings()
	var key := "animal:" + str(animal.id)
	check("увидел зверя и запомнил", hunter.memory.facts.has(key))
	var spot_seen: Vector2 = look.seen_place(animal)
	hunter.pos = spot_seen + Vector2(400, 0)
	animal.die("winter")
	look.known_prey()
	check("издалека не знает, что зверь умер", hunter.memory.facts.has(key))
	hunter.pos = z.land.free_spot_near(spot_seen + Vector2(2, 0))
	look.observe_surroundings()
	var meat := "carcass:" + str(animal.id)
	check("подошёл: зверя забыл, тушу запомнил", not hunter.memory.facts.has(key) and hunter.memory.facts.has(meat))
	hunter.pos = spot_seen + Vector2(100, 0)
	animal.removed = true   # тушу растащили
	check("издалека помнит тушу, которой нет", look.known_carcass(500.0).get("id") == animal.id)
	hunter.pos = z.land.free_spot_near(spot_seen + Vector2(2, 0))
	look.observe_surroundings()
	check("пришёл и не нашёл — забыл", not hunter.memory.facts.has(meat))

	var hidden := Vector2.INF
	var fire: int = z.land.fire_indices[0]
	var center: Vector2 = z.land.things[fire].pos
	for i in z.land.things.size():
		var from: Vector2 = z.land.things[i].pos
		for turn in 8:
			var p := from + Vector2.from_angle(turn * PI / 4.0) * 3.0
			if p.distance_to(center) < 38.0 and not hunter.memory._in_view(p, center, z.land):
				hidden = p
				break
		if hidden != Vector2.INF:
			break
	if hidden != Vector2.INF:
		hunter.pos = hidden
		hunter.memory.forget("fire:" + str(fire))
		look.observe_fire_at(fire)
		check("костёр за преградой не виден", not hunter.memory.facts.has("fire:" + str(fire)))
	else:
		print("[--]   рядом с костром нет закрытого места, проверка пропущена")
	quit(1 if failed > 0 else 0)
