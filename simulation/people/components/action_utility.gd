extends RefCounted
# Оценка действия: опыт - страх - социальное, поверх базовой оценки.
# Параметры (effort, danger, future) живут в actions_data.gd.
# Если действие неизвестно - берутся нули.

const ActionsData = preload("res://simulation/actions_data.gd")

static func evaluate(h: Human, candidate: Dictionary) -> float:
	var base := float(candidate.get("score", 0.0))
	if not is_finite(base):
		return 0.0
	if base <= 0.0:
		return base
	var verb := str(candidate.get("verb", ""))
	var params: Dictionary = ActionsData.of(verb)
	var effort := float(params.get("effort", 0.0))
	var danger := float(params.get("danger", 0.0))
	if params.has("danger_by_species"):
		var tk := str(candidate.get("target_kind", ""))
		if tk != "":
			danger = float(params.get("danger_by_species", {}).get(tk, danger))
	var future := float(params.get("future", 0.0))
	var fatigue := clampf(1.0 - h.energy / 100.0, 0.0, 1.0)
	var injury := clampf(1.0 - h.health / 100.0, 0.0, 1.0)
	var target := str(candidate.get("target_kind", ""))
	var experience := h.experience.estimate(verb, target)
	var learned := (experience - 0.5) * 0.36
	var lowest := minf(minf(h.food, h.thirst), minf(h.energy, h.warmth))
	var freedom := clampf((lowest - 10.0) / 30.0, 0.0, 1.0)
	var cost := effort * fatigue * 0.18
	cost += danger * (0.5 + injury) * 0.20
	cost += effort * h.emotion.stress * 0.15
	var modifier := learned + future * 0.5 - cost
	# Уверенность в памяти: если плохо помнит - меньше верит.
	var ti := int(candidate.get("thing_index", -1))
	if ti >= 0:
		var mkey := str(candidate.get("need", "")) + ":" + str(ti)
		var mconf := h.memory.confidence(mkey, h.age_ticks)
		modifier -= (1.0 - mconf) * 0.20
	# Социальное (для hut_rest): привязанность/обида к тем, кто рядом.
	var social := float(candidate.get("social", 0.0))
	modifier += social * 0.15
	# Страх и горький опыт учитываются один раз и могут пересилить выгоду.
	var dread := h.emotion.fear if danger > 0.04 else 0.0
	var distrust := clampf((0.45 - experience) * 3.0, 0.0, 1.0)
	var aversion := clampf(0.75 * maxf(dread, distrust), 0.0, 0.60)
	var floor_value := -0.30 - aversion
	modifier -= aversion
	if verb in ["warm", "fuel"]:
		modifier += h.emotion.attachment * 0.15
	modifier = clampf(modifier, floor_value, 0.30)
	candidate["experience"] = experience
	candidate["estimated_cost"] = cost
	candidate["future_value"] = future
	return base * (1.0 + modifier * freedom)