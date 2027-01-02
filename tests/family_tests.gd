extends SceneTree
# Семьи, запасы, «попросить», «дать», «взять чужое».
const AgentView = preload("res://simulation/people/agent_view.gd")
const Share = preload("res://simulation/actions/share.gd")
const Stash = preload("res://simulation/actions/stash.gd")
const Balance = preload("res://simulation/balance.gd")

var failed := 0

func check(label: String, ok: bool) -> void:
	print(("[ок]   " if ok else "[FAIL] ") + label)
	if not ok:
		failed += 1

func _init() -> void:
	WorldView.load_land()
	var sim := Simulation.create(2, 2)
	var a: Human = sim.world.people[0]
	var b: Human = sim.world.people[1]
	var hut: Vector2 = sim.land.nearest_hut(a.pos)
	var view = AgentView.new(a, sim.world, sim.land)
	check("два человека из разных семей", a.family != b.family)

	sim.world.store_add(hut, "dry_meat", 10.0, b.family)
	a.pos = hut + Vector2(3, 0)
	b.pos = hut + Vector2(200, 0)
	view.observe_hut()
	check("чужие запасы не считает своими", a.cache_food() == 0.0 and a.stores_memory.others_food(a.family) == 10.0)

	a.food = 2.0
	a.meat = 0.0
	a.inventory.take_item("dry_meat", 100.0); a.inventory.take_item("plants", 100.0)
	check("голодный без своего идёт брать — тем же делом", Stash.build_take(a, sim.land, view, {}).size() == 1)
	var alone: float = Stash.take_below(a, view, hut)
	b.pos = a.pos + Vector2(1.5, 0)
	check("при хозяине решиться труднее", Stash.take_below(a, view, hut) < alone)
	a.relationships.add(b.id, "resentment", 1.0)
	check("обида делает смелее", Stash.take_below(a, view, hut) > alone - Balance.WATCHED_PENALTY)
	a.relationships.add(b.id, "resentment", -1.0)
	a.food = 10.0
	check("можно попросить", Share.build_ask(a, sim.land, view, {}).size() == 1)

	b.food = 90.0
	b.dry_meat = 6.0
	var got := Share.give(b, a)
	check("сытый делится", got > 0.0 and a.carried_stores() == got and b.carried_stores() == 6.0 - got)
	b.food = 40.0
	check("голодный чужому отказывает", Share.give(b, a) == 0.0)
	a.family = b.family
	check("своему отдаёт и голодный", Share.give(b, a) > 0.0)
	a.family = 0

	# Взял тайком: хозяин узнаёт, только когда посмотрит.
	var owner = AgentView.new(b, sim.world, sim.land)
	owner.observe_hut()
	b.pos = hut + Vector2(200, 0)
	a.inventory.take_item("dry_meat", 100.0); a.inventory.take_item("plants", 100.0)
	a.pos = hut + Vector2(3, 0)
	a.food = 2.0
	a.verb = "unstash"
	Stash.work(a, sim.world, sim.rng, 1.0, sim.land, sim.land)
	check("взял из чужой кучи", a.carried_stores() > 0.0 and sim.world.store_of(hut, b.family).dry_meat < 10.0)
	owner.observe_hut()
	check("хозяин издалека не знает", b.cache_food() == 10.0)
	b.pos = hut + Vector2(3, 0)
	owner.observe_hut()
	check("подошёл и увидел недостачу", b.cache_food() < 10.0)

	check("кто не видел — не обижен", b.relationships.value(a.id, "resentment") == 0.0)
	b.pos = a.pos + Vector2(1.5, 0)
	a.inventory.take_item("dry_meat", 100.0); a.inventory.take_item("plants", 100.0)
	a.food = 2.0
	a.verb = "unstash"
	Stash.work(a, sim.world, sim.rng, 1.0, sim.land, sim.land)
	check("хозяин видел — запомнил", b.relationships.value(a.id, "resentment") > 0.0)
	var angry := Share.willing_above(b, a)
	var grudge := b.relationships.value(a.id, "resentment")
	b.relationships.add(a.id, "resentment", -grudge)
	check("обиженный делится неохотнее", angry > Share.willing_above(b, a))
	b.relationships.add(a.id, "resentment", grudge)
	b.relationships.add(a.id, "resentment", -1.0)
	var before := Share.willing_above(a, b)
	a.relationships.add(b.id, "attachment", 0.5)
	check("привязанный делится охотнее", Share.willing_above(a, b) < before)
	a.food = 90.0
	a.dry_meat = 8.0
	a.pos = b.pos + Vector2(-1.5, 0)
	a.season_now = 3
	check("без долга сам не несёт", Share.build_give(a, sim.land, view, {}).is_empty())
	a.relationships.add(b.id, "debt", 0.3)
	check("зимой сытый сам несёт долг", Share.build_give(a, sim.land, view, {}).size() == 1)
	a.verb = "give"
	a.person_id = b.id
	Share.work(a, sim.world, sim.rng, 1.0, sim.land, sim.land)
	check("возврат гасит долг и не создаёт обратный", a.relationships.value(b.id, "debt") < 0.3 and b.relationships.value(a.id, "debt") == 0.0)

	var back := Simulation.from_json(sim.to_json())
	check("отношения переживают сохранение", back != null and back.world.people[1].relationships.value(a.id, "trust") == b.relationships.value(a.id, "trust"))
	check("семьи и кучи переживают сохранение", back != null and back.world.people[1].family == b.family and back.world.stores == sim.world.stores)
	quit(1 if failed > 0 else 0)
