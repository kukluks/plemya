extends RefCounted
# Выбирает одну цель. Активная держится, пока не выполнена и не стала
# невыполнимой. Прервать несрочную цель может
# срочная нужда, а уступчивую (yields) — любая более важная.

const GoalProvider = preload("res://simulation/goals/goal_provider.gd")

static func update(state, view) -> void:
	var known := GoalProvider.facts(view)
	var current := GoalProvider.rule_of(state.type)
	if not current.is_empty() and (GoalProvider.all_hold(current.done, known) or GoalProvider.any_holds(current.drop, known)):
		current = {}
	if state.is_blocked(state.type, view.human.age_ticks):
		current = {}
	var keeps_urgent := not current.is_empty() and GoalProvider.is_urgent(current, known)

	var best: Dictionary = {}
	var best_rank := -1
	for rule in GoalProvider.candidates(known):
		var urgent := GoalProvider.is_urgent(rule, known)
		if state.is_blocked(rule.type, view.human.age_ticks):
			continue
		if rule.get("override", false):
			pass
		elif not current.is_empty() and not urgent:
			if keeps_urgent or not current.yields or rule.priority <= current.priority:
				continue
		elif keeps_urgent:
			continue
		var rank := int(rule.priority) + (1000 if urgent else 0)
		if rank > best_rank:
			best = rule
			best_rank = rank

	if not best.is_empty():
		state.set_goal(best.type, view.human.age_ticks, best.what)
		state.seen = known
	elif current.is_empty():
		state.clear()
