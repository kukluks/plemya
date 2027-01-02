extends RefCounted
# Пишет в журнал дела и цели человека. Только наблюдает, на поведение не влияет.
# Причины дела — цель и план. Свободно выбранное постороннее дело причин не имеет.

const GoalProvider = preload("res://simulation/goals/goal_provider.gd")

static func record(journal: EventJournal, tick: int, h: Human, was_busy: bool) -> void:
	if not h.goal.is_empty() and h.goal.event_id < 0:
		h.goal.event_id = journal.add(tick, &"goal_set", {goal = h.goal.type, what = h.goal.what}, h.id)
	for entry: Dictionary in h.plan.log:
		var causes: Array[int] = []
		if entry.type == &"action_interrupted" and h.action_event >= 0:
			causes.append(h.action_event)
			h.action_event = -1
			was_busy = false
		elif h.goal.event_id >= 0 and entry.get("goal", "") == h.goal.type:
			causes.append(h.goal.event_id)
		var data := entry.duplicate()
		data.erase("type")
		var event := journal.add(tick, entry.type, data, h.id, causes)
		if entry.type == &"plan_made":
			h.plan.event_id = event
	h.plan.log.clear()
	var busy := h.phase != "idle"
	if busy and not was_busy:
		var causes: Array[int] = []
		var rule := GoalProvider.rule_of(h.goal.type)
		var in_plan: bool = h.plan.running and h.plan.goal == h.goal.type
		if not rule.is_empty() and (in_plan or rule.verbs.has(h.verb)):
			causes.append(h.goal.event_id)
			if in_plan and h.plan.event_id >= 0:
				causes.append(h.plan.event_id)
			h.goal.where = [float(h.target_pos.x), float(h.target_pos.y)]
		var data := {verb = h.verb, target = h.target_kind, need = h.need_name, source = h.source, x = String.num(h.target_pos.x, 2), y = String.num(h.target_pos.y, 2)}
		if h.need_name != "none":
			data.level = String.num(h.get_need(h.need_name), 1)
		h.action_event = journal.add(tick, &"action_started", data, h.id, causes)
	elif was_busy and not busy:
		var causes: Array[int] = []
		if h.action_event >= 0:
			causes.append(h.action_event)
		h.journal_done(journal, tick, causes)
