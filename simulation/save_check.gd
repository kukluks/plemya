extends RefCounted
# Проверка файла сохранения: битый файл не должен загрузиться наполовину.

static func valid_save(data: Dictionary) -> bool:
	if data.get("version") != Simulation.SAVE_VERSION:
		return false
	for key in ["tick", "rng_seed", "rng_state", "world", "journal"]:
		if not data.has(key):
			return false
	if not _is_integer_value(data.tick) or int(data.tick) < 0:
		return false
	if not _is_integer_value(data.rng_seed) or not _is_integer_value(data.rng_state):
		return false
	if not data.world is Dictionary or not data.journal is Array:
		return false

	var world_data: Dictionary = data.world
	if not world_data.has("people") or not world_data.people is Array:
		return false
	for person in world_data.people:
		if not person is Dictionary or not _valid_person(person):
			return false
	if world_data.has("animals"):
		if not world_data.animals is Array:
			return false
		for animal in world_data.animals:
			if not animal is Dictionary or not _valid_animal(animal):
				return false
	if world_data.has("next_animal_id"):
		if not _is_integer_value(world_data.next_animal_id) or int(world_data.next_animal_id) < 1:
			return false
	if world_data.has("huts"):
		if not _valid_amounts(world_data.huts):
			return false
	if world_data.has("traps"):
		if not world_data.traps is Array:
			return false
		for trap in world_data.traps:
			if not trap is Array or trap.size() != 4:
				return false
			if not _is_integer_value(trap[0]) or not _is_encoded_number(trap[1]) or not _is_encoded_number(trap[2]) or not _is_integer_value(trap[3]):
				return false
	if world_data.has("stores"):
		if not world_data.stores is Dictionary:
			return false
		for items in world_data.stores.values():
			if not _valid_amounts(items):
				return false
	for key in ["thing_amounts"]:
		if world_data.has(key):
			if not world_data[key] is Array:
				return false
			for amount in world_data[key]:
				if not _is_encoded_number(amount):
					return false
	for key in ["fire_levels", "acorn_amounts"]:
		if world_data.has(key):
			if not world_data[key] is Array:
				return false
			for pair in world_data[key]:
				if not pair is Array or pair.size() != 2:
					return false
				if not _is_integer_value(pair[0]) or not _is_encoded_number(pair[1]):
					return false

	for event in data.journal:
		if not event is Dictionary:
			return false
		for key in ["id", "tick", "type", "actor", "data", "causes"]:
			if not event.has(key):
				return false
		if not _is_integer_value(event.id) or not _is_integer_value(event.tick) or not _is_integer_value(event.actor):
			return false
		if not event.type is String or not event.data is Dictionary or not event.causes is Array:
			return false
		for cause in event.causes:
			if not _is_integer_value(cause):
				return false
	return true

