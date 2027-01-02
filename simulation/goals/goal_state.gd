extends RefCounted
# Активная цель человека. Пустой type — цели нет.

var type := ""
var since := 0      # age_ticks, когда цель появилась
var what := ""      # что нужно
var where: Array = []   # [x, y] места, когда человек за это взялся
var who := -1       # у кого или с кем (пока всегда никто)
var seen := {}      # что человек знал, когда взялся за цель (для панели, не сохраняется)
var event_id := -1  # запись о цели в журнале
var blocked := {}   # цель -> до какого age_ticks для неё нет способа

func block(goal_type: String, until: int) -> void:
	blocked[goal_type] = until

func is_blocked(goal_type: String, tick: int) -> bool:
	return tick < int(blocked.get(goal_type, 0))

func is_empty() -> bool:
	return type.is_empty()

func set_goal(new_type: String, tick: int, new_what := "") -> void:
	type = new_type
	since = tick
	what = new_what
	where = []
	who = -1
	event_id = -1

func clear() -> void:
	type = ""
	since = 0
	what = ""
	where = []
	who = -1
	event_id = -1

func to_dict() -> Dictionary:
	return {type = type, since = since, what = what, where = where.map(func(v): return ExactNumbers.encode(float(v))), who = who, event_id = event_id, blocked = blocked}

func load_dict(data: Dictionary) -> void:
	type = str(data.get("type", ""))
	since = int(data.get("since", 0))
	what = str(data.get("what", ""))
	where = []
	for v in data.get("where", []):
		where.append(ExactNumbers.decode(v))
	who = int(data.get("who", -1))
	event_id = int(data.get("event_id", -1))
	blocked = {}
	for key in data.get("blocked", {}):
		blocked[key] = int(data.blocked[key])
