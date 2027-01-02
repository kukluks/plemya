extends RefCounted

const Balance = preload("res://simulation/balance.gd")
const AgentView = preload("res://simulation/people/agent_view.gd")

static func hunt_seek(h: Human, land: Land, world: WorldState, rng: RandomNumberGenerator) -> void:
	var prey := AnimalWorld.animal_by_id(world, h.hunt_animal_id)
	h.hunt_ticks += 1
	h.strike_left = maxi(0, h.strike_left - 1)
	# Бежит туда, где видит зверя; не видит — туда, где видел в последний раз.
	var seen: bool = prey != null and not prey.removed and AgentView.new(h, world, land).can_see(prey.pos)
	var aim: Vector2 = prey.pos if seen else h.memory.place_of(h.hunt_animal_id, h.target_pos)
	if seen:
		h.memory.places["animal:" + str(prey.id)] = [prey.pos.x, prey.pos.y]
	if (seen and prey.dead) or (not seen and h.pos.distance_to(aim) < Balance.HUNT_STRIKE_DIST):
		h.why = "зверь уже мёртв" if seen else "зверь скрылся из виду"
		h.memory.forget("animal:" + str(h.hunt_animal_id))
		h.cancel_action()
		return
	var dist := h.pos.distance_to(aim)
	if h.hunt_ticks > Balance.HUNT_MAX_TICKS or dist > Balance.HUNT_MAX_DIST:
		h.why = "не догнал: зверь ушёл"
		h.cancel_action()
		return
	h.hurried = true
	if seen and dist < Balance.HUNT_STRIKE_DIST:
		h.face_toward(prey.pos)
		if h.strike_left <= 0:
			h.strike_left = Balance.STRIKE_COOLDOWN
			strike(h, prey, rng)
			if prey.dead:
				h.why = "догнал и забил зверя"
				h.practice("hunt")
				h.finish_action(true)
		return
	var speed := Human.RUN_STEP * (1.0 + 0.15 * h.skill("hunt") + (0.1 if h.tool > 0.0 else 0.0)) * (Balance.HURT_SPEED_MULT if h.health < Balance.HURT_HEALTH or h.body.reserve < 40.0 else 1.0)
	var dir := (aim - h.pos).normalized()
	for ang: float in [0.0, 0.55, -0.55, 1.05, -1.05, 1.7, -1.7]:
		var next := h.pos + dir.rotated(ang) * speed
		if not land.is_blocked(next):
			h.pos = next
			h.face_toward(next)
			return

static func strike(h: Human, prey: Animal, rng: RandomNumberGenerator) -> void:
	var chance := Balance.STRIKE_CHANCE_BASE
	if prey.species == "rabbit":
		chance = Balance.STRIKE_CHANCE_RABBIT
	elif prey.species == "boar":
		chance = Balance.STRIKE_CHANCE_BOAR
	if rng.randf() >= chance:
		return
	prey.health -= Balance.STRIKE_DAMAGE
	if prey.health <= 0.0:
		prey.die("human")
	elif prey.species == "boar" and rng.randf() < Balance.BOAR_HIT_BACK_CHANCE:
		h.health = minf(h.health, maxf(Balance.MIN_HEALTH, h.health - rng.randf_range(Balance.BOAR_HIT_DAMAGE_MIN, Balance.BOAR_HIT_DAMAGE_MAX)))
		h.why = "кабан ударил в ответ"

# Пойти в точку и делать там дело (отдых в хижине): дорогу строим сейчас.
