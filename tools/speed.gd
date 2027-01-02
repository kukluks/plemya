extends SceneTree
# Замер скорости: godot --headless --path . --script tools/speed.gd
func _init() -> void:
	WorldView.load_land()
	for cfg in [[1,1],[2,1],[3,1],[4,1],[1,8],[2,8]]:
		var n: int = cfg[1]
		var sim := Simulation.create(cfg[0], n)
		var t := Time.get_ticks_msec()
		sim.run_days(20)
		var alive := 0
		for h in sim.world.people:
			if not h.dead:
				alive += 1
		print("R seed=%d people=%d ms=%d alive=%d" % [cfg[0], n, Time.get_ticks_msec() - t, alive])
	quit()
