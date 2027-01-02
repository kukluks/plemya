extends RefCounted

const InteractionRules = preload("res://simulation/people/components/interaction_rules.gd")
const Balance = preload("res://simulation/balance.gd")
const WildlifeQuery = preload("res://simulation/people/wildlife_query.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")

const ActionsData = preload("res://simulation/actions_data.gd")

static func duration_of(act: String) -> int:
	return int(ActionsData.of(act).get("duration", 0))

# Намерение игрока исполняется тем же путём, что и собственное решение человека.
static func start_forced(h: Human, intent: Dictionary, land: Land, world: WorldState, rng: RandomNumberGenerator, season := 0) -> bool:
	var who := str(intent.get("source", "player"))
	match str(intent.get("verb", "")):
		"drink", "eat", "warm":
			var need: String = {"drink": "thirst", "eat": "food", "warm": "warmth"}[str(intent.verb)]
			var view := AgentView.new(h, world, land)
			var reach := _seen_reach(h, land, view, need, season)
			var cand := ActionChoice.make_candidate(h, reach, str(intent.verb), need, land, view, true)
			if cand.is_empty():
				return false
			start_candidate(h, cand, reach, land, who, "так сказал игрок")
			return true
		"rest":
			start_candidate(h, {
				verb = "rest", need = "energy", cell = -1, thing_index = -1, target_kind = "",
				target_pos = h.pos, stand_pos = h.pos, dist_m = 0.0,
				benefit = clampf((Balance.REST_ENERGY_TOP - h.energy) / Balance.REST_ENERGY_SPAN, Balance.REST_BENEFIT_MIN, 1.0), score = 100.0,
			}, {}, land, who, "так сказал игрок")
			return true
		"gather":
			var view := AgentView.new(h, world, land)
			var reach_w := _seen_reach(h, land, view, "wood", season)
			var cand_w := ActionChoice.make_candidate(h, reach_w, "gather", "wood", land, view, true)
			if cand_w.is_empty():
				return false
			start_candidate(h, cand_w, reach_w, land, who, "так сказал игрок")
			return true
		"fuel", "dry":
			if str(intent.verb) == "fuel" and h.wood < Balance.WOOD_FOR_FUEL_MIN:
				return false
			if str(intent.verb) == "dry" and h.meat < Balance.MEAT_FOR_DRY_MIN:
				return false
			var view := AgentView.new(h, world, land)
			var reach_f := _seen_reach(h, land, view, "warmth", season)
			var cand_f := ActionChoice.make_candidate(h, reach_f, "warm", "warmth", land, view, true)
			if cand_f.is_empty():
				return false
			if str(intent.verb) == "dry" and not WildlifeQuery.can_dry(h, world, int(cand_f.thing_index)):
				return false
			cand_f.verb = str(intent.verb)
			start_candidate(h, cand_f, reach_f, land, who, "так сказал игрок")
			return true
		"hunt":
			var view := AgentView.new(h, world, land)
			view.observe_surroundings()   # осмотрелся
			var prey: Animal = null
			for seen: Animal in view.known_prey():
				if prey == null or h.pos.distance_to(view.seen_place(seen)) < h.pos.distance_to(view.seen_place(prey)):
					prey = seen
			if prey == null:
				return false
			var place: Vector2 = view.seen_place(prey)
			start_candidate(h, {
				verb = "hunt", need = "food", cell = -1, thing_index = -1, target_kind = prey.species,
				target_pos = place, stand_pos = place, dist_m = h.pos.distance_to(place),
				benefit = Balance.HUNT_FORCED_BENEFIT, score = 100.0, animal_id = prey.id,
			}, {}, land, who, "так сказал игрок")
			return true
		"fish":
			var view := AgentView.new(h, world, land)
			var reach_f := _seen_reach(h, land, view, "thirst", season)
			var found_f: Dictionary = reach_f.get("found", {})
			if not found_f.has("thirst"):
				return false
			var fish_cell := int(found_f.thirst)
			start_candidate(h, {
				verb = "fish", need = "food", cell = fish_cell, thing_index = -1, target_kind = "water",
				target_pos = reach_f.get("water_point", h.pos), stand_pos = land.cell_center(land.index_cell(fish_cell)),
				dist_m = float(land.dist_of(reach_f, fish_cell)) * Land.CELL, benefit = Balance.FISH_BENEFIT, score = 100.0,
			}, reach_f, land, who, "так сказал игрок")
			return true
		"butcher":
			var view := AgentView.new(h, world, land)
			view.observe_surroundings()
			var seen := view.known_carcass(Balance.FORCED_CARCASS_SEARCH)
			if seen.is_empty() or not ActionChoice.same_bank(land, h.pos, seen.pos):
				return false
			return start_at_carcass(h, seen.id, seen.pos, seen.species, land, who, "так сказал игрок")
		"wander":
			start_wander(h, land, rng, who, "так сказал игрок")
			return true
		"go_to":
			if not intent.has("pos"):
				return false
			var at: Array = intent.pos
			var target := Vector2(ExactNumbers.decode(at[0]), ExactNumbers.decode(at[1]))
			if land.is_blocked(target):
				target = land.free_spot_near(target)
			var cell := land.cell_index(land.cell_of(target))
			var reach2 := land.reachable_from(h.pos, [], [], cell)
			var found2: Dictionary = reach2.get("found", {})
			if not found2.has("goto"):
				return false
			start_candidate(h, {
				verb = "go_to", need = "none", cell = cell, thing_index = -1, target_kind = "",
				target_pos = target, stand_pos = land.cell_center(land.index_cell(cell)),
				dist_m = float(land.dist_of(reach2, cell)) * Land.CELL, benefit = 0.0, score = 100.0,
			}, reach2, land, who, "так сказал игрок")
			return true
	return false

