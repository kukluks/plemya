extends RefCounted
# Все действия: одна запись — всё, что известно о действии.
# name, verb   — имя варианта и дело (у «eat» два варианта: с куста и из запаса)
# need         — ради какой нужды действие рассматривается
# requirements — проверки [вид, число], см. candidate_builder.gd
# build        — метод модуля actions/<verb>.gd, который предлагает варианты
# duration     — сколько игровых минут делается дело, делённые на минуты тика (M) (у охоты нет: пока не догонит)
# effort, danger, future, score_fraction — как оценивать дело
# pre, gives   — что должно быть и что появляется: из этого GOAP строит цепочки.
#                Сам эффект считает work() в actions/<verb>.gd
# Параметры оценки берутся из записи, у которой name == verb.
# Чтобы добавить действие: запись сюда, файл в actions/ и строка в registry.gd.

const M := WorldTime.MINUTES_PER_TICK

const ACTIONS := [
	{name = "make_tool", verb = "make_tool", need = "craft", requirements = [], build = "build",
		effort = 0.1, danger = 0.0, future = 0.15, score_fraction = 1.0, pre = ["wood"], gives = ["tool"]},
	{name = "set_trap", verb = "set_trap", need = "craft", requirements = [], build = "build_set",
		effort = 0.1, danger = 0.0, future = 0.15, score_fraction = 1.0, pre = ["wood"], gives = ["trap"]},
	{name = "check_trap", verb = "check_trap", need = "craft", requirements = [], build = "build_check",
		effort = 0.1, danger = 0.0, future = 0.15, score_fraction = 1.0, pre = [], gives = ["raw_meat", "food_carried"]},
	{name = "sew", verb = "sew", need = "craft", requirements = [], build = "build",
		effort = 0.1, danger = 0.0, future = 0.15, score_fraction = 1.0, pre = [], gives = ["clothes"]},
	{name = "repair", verb = "repair", need = "craft", requirements = [], build = "build_repair",
		effort = 0.1, danger = 0.0, future = 0.15, score_fraction = 1.0, pre = ["wood"], gives = ["shelter"]},
	{name = "forage", verb = "forage", need = "stores", requirements = [], build = "build",
		duration = 72 / M, effort = 0.1, danger = 0.0, future = 0.1, score_fraction = 1.0, pre = [], gives = ["plants"]},
	{name = "stash", verb = "stash", need = "stores", requirements = [], build = "build",
		duration = 18 / M, effort = 0.1, danger = 0.0, future = 0.1, score_fraction = 1.0, pre = [], gives = ["stored"]},
	{name = "ask", verb = "ask", need = "food", requirements = [], build = "build_ask",
		duration = 12 / M, effort = 0.1, danger = 0.0, future = 0.0, score_fraction = 1.0, pre = [], gives = ["food_carried"]},
	{name = "sit", verb = "sit", need = "none", requirements = [], build = "build",
		duration = 60 / M, effort = 0.0, danger = 0.0, future = 0.0, score_fraction = 1.0, pre = [], gives = []},
	{name = "give", verb = "give", need = "give", requirements = [], build = "build_give",
		duration = 12 / M, effort = 0.1, danger = 0.0, future = 0.1, score_fraction = 1.0, pre = [], gives = []},
	{name = "unstash", verb = "unstash", need = "cache", requirements = [], build = "build_take",
		duration = 18 / M, effort = 0.1, danger = 0.0, future = 0.1, score_fraction = 1.0, pre = [], gives = ["food_carried", "wood"]},
	{name = "flee", verb = "flee", need = "safety", requirements = [], build = "build",
		effort = 0.0, danger = 0.0, future = 0.0, score_fraction = 1.0, pre = [], gives = ["safe"]},
	{name = "drink", verb = "drink", need = "thirst", requirements = [], build = "build",
		duration = 18 / M, effort = 0.02, danger = 0.0, future = 0.0, score_fraction = 0.75, pre = [], gives = ["watered"]},
	{name = "eat", verb = "eat", need = "food", requirements = [], build = "build",
		duration = 24 / M, effort = 0.03, danger = 0.0, future = 0.0, score_fraction = 0.55, pre = [], gives = ["fed"]},
	{name = "warm", verb = "warm", need = "warmth", requirements = [["fire_ge", 0.15]], build = "build",
		duration = 84 / M, effort = 0.01, danger = 0.0, future = 0.0, score_fraction = 0.65, pre = ["fire"], gives = ["warm"]},
	{name = "rest", verb = "rest", need = "energy", requirements = [["need_below_threshold", "energy"]], build = "build",
		duration = 192 / M, effort = 0.0, danger = 0.0, future = 0.0, score_fraction = 1.0, pre = [], gives = ["rested"]},
	{name = "eat_inventory", verb = "eat", need = "food", requirements = [["need_below_threshold", "food"]], build = "build_eat_inventory",
		pre = ["food_carried"], gives = ["fed"]},
	{name = "butcher", verb = "butcher", need = "food", requirements = [["meat_below", 4.0]], build = "build",
		duration = 84 / M, effort = 0.30, danger = 0.03, future = 0.08, score_fraction = 1.0, pre = ["carcass"], gives = ["raw_meat", "food_carried"]},
	{name = "hunt", verb = "hunt", need = "food", requirements = [["food_below", 75.0]], build = "build",
		effort = 0.75, danger = 0.15, danger_by_species = {"rabbit": 0.05, "deer": 0.10, "boar": 2.0},
		future = 0.05, score_fraction = 1.0, pre = [], gives = ["carcass"]},
	{name = "fish", verb = "fish", need = "food", requirements = [["need_below_threshold", "food"]], build = "build",
		duration = 108 / M, effort = 0.15, danger = 0.02, future = 0.0, score_fraction = 1.0, pre = [], gives = ["fed"]},
	{name = "gather", verb = "gather", need = "wood", requirements = [["fire_active"], ["wood_below", 0.5], ["fire_lt", 0.85]], build = "build",
		duration = 60 / M, effort = 0.35, danger = 0.0, future = 0.12, score_fraction = 1.0, pre = [], gives = ["wood"]},
	{name = "fuel", verb = "fuel", need = "warmth", requirements = [["fire_active"], ["wood_ge", 0.5], ["fire_lt", 0.95]], build = "build",
		duration = 36 / M, effort = 0.10, danger = 0.0, future = 0.10, score_fraction = 1.0, pre = ["wood"], gives = ["fire"]},
	{name = "dry", verb = "dry", need = "warmth", requirements = [["fire_active"], ["meat_ge", 0.8], ["dry_meat_below", 16.0], ["fire_gt", 0.05]], build = "build",
		duration = 96 / M, effort = 0.20, danger = 0.0, future = 0.15, score_fraction = 1.0, pre = ["fire", "raw_meat"], gives = ["dry_meat", "food_carried"]},
]

# Запись дела по его имени. Пусто — у дела нет записи (бродить, идти).
static func of(verb: String) -> Dictionary:
	for action in ACTIONS:
		if action.name == verb:
			return action
	return {}
