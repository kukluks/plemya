extends RefCounted
const Balance = preload("res://simulation/balance.gd")
# Методы HTN. Новый способ достичь цели = одна запись здесь.
# task  — цель (из goals_data.gd) или составная задача
# steps — по порядку: дела (name из actions_data.gd) или другие задачи
# when  — все условия должны выполняться: [факт, знак, число], как в целях
# Человек выбирает из всех подходящих способов по оценке первого шага.

const METHODS := [
	{task = "get_safe", name = "run_home", when = [], steps = ["flee"]},
	{task = "drink_now", name = "drink", when = [], steps = ["drink"]},
	{task = "rest", name = "lie_down", when = [], steps = ["rest"]},

	{task = "eat_now", name = "carried_food", when = [], steps = ["eat_inventory"]},
	{task = "eat_now", name = "berries", when = [], steps = ["eat"]},
	{task = "eat_now", name = "fishing", when = [], steps = ["fish"]},
	{task = "eat_now", name = "meat_meal", when = [], steps = ["get_meat", "eat_inventory"]},

	{task = "warm_up", name = "at_fire", when = [], steps = ["warm"]},
	{task = "warm_up", name = "feed_fire", when = [["fire", "<", 0.5]], steps = ["get_wood", "fuel", "warm"]},

	{task = "gather_wood", name = "gather", when = [], steps = ["gather"]},
	{task = "tend_fire", name = "add_wood", when = [], steps = ["fuel"]},
	{task = "dry_meat", name = "dry", when = [], steps = ["dry"]},
	{task = "stock_meat", name = "new_meat", when = [], steps = ["get_meat"]},

	{task = "eat_now", name = "ask", when = [], steps = ["ask", "eat_inventory"]},
	{task = "eat_now", name = "from_hut", when = [], steps = ["unstash", "eat_inventory"]},
	{task = "warm_up", name = "hut_wood", when = [["fire", "<", 0.5], ["cache_wood", ">", 0.5]], steps = ["unstash", "fuel", "warm"]},
	{task = "gather_wood", name = "from_hut", when = [["cache_wood", ">", 0.5]], steps = ["unstash"]},
	{task = "winter_stock", name = "forage", when = [["carried", "<", 6.0], ["cache_food", "<", Balance.CACHE_FOOD_CAP]], steps = ["forage"]},
	{task = "winter_stock", name = "store", when = [], steps = ["stash"]},
	{task = "winter_stock", name = "dry_catch", when = [["cache_food", "<", Balance.CACHE_FOOD_CAP]], steps = ["dry"]},
	{task = "winter_stock", name = "hunt_for_store", when = [["cache_food", "<", Balance.CACHE_FOOD_CAP]], steps = ["get_meat"]},
	{task = "winter_stock", name = "woodpile", when = [["cache_wood", "<", Balance.CACHE_WOOD_CAP]], steps = ["gather", "stash"]},

	{task = "make_clothes", name = "sew", when = [], steps = ["sew"]},
	{task = "fix_hut", name = "have_wood", when = [["wood", ">=", 1.0]], steps = ["repair"]},
	{task = "fix_hut", name = "get_wood", when = [["wood", "<", 1.0]], steps = ["gather", "repair"]},

	{task = "make_tool", name = "have_wood", when = [["wood", ">=", 1.0]], steps = ["make_tool"]},
	{task = "make_tool", name = "get_wood", when = [["wood", "<", 1.0]], steps = ["gather", "make_tool"]},
	{task = "traps", name = "check", when = [], steps = ["check_trap"]},
	{task = "traps", name = "set", when = [["wood", ">=", 1.0]], steps = ["set_trap"]},
	{task = "traps", name = "get_wood", when = [["wood", "<", 1.0]], steps = ["gather", "set_trap"]},
	{task = "eat_now", name = "from_trap", when = [], steps = ["check_trap", "eat_inventory"]},

	# Составные задачи
	{task = "get_wood", name = "in_hands", when = [["wood", ">=", 0.5]], steps = []},
	{task = "get_wood", name = "break_branches", when = [["wood", "<", 0.5]], steps = ["gather"]},
	{task = "get_meat", name = "known_carcass", when = [], steps = ["butcher"]},
	{task = "get_meat", name = "kill_and_cut", when = [], steps = ["make_kill", "butcher"]},
	{task = "make_kill", name = "chase", when = [], steps = ["hunt"]},
]