# Начать дело: запомнить куда идти, построить дорогу и пойти.
static func start_candidate(h: Human, cand: Dictionary, reach: Dictionary, land: Land, who: String, cause := "") -> void:
	h.verb = str(cand.get("verb", "wander"))
	h.need_name = str(cand.get("need", "none"))
	h.source = who
	h.target_kind = str(cand.get("target_kind", ""))
	h.action_target.configure(
		int(cand.get("thing_index", -1)),
		str(cand.get("item_id", "")),
		int(cand.get("animal_id", -1)),
		cand.get("target_pos", h.pos)
	)
	h.stand_pos = cand.get("stand_pos", h.pos)
	h.hurried = h.need_name != "none" and h.get_need(h.need_name) < Balance.TIRED_ENERGY
	h.path.clear()
	h.path_step = 0
	if cand.has("path"):
		for point: Vector2 in cand.path:
			h.path.append(point)
	elif int(cand.get("cell", -1)) >= 0 and reach.has("parent"):
		h.path = land.build_path(reach, int(cand.cell), h.pos)
	h.work_left = duration_of(h.verb)
	h.hunt_animal_id = h.action_target.animal_id
	h.why = cause
	h.last_choice = {
		verb = h.verb, need = h.need_name, source = who, target_kind = h.target_kind,
		score = float(cand.get("score", 0.0)), travel_m = float(cand.get("dist_m", 0.0)),
		urgency = BodyNeeds.urgency_of(h, h.need_name) if h.need_name != "none" else 0.0,
		benefit = float(cand.get("benefit", 0.0)), cause = cause,
		habit = h.verb == h.habit_verb,
		base_score = float(cand.get("base_score", 0.0)),
		personality_score = float(cand.get("personality_score", 0.0)),
		experience = float(cand.get("experience", 0.5)),
		estimated_cost = float(cand.get("estimated_cost", 0.0)),
		future_value = float(cand.get("future_value", 0.0)),
	}
	h.face_toward(h.target_pos)
	if h.verb == "hunt":
		h.phase = "seek"          # зверь убегает: дорогу каждый тик заново не ищут
		h.wait_ticks = 0
		h.strike_left = 0
		h.hunt_ticks = 0
	elif h.path.is_empty():
		if h.pos.distance_to(h.stand_pos) > Land.CELL * Balance.STAND_TOLERANCE:
			h.cancel_action()
			return
		h.action.begin_work(duration_of(h.verb))
	else:
		h.action.begin_seek(2 if h.pos.distance_to(h.stand_pos) > Balance.SEEK_NEAR_DIST else 0)

# Когда всё хорошо и никаких причин что-то делать нет, человек просто бродит рядом.
static func start_wander(h: Human, land: Land, rng: RandomNumberGenerator, who: String, cause := "") -> void:
	for attempt in Balance.WANDER_ATTEMPTS:
		var spot := Vector2(rng.randf_range(-Human.WALK_AREA, Human.WALK_AREA), rng.randf_range(-Human.WALK_AREA, Human.WALK_AREA))
		if land.is_blocked(spot):
			continue
		if land.is_clear_line(h.pos, spot):
			start_candidate(h, {
				verb = "wander", need = "none", cell = -1, thing_index = -1, target_kind = "",
				target_pos = spot, stand_pos = spot, dist_m = h.pos.distance_to(spot),
				benefit = 0.0, score = 0.0, path = [spot],
			}, {}, land, who, cause)
			return
	h.phase = "idle"
	h.verb = "wander"
	h.need_name = "none"
	h.source = who
	h.wait_ticks = Balance.WANDER_IDLE_TICKS
	h.why = cause
	h.last_choice = {verb = "wander", need = "none", source = who, target_kind = "", score = 0.0, travel_m = 0.0, urgency = 0.0, benefit = 0.0, cause = cause, habit = false}

