extends SceneTree
# Панель «Почему?» отвечает понятными словами и ничего в мире не меняет.

var failed := 0

func check(label: String, ok: bool) -> void:
	print(("[ок]   " if ok else "[FAIL] ") + label)
	if not ok:
		failed += 1

func _init() -> void:
	WorldView.load_land()
	var watched := Simulation.create(3, 2)
	var alone := Simulation.create(3, 2)
	var texts := ""
	for i in 600:
		watched.step()
		alone.step()
		if i % 20 == 0:
			for h in watched.world.people:
				texts += WhyText.why(watched, h)
	check("чтение панели не меняет мир", watched.fingerprint() == alone.fingerprint())
	check("есть все части ответа", ["ЗАЧЕМ", "ПОЧЕМУ ЭТО ДЕЛО", "ПОМНИТ", "К ДРУГИМ"].all(func(t: String) -> bool: return texts.contains(t)))
	check("видно, из чего выбирал", texts.contains("Выбирал из"))
	var a: Human = watched.world.people[0]
	var b: Human = watched.world.people[1]
	a.relationships.add(b.id, "resentment", 1.0)
	watched.journal.add(watched.time.tick, &"refused", {from = float(b.id)}, a.id)
	var text := WhyText.why(watched, a)
	check("видна обида и поступок", text.contains("сильно обижен") and text.contains("получил отказ"))
	quit(1 if failed > 0 else 0)
