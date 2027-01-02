extends RefCounted
# Чувства: что с человеком случилось → что он чувствует. И смерть.

const DEATH_TICKS := WorldTime.TICKS_PER_DAY   # столько тиков на нуле здоровья — смерть

# Каждый тик, после тела.
static func live(h: Human, land: Land) -> void:
	var person := h.personality
	h.emotion.decay(person.neuroticism, person.conscientiousness)
	if h.food < 25.0 or h.thirst < 25.0:
		h.emotion.add_stress(0.2 * WorldTime.MINUTES_PER_TICK / 60.0 * (1.0 + person.neuroticism * 0.5))
	if h.phase == "do" and h.verb == "warm" and land.from_fire(h.pos) <= 4.5:
		h.emotion.attachment = minf(1.0, h.emotion.attachment + 0.01 * WorldTime.MINUTES_PER_TICK / 60.0 * (1.0 + person.openness * 0.5))
	h.starving = h.starving + 1 if h.health <= 0.0 else 0
	if h.starving >= DEATH_TICKS:
		h.dead = true
		h.phase = "idle"
		h.path.clear()
		h.why = "умер от истощения"

# Ударили. Во время охоты страх и дурной опыт ложатся на этого зверя.
static func hurt(h: Human, species: String) -> void:
	h.emotion.add_fear(0.6 * (1.0 + h.personality.neuroticism * 0.5))
	if not species.is_empty():
		# Только этот зверь и его род: на мелкую охоту страх не переносится.
		for key in ["hunt:" + species, "hunt:" + h.experience.category(species)]:
			h.experience.learn(key, false)
			h.experience.learn(key, false)
