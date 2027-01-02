extends RefCounted
# Навыки: как хорошо получается (0..1), растут от практики.
const Balance = preload("res://simulation/balance.gd")

var values := {}

func level(kind: String) -> float:
	return float(values.get(kind, 0.0))

func practice(kind: String) -> void:
	values[kind] = minf(1.0, level(kind) + Balance.SKILL_GAIN)
