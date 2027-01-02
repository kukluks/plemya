extends RefCounted
# GOAP: от желаемого назад. Что даёт это? Что нужно для того дела? И так далее.
# Знает только факты человека; сами дела и их pre/gives — в actions_data.gd.

const ActionsData = preload("res://simulation/actions_data.gd")

const MAX_STEPS := 5
# Какой факт нужен каждой цели.
const WANTS := {get_safe = "safe", drink_now = "watered", eat_now = "fed", warm_up = "warm", rest = "rested",
	gather_wood = "wood", tend_fire = "fire", dry_meat = "dry_meat", stock_meat = "raw_meat", winter_stock = "stored", make_tool = "tool", traps = "trap", make_clothes = "clothes", fix_hut = "shelter"}

# Все цепочки дел (не длиннее MAX_STEPS), после которых будет факт want.
static func search(want: String, state: Dictionary, seen: Array = []) -> Array:
	var result: Array = []
	if seen.has(want) or seen.size() >= MAX_STEPS:
		return result
	for action in ActionsData.ACTIONS:
		if not action.gives.has(want):
			continue
		var chains: Array = [[]]
		for need: String in action.pre:
			if state.get(need, false):
				continue
			var joined: Array = []
			for head: Array in chains:
				for tail: Array in search(need, state, seen + [want]):
					joined.append(head + tail)
			chains = joined
		for chain: Array in chains:
			if chain.size() < MAX_STEPS:
				result.append(chain + [action.name])
	return result
