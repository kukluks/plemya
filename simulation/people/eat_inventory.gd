extends RefCounted
# Есть то, что несёшь с собой.

const FOOD_VALUES := {
	"meat": 40.0,
	"plants": 25.0,
	"dry_meat": 52.0
}

const FOOD_BITE := 0.125
const FOOD_SATISFIED := 88.0

static func eat(h: Human) -> void:
	var item: String = h.action_target.item_id

	if not FOOD_VALUES.has(item):
		h.cancel_action()
		return

	var taken: float = h.inventory.take_item(item, FOOD_BITE)

	if taken <= 0.0:
		h.cancel_action()
		return

	h.add_need("food", taken * float(FOOD_VALUES[item]))

	if h.food >= FOOD_SATISFIED or h.inventory.amount_of(item) <= 0.01:
		h.finish_action(true)