static func _valid_person(data: Dictionary) -> bool:
	if not data.has_all(["id", "name", "pos"]):
		return false
	if not _is_integer_value(data.id) or not data.name is String or not _valid_vector(data.pos):
		return false
	for key in ["target_pos", "stand_pos"]:
		if data.has(key) and not _valid_vector(data[key]):
			return false
	if data.has("wide_search_pos") and not _valid_vector(data.wide_search_pos, true):
		return false
	for key in ["facing", "food", "thirst", "energy", "warmth", "health", "reserve", "hour_now", "meat", "dry_meat", "wood"]:
		if data.has(key) and not _is_encoded_number(data[key]):
			return false
	if data.has("path"):
		if not data.path is Array:
			return false
		for point in data.path:
			if not _valid_vector(point):
				return false
	for key in ["cache", "last_choice", "pending_command", "goal", "plan", "memory", "experience", "personality", "emotion", "relationships", "inventory", "hut_known", "trap_known"]:
		if data.has(key) and not data[key] is Dictionary:
			return false
	if data.has("cache"):
		for amount in data.cache.values():
			if not _is_encoded_number(amount):
				return false
	if data.has("trap_known") and not data.trap_known.is_empty():
		for key in ["x", "y"]:
			if not _is_encoded_number(data.trap_known.get(key)):
				return false
		if not data.trap_known.has("age") or not _is_integer_value(data.trap_known.age):
			return false
	if data.has("hut_known"):
		for items in data.hut_known.values():
			if not _valid_amounts(items):
				return false
	if data.has("inventory"):
		for amount in data.inventory.values():
			if not _is_encoded_number(amount):
				return false
	if data.has("goal"):
		var goal_data: Dictionary = data.goal
		if goal_data.has("where"):
			if not goal_data.where is Array:
				return false
			for coordinate in goal_data.where:
				if not _is_encoded_number(coordinate):
					return false
		if goal_data.has("blocked") and not goal_data.blocked is Dictionary:
			return false
	if data.has("plan"):
		var plan_data: Dictionary = data.plan
		if plan_data.has("steps") and not plan_data.steps is Array:
			return false
		if plan_data.has("recipes") and not plan_data.recipes is Array:
			return false
		for key in ["fails", "excluded"]:
			if plan_data.has(key) and not plan_data[key] is Dictionary:
				return false
	if data.has("memory"):
		for entry in data.memory.values():
			if not entry is Array or (entry.size() != 2 and entry.size() != 4):
				return false
			if not _is_encoded_number(entry[0]) or not _is_integer_value(entry[1]):
				return false
			if entry.size() == 4 and (not _is_encoded_number(entry[2]) or not _is_encoded_number(entry[3])):
				return false
	return true

static func _valid_amounts(items: Variant) -> bool:
	if not items is Dictionary:
		return false
	for amount in items.values():
		if not _is_encoded_number(amount):
			return false
	return true

static func _valid_animal(data: Dictionary) -> bool:
	if not data.has("pos") or not _valid_vector(data.pos):
		return false
	for key in ["target_pos", "anchor"]:
		if data.has(key) and not _valid_vector(data[key]):
			return false
	if data.has("threat_pos") and not _valid_vector(data.threat_pos, true):
		return false
	for key in ["facing", "hunger", "stamina", "health", "zigzag_dir", "carcass"]:
		if data.has(key) and not _is_encoded_number(data[key]):
			return false
	return true

static func _valid_vector(value: Variant, allow_infinite := false) -> bool:
	return value is Array and value.size() == 2 and _is_encoded_number(value[0], allow_infinite) and _is_encoded_number(value[1], allow_infinite)

static func _is_integer_value(value: Variant) -> bool:
	if value is int:
		return true
	if value is float:
		return is_finite(value) and value == floorf(value)
	if value is String:
		return String(value).is_valid_int()
	return false

static func _is_encoded_number(value: Variant, allow_infinite := false) -> bool:
	if value is String:
		var raw := String(value).strip_edges()
		if ExactNumbers.is_hex_encoded(raw):
			var decoded := ExactNumbers.decode(raw)
			return not is_nan(decoded) and (allow_infinite or is_finite(decoded))
		if raw.begins_with("["):
			var parsed: Variant = JSON.parse_string(raw)
			return parsed is Array and _is_encoded_number(parsed, allow_infinite)
		return raw.is_valid_float() and not is_nan(raw.to_float()) and (allow_infinite or is_finite(raw.to_float()))
	if value is PackedByteArray:
		if value.size() not in [8, 12]:   # float32 и float64 у var_to_bytes
			return false
		var decoded := ExactNumbers.decode(value)
		return not is_nan(decoded) and (allow_infinite or is_finite(decoded))
	if value is Array:
		if value.size() not in [8, 12]:   # float32 и float64 у var_to_bytes
			return false
		for byte in value:
			if not _is_integer_value(byte) or int(byte) < 0 or int(byte) > 255:
				return false
		var decoded := ExactNumbers.decode(value)
		return not is_nan(decoded) and (allow_infinite or is_finite(decoded))
	if value is int or value is float:
		return not is_nan(float(value)) and (allow_infinite or is_finite(float(value)))
	return false
