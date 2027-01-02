extends RefCounted
# Что человек видел в хижинах: "x,y" -> {dry_meat, plants, wood}.
var seen := {}
var trap := {}   # свой силок, каким его помнят: {x, y, age}; пусто — силка нет

func amount(item: String, family: int) -> float:
	var total := 0.0
	for key in seen:
		if WorldState.family_of_pile(key) == family:
			total += float(seen[key].get(item, 0.0))
	return total

# Еда в чужих кучах, какой её видели.
func others_food(family: int) -> float:
	var total := 0.0
	for key in seen:
		if WorldState.family_of_pile(key) != family:
			total += float(seen[key].get("dry_meat", 0.0)) + float(seen[key].get("plants", 0.0))
	return total
