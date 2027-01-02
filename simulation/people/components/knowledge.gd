extends RefCounted
# Что человек ЗНАЕТ (отдельно от того, насколько умело это делает — skills.gd).
# ЗАГОТОВКА: все знают базовое, поэтому пока не сохраняется.
const KnowledgeData = preload("res://simulation/knowledge_data.gd")

var ways: Array = KnowledgeData.BASIC.duplicate()

func knows(way_id: String) -> bool:
	return ways.has(way_id)
