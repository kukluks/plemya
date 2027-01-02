extends SceneTree
# Порядок людей в списке не должен влиять на исход.

var failed := 0

func check(label: String, ok: bool) -> void:
	print(("[ок]   " if ok else "[FAIL] ") + label)
	if not ok:
		failed += 1

func outcome(sim: Simulation) -> String:
	var data := sim.to_dict()
	data.world.people.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.id < b.id)
	return JSON.stringify(data, "", true, true)

func _init() -> void:
	WorldView.load_land()
	var same := true
	for seed_value in [1, 2]:
		var a := Simulation.create(seed_value, 2)
		var b := Simulation.create(seed_value, 2)
		b.world.people.reverse()
		for day in 20:
			a.run_days(1)
			b.run_days(1)
			if outcome(a) != outcome(b):
				print("разошлись: сид %d, день %d" % [seed_value, day + 1])
				same = false
				break
	check("два человека: перестановка в списке не меняет исход", same)

	var sim := Simulation.create(3, 2)
	sim.run_days(3)
	var copy := Simulation.from_json(sim.to_json())
	sim.run_days(3)
	copy.run_days(3)
	check("после загрузки мир идёт так же", outcome(sim) == outcome(copy))
	quit(1 if failed > 0 else 0)
