extends SceneTree
# Что делал человек: godot --headless --path . --script tools/print_journal.gd -- 1 2
# (сид и сколько дней)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var seed_value := int(args[0]) if args.size() > 0 else 1
	var days := int(args[1]) if args.size() > 1 else 2
	WorldView.load_land()
	var sim := Simulation.create(seed_value)
	sim.run_days(days)
	for e in sim.journal.events:
		if e.actor >= 0 and e.type in [&"goal_set", &"action_started", &"action_done"]:
			print("#%d тик %d %s %s причины %s" % [e.id, e.tick, e.type, e.data, e.causes])
	quit()
