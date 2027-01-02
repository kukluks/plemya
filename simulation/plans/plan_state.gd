extends RefCounted
# Текущий план человека и всё, что помнит исполнитель. Целиком сохраняется.

var goal := ""              # ради какой цели план
var method := ""            # выбранный способ
var steps: Array = []       # имена дел по порядку
var step := 0
var running := false        # идущее дело — шаг этого плана
var event_id := -1          # запись о плане в журнале
var fails := {}             # "цель/способ" -> провалы подряд
var excluded := {}          # "цель/способ" -> до какого age_ticks не брать
var alarm := ""             # срочная цель, на которую уже среагировали
var seen_health := 100.0    # здоровье на прошлом тике: заметить удар
var danger_until := 0       # до какого age_ticks человек напуган ударом
var origin := ""            # habit — из методов, invented — придуман GOAP, learned — свой рецепт
var recipes: Array = []     # чему научился: {goal, steps}
var log: Array = []         # события для журнала, забирает action_recorder

func is_empty() -> bool:
	return goal.is_empty()

func clear() -> void:
	goal = ""
	method = ""
	origin = ""
	steps = []
	step = 0
	running = false
	event_id = -1

func to_dict() -> Dictionary:
	return {goal = goal, method = method, steps = steps, step = step, running = running, event_id = event_id,
		fails = fails, excluded = excluded, alarm = alarm, seen_health = ExactNumbers.encode(seen_health),
		danger_until = danger_until, origin = origin, recipes = recipes}

func load_dict(data: Dictionary) -> void:
	goal = str(data.get("goal", ""))
	method = str(data.get("method", ""))
	steps = (data.get("steps", []) as Array).duplicate()
	step = int(data.get("step", 0))
	running = bool(data.get("running", false))
	event_id = int(data.get("event_id", -1))
	fails = {}
	for key in data.get("fails", {}):
		fails[key] = int(data.fails[key])
	excluded = {}
	for key in data.get("excluded", {}):
		excluded[key] = int(data.excluded[key])
	alarm = str(data.get("alarm", ""))
	seen_health = ExactNumbers.decode(data.get("seen_health", 100.0), 100.0)
	danger_until = int(data.get("danger_until", 0))
	origin = str(data.get("origin", ""))
	recipes = (data.get("recipes", []) as Array).duplicate(true)
