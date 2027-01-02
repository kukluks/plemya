extends RefCounted

var fear := 0.0
var stress := 0.0
var fatigue := 0.0
var attachment := 0.0   # привязанность к костру, не угасает

func add_fear(a: float) -> void:
    fear = clampf(fear + a, 0.0, 1.0)

func add_stress(a: float) -> void:
    stress = clampf(stress + a, 0.0, 1.0)

func add_fatigue(a: float) -> void:
    fatigue = clampf(fatigue + a, 0.0, 1.0)

func decay(neuroticism: float, conscientiousness: float) -> void:
    fear = maxf(0.0, fear - 0.2 * WorldTime.MINUTES_PER_TICK / 60.0 * (1.0 - neuroticism * 0.5))
    stress = maxf(0.0, stress - 0.1 * WorldTime.MINUTES_PER_TICK / 60.0 * (1.0 - conscientiousness * 0.3))
    fatigue = maxf(0.0, fatigue - 0.3 * WorldTime.MINUTES_PER_TICK / 60.0)

func to_dict() -> Dictionary:
    return {
        "fear": ExactNumbers.encode(fear),
        "stress": ExactNumbers.encode(stress),
        "fatigue": ExactNumbers.encode(fatigue),
        "attachment": ExactNumbers.encode(attachment)
    }

func load_dict(d: Dictionary) -> void:
    fear = clampf(ExactNumbers.decode(d.get("fear", 0.0)), 0.0, 1.0)
    stress = clampf(ExactNumbers.decode(d.get("stress", 0.0)), 0.0, 1.0)
    fatigue = clampf(ExactNumbers.decode(d.get("fatigue", 0.0)), 0.0, 1.0)
    attachment = clampf(ExactNumbers.decode(d.get("attachment", 0.0)), 0.0, 1.0)