# Идти по дороге к месту. Больно идти быстро не получается — скорость ниже.
# Охота особая: зверь живой и убегает, поэтому целится каждый тик.
static func start_at_animal(h: Human, animal: Animal, act: String, land: Land, who: String, cause: String, score := 100.0, benefit := 0.8) -> bool:
	return _start_at_spot(h, animal.pos, str(animal.species), animal.id, act, land, who, cause, score, benefit)

# Идти к туше туда, где её помнят. Там ли она, выяснится на месте.
static func start_at_carcass(h: Human, id: int, pos: Vector2, species: String, land: Land, who: String, cause: String, score := 100.0, benefit := 0.8) -> bool:
	return _start_at_spot(h, pos, species, id, "butcher", land, who, cause, score, benefit)

static func _start_at_spot(h: Human, spot_pos: Vector2, species: String, id: int, act: String, land: Land, who: String, cause: String, score: float, benefit: float) -> bool:
	var stand := spot_pos
	if h.pos.distance_to(spot_pos) > Balance.START_RANGE_TOLERANCE:
		stand = spot_pos + (h.pos - spot_pos).normalized() * Balance.STAND_OFFSET
	if land.is_blocked(stand):
		stand = land.free_spot_near(stand)
		# Свободное место может оказаться слишком далеко: обходим тушу с других сторон.
		if act == "butcher" and stand.distance_to(spot_pos) > InteractionRules.BUTCHER_REACH:
			for n in 16:
				var spot := spot_pos + Vector2.from_angle(TAU * n / 16.0) * Balance.STAND_OFFSET
				if not land.is_blocked(spot):
					stand = spot
					break
	var cell := land.cell_index(land.cell_of(stand))
	var reach := land.reachable_from(h.pos, [], [], cell)
	var found: Dictionary = reach.get("found", {})
	if not found.has("goto"):
		return false   # до цели не дойти (например, она через реку): вызывающий выберет другое дело
	# Дорога кончается в центре клетки, а он может быть дальше, чем достаёт нож.
	# Поэтому у туши делается ещё один шаг, до самой точки разделки.
	var path: Array[Vector2] = land.build_path(reach, cell, h.pos)
	if act == "butcher":
		var last := h.pos if path.is_empty() else path[-1]
		if last.distance_to(spot_pos) > InteractionRules.BUTCHER_REACH:
			if not land.is_clear_line(last, stand):
				return false
			path.append(stand)
		stand = last if path.is_empty() else path[-1]
	start_candidate(h, {
		verb = act, need = "food", cell = cell, thing_index = -1, target_kind = species,
		target_pos = spot_pos, stand_pos = stand,
		dist_m = float(land.dist_of(reach, cell)) * Land.CELL, benefit = benefit, score = score, animal_id = id, path = path,
	}, reach, land, who, cause)
	return true

# Погоня за зверем: бежать за ним, обходя деревья, и бить, когда догонит.
# Зверь устаёт от долгого бегства (см. animals.gd) — поэтому догнать можно.
# Кабан опасен: может ударить в ответ.
static func start_at_point(h: Human, stand: Vector2, target: Vector2, act: String, need: String, land: Land, who: String, cause: String, score := 100.0, benefit := 0.8) -> bool:
	if land.is_blocked(stand):
		stand = land.free_spot_near(stand)
	var cell := land.cell_index(land.cell_of(stand))
	var reach := land.reachable_from(h.pos, [], [], cell)
	var found: Dictionary = reach.get("found", {})
	if not found.has("goto"):
		return false
	start_candidate(h, {
		verb = act, need = need, cell = cell, thing_index = -1, target_kind = "",
		target_pos = target, stand_pos = stand,
		dist_m = float(land.dist_of(reach, cell)) * Land.CELL, benefit = benefit, score = score,
	}, reach, land, who, cause)
	return true

# Приказ игрока тоже ищет по тому, что человек видел и помнит.
static func _seen_reach(h: Human, land: Land, view: AgentView, need: String, season: int) -> Dictionary:
	var reach := land.reachable_from(h.pos, [need], [], -1, 130, season, {}, view.perception_binder())
	reach["subjective"] = true
	return reach
