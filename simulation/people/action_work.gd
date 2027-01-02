extends RefCounted

const InteractionRules = preload("res://simulation/people/components/interaction_rules.gd")
const Balance = preload("res://simulation/balance.gd")

const Registry = preload("res://simulation/actions/registry.gd")

static func work(h: Human, world: WorldState, rng: RandomNumberGenerator, fish_factor := 1.0, land: Land = null) -> void:
	var active_land := land if land != null else Land.get_shared()

	if h.thing_index >= 0:
		match h.verb:
			"eat":
				h.memory.observe(h.thing_index, "food", h.pos, h.age_ticks, active_land, world)
			"gather":
				h.memory.observe(h.thing_index, "wood", h.pos, h.age_ticks, active_land, world)
			"fuel", "warm", "dry":
				h.memory.observe(h.thing_index, "fire", h.pos, h.age_ticks, active_land, world)

	if not InteractionRules.can_work(h, world, active_land):
		h.cancel_action()
		return
	var module = Registry.MODULES.get(h.verb)
	if module != null and h.verb != "hunt":
		if not module.work(h, world, rng, fish_factor, land, active_land):
			return
	else:
		h.work_left -= 1
	if h.work_left <= 0:
		h.finish_action(true)

# Ближайшая взрослая добыча в радиусе. Волка человек не трогает.
