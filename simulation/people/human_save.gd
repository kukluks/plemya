extends RefCounted
# Как человек записывается в сохранение и читается обратно.
# Новое поле у Human, которое должно пережить загрузку, добавляется сюда дважды.

static func to_dict(h: Human) -> Dictionary:
	return {
		id = h.id, name = h.name, pos = [ExactNumbers.encode(h.pos.x), ExactNumbers.encode(h.pos.y)], facing = ExactNumbers.encode(h.facing),
		food = ExactNumbers.encode(h.food), thirst = ExactNumbers.encode(h.thirst), energy = ExactNumbers.encode(h.energy), warmth = ExactNumbers.encode(h.warmth), health = ExactNumbers.encode(h.health),
		age_ticks = h.age_ticks, phase = h.phase, verb = h.verb, need_name = h.need_name, source = h.source,
		target_kind = h.target_kind, thing_index = h.thing_index, target_item = h.action_target.item_id,
		target_pos = [ExactNumbers.encode(h.target_pos.x), ExactNumbers.encode(h.target_pos.y)], stand_pos = [ExactNumbers.encode(h.stand_pos.x), ExactNumbers.encode(h.stand_pos.y)],
		path = h.path.map(func(p: Vector2) -> Array: return [ExactNumbers.encode(p.x), ExactNumbers.encode(p.y)]),
		path_step = h.path_step, wait_ticks = h.wait_ticks, work_left = h.work_left, hurried = h.hurried,
		last_verb = h.last_verb, last_choice = {}, pending_command = _pending_copy(h),
		habit_verb = h.habit_verb, habit_count = h.habit_count,
		goal = h.goal.to_dict(), plan = h.plan.to_dict(), reserve = ExactNumbers.encode(h.body.reserve), dead = h.dead, hut_known = _encoded_hut_known(h), trap_known = _encoded_trap(h), family = h.family, person_id = h.person_id, season_now = h.season_now, winters = h.winters, tool = ExactNumbers.encode(h.tool), skills = _encoded(h.skills), clothes = ExactNumbers.encode(h.clothes), starving = h.starving, hour_now = ExactNumbers.encode(h.hour_now), action_event = h.action_event, last_ok = h.last_ok,
		memory = h.memory.to_dict(), experience = h.experience.to_dict(), personality = h.personality.to_dict(), emotion = h.emotion.to_dict(), relationships = h.relationships.to_dict(), inventory = h.inventory.to_dict(), hunt_animal_id = h.hunt_animal_id, strike_left = h.strike_left, hunt_ticks = h.hunt_ticks, fish_caught = h.fish_caught, wide_search_at = h.wide_search_at, wide_search_pos = [ExactNumbers.encode(h.wide_search_pos.x), ExactNumbers.encode(h.wide_search_pos.y)],
	}

