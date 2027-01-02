extends SceneTree
# На что уходят сутки. Только читает мир.
# godot --headless --path . --script tools/day_budget.gd -- [людей] [дней]

func _init() -> void:
	WorldView.load_land()
	var args := OS.get_cmdline_user_args()
	var people := int(args[0]) if args.size() > 0 else 1
	var days := int(args[1]) if args.size() > 1 else 360
	var ticks := {}
	var meters := 0.0
	var goal_changes := 0
	var failures := 0
	var total := 0
	var started := Time.get_ticks_msec()
	for seed_value in [1, 2, 3]:
		var sim := Simulation.create(seed_value, people)
		var last_goal := {}
		for i in days * WorldTime.TICKS_PER_DAY:
			sim.step()
			for h: Human in sim.world.people:
				if h.dead:
					continue
				total += 1
				meters += h.pos.distance_to(h.prev_pos)
				var kind := "без дела"
				if h.phase == "seek":
					kind = "ходьба"
				elif h.phase == "do":
					kind = "отдых" if h.verb == "rest" else "у костра" if h.verb == "warm" else "еда и вода" if h.verb in ["eat", "drink"] else "работа"
				ticks[kind] = int(ticks.get(kind, 0)) + 1
				if str(last_goal.get(h.id, "")) != h.goal.type:
					goal_changes += 1
					last_goal[h.id] = h.goal.type
		for e: SimEvent in sim.journal.events:
			failures += int(e.type == &"action_done" and str(e.data.get("ok", "")) == "no")
	var person_days := float(total) / WorldTime.TICKS_PER_DAY
	for kind in ticks:
		print("R %s: %.1f ч" % [kind, 24.0 * ticks[kind] / total])
	print("R за сутки: %.0f м пути, смен цели %.1f, неудач %.1f" % [meters / person_days, goal_changes / person_days, failures / person_days])
	print("R счёт одного игрового года: %.0f с на мир" % [(Time.get_ticks_msec() - started) / 3000.0 * 360.0 / days])
	quit()
