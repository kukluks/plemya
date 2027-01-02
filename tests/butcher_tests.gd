extends SceneTree
# Если человек взялся разделывать тушу, он обязан дойти и набрать мяса.

func _init() -> void:
	WorldView.load_land()
	var sim := Simulation.create(2)
	var h: Human = sim.world.people[0]
	var animal: Animal = sim.world.animals[0]
	animal.die("human")
	var tried := 0
	var failed := 0
	# Первая точка — та, на которой человек зацикливался (seed 2).
	var carcasses: Array[Vector2] = [Vector2(-0.398394, -48.4375)]
	for x in range(-6, 7):
		for y in range(-6, 7):
			carcasses.append(Vector2(x * 0.7, -48.0 + y * 0.7))
	for at in carcasses:
		for offset: Vector2 in [Vector2(1.398, 3.4375), Vector2(9, 2), Vector2(-7, -6), Vector2(0.5, -2)]:
			var from: Vector2 = at + offset
			if sim.land.is_blocked(at) or sim.land.is_blocked(from):
				continue
			animal.pos = at
			animal.carcass = 6.0
			h.pos = from
			h.meat = 0.0
			h.action.finish()
			h.movement.clear_route()
			if not HumanActions.start_at_animal(h, animal, "butcher", sim.land, "ai", "test"):
				continue
			tried += 1
			for i in 200:
				if h.phase == "seek":
					HumanActions.seek(h, sim.land, sim.world, sim.rng)
				elif h.phase == "do":
					HumanActions.work(h, sim.world, sim.rng, 1.0, sim.land)
				else:
					break
			if h.meat <= 0.0:
				failed += 1
	print("butcher: tried=", tried, " failed=", failed)
	if tried > 0 and failed == 0:
		print("BUTCHER TESTS PASSED")
		quit(0)
	else:
		quit(1)