static func from_dict(data: Dictionary) -> Human:
	var human := Human.new(int(data.id), str(data.name))
	if data.get("memory") is Dictionary:
		human.memory.load_dict(data["memory"])

	human.action_event = int(data.get("action_event", -1))
	human.last_ok = bool(data.get("last_ok", true))
	if data.get("goal") is Dictionary:
		human.goal.load_dict(data["goal"])
	if data.get("plan") is Dictionary:
		human.plan.load_dict(data["plan"])
	human.body.reserve = ExactNumbers.decode(data.get("reserve", 100.0), 100.0)
	human.season_now = int(data.get("season_now", 0))
	human.clothes = ExactNumbers.decode(data.get("clothes", 0.0))
	human.tool = ExactNumbers.decode(data.get("tool", 0.0))
	var trap: Dictionary = data.get("trap_known", {})
	if not trap.is_empty():
		human.trap_known = {x = ExactNumbers.decode(trap.x), y = ExactNumbers.decode(trap.y), age = int(trap.age)}
	human.family = int(data.get("family", 0))
	human.person_id = int(data.get("person_id", -1))
	for key in data.get("skills", {}):
		human.skills[key] = ExactNumbers.decode(data.skills[key])
	human.winters = int(data.get("winters", 0))
	for key in data.get("hut_known", {}):
		human.hut_known[key] = {}
		for item in data.hut_known[key]:
			human.hut_known[key][item] = ExactNumbers.decode(data.hut_known[key][item])
	human.dead = bool(data.get("dead", false))
	human.starving = int(data.get("starving", 0))
	human.hour_now = ExactNumbers.decode(data.get("hour_now", 12.0), 12.0)

	if data.get("experience") is Dictionary:
		human.experience.load_dict(data["experience"])

	if data.get("personality") is Dictionary:
		human.personality.load_dict(data["personality"])
	if data.get("emotion") is Dictionary:
		human.emotion.load_dict(data["emotion"])
	if data.get("relationships") is Dictionary:
		human.relationships.load_dict(data["relationships"])
	var saved_pos: Array = data.pos
	human.pos = Vector2(ExactNumbers.decode(saved_pos[0]), ExactNumbers.decode(saved_pos[1]))
	human.facing = ExactNumbers.decode(data.get("facing", 0.0))
	human.food = ExactNumbers.decode(data.get("food", 42.0), 42.0)
	human.thirst = ExactNumbers.decode(data.get("thirst", 38.0), 38.0)
	human.energy = ExactNumbers.decode(data.get("energy", 78.0), 78.0)
	human.warmth = ExactNumbers.decode(data.get("warmth", 65.0), 65.0)
	human.health = ExactNumbers.decode(data.get("health", 100.0), 100.0)
	human.age_ticks = int(data.get("age_ticks", 0))
	human.phase = str(data.get("phase", "idle"))
	human.verb = str(data.get("verb", "wander"))
	human.need_name = str(data.get("need_name", "none"))
	human.source = str(data.get("source", "ai"))
	human.target_kind = str(data.get("target_kind", ""))
	human.thing_index = int(data.get("thing_index", -1))
	var target: Array = data.get("target_pos", [0.0, 0.0])
	human.target_pos = Vector2(ExactNumbers.decode(target[0]), ExactNumbers.decode(target[1]))
	var stand: Array = data.get("stand_pos", [human.pos.x, human.pos.y])
	human.stand_pos = Vector2(ExactNumbers.decode(stand[0]), ExactNumbers.decode(stand[1]))
	for point: Array in data.get("path", []):
		human.path.append(Vector2(ExactNumbers.decode(point[0]), ExactNumbers.decode(point[1])))
	human.path_step = int(data.get("path_step", 0))
	human.wait_ticks = int(data.get("wait_ticks", 0))
	human.work_left = int(data.get("work_left", 0))
	human.hurried = bool(data.get("hurried", false))
	human.last_verb = str(data.get("last_verb", ""))
	human.last_choice = (data.get("last_choice", {}) as Dictionary).duplicate()
	human.pending_command = (data.get("pending_command", {}) as Dictionary).duplicate()
	human.habit_verb = str(data.get("habit_verb", ""))
	human.habit_count = int(data.get("habit_count", 0))
	if data.has("inventory") and data["inventory"] is Dictionary:
		human.inventory.load_dict(data["inventory"])
	else:
		human.meat = ExactNumbers.decode(data.get("meat", 0.0))
		human.dry_meat = ExactNumbers.decode(data.get("dry_meat", 0.0))
		human.wood = ExactNumbers.decode(data.get("wood", 0.0))
	human.hunt_animal_id = int(data.get("hunt_animal_id", -1))
	human.action_target.restore(
		human.thing_index,
		str(data.get("target_item", "")),
		human.hunt_animal_id,
		human.target_pos
	)
	human.strike_left = int(data.get("strike_left", 0))
	human.hunt_ticks = int(data.get("hunt_ticks", 0))
	human.fish_caught = bool(data.get("fish_caught", false))
	human.wide_search_at = int(data.get("wide_search_at", -100000))
	var wsp: Array = data.get("wide_search_pos", [INF, INF])
	var wspx := ExactNumbers.decode(wsp[0])
	human.wide_search_pos = Vector2.INF if is_inf(wspx) else Vector2(wspx, ExactNumbers.decode(wsp[1]))
	human.prev_pos = human.pos
	return human

static func _encoded(values: Dictionary) -> Dictionary:
	var result := {}
	for key in values:
		result[key] = ExactNumbers.encode(float(values[key]))
	return result

static func _encoded_hut_known(h: Human) -> Dictionary:
	var result := {}
	for key in h.hut_known:
		result[key] = _encoded(h.hut_known[key])
	return result

static func _encoded_trap(h: Human) -> Dictionary:
	if h.trap_known.is_empty():
		return {}
	return {x = ExactNumbers.encode(h.trap_known.x), y = ExactNumbers.encode(h.trap_known.y), age = h.trap_known.age}

static func _pending_copy(h: Human) -> Dictionary:
	var copy := h.pending_command.duplicate()
	if copy.has("pos") and copy.pos is Array:
		var arr: Array = (copy.pos as Array).duplicate()
		if arr.size() == 2:
			arr[0] = ExactNumbers.encode(ExactNumbers.decode(arr[0]))
			arr[1] = ExactNumbers.encode(ExactNumbers.decode(arr[1]))
		copy.pos = arr
	return copy
