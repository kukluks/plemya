extends SceneTree
# Как живётся человеку: для сравнения версий на одних и тех же сидах.
# godot --headless --path . --script tools/measure.gd -- --from 1 --to 4 --days 360

func _init() -> void:
	var from := arg("--from", 1)
	var to := arg("--to", 4)
	var days := arg("--days", 360)
	WorldView.load_land()
	for seed_value in range(from, to + 1):
		var sim := Simulation.create(seed_value)
		var h: Human = sim.world.people[0]
		var sum := 0.0
		var lowest := 100.0
		var zero := {food = 0, thirst = 0, warmth = 0, energy = 0}
		var any_zero := 0
		var ticks := days * WorldTime.TICKS_PER_DAY
		for i in ticks:
			sim.step()
			sum += h.health
			lowest = minf(lowest, h.health)
			var bad := false
			for need in zero:
				if h.get_need(need) <= 0.1:
					zero[need] += 1
					bad = true
			if bad:
				any_zero += 1
		var died := -1
		for e in sim.journal.events:
			if e.type == &"death":
				@warning_ignore("integer_division")
				died = e.tick / WorldTime.TICKS_PER_DAY
		print("died seed=%d day=%d" % [seed_value, died])
		print("M seed=%d health_avg=%.2f health_min=%.2f zero=%d food=%d thirst=%d warmth=%d energy=%d recipes=%s" % [
			seed_value, sum / ticks, lowest, any_zero, zero.food, zero.thirst, zero.warmth, zero.energy, str(h.plan.get("recipes") if "plan" in h else 0).replace(" ", "")])
	quit()

func arg(key: String, default: int) -> int:
	var args := OS.get_cmdline_user_args()
	var i := args.find(key)
	return int(args[i + 1]) if i >= 0 and i + 1 < args.size() else default
