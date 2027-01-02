extends RefCounted
# Оценка дела: острота нужды * польза * доля - дорога + привычка - штрафы.
# Доля (score_fraction) берётся из actions_data.gd.

const Balance = preload("res://simulation/balance.gd")
const ActionsData = preload("res://simulation/actions_data.gd")

static func score_for(h: Human, cand: Dictionary) -> float:
        var act := str(cand.get("verb", ""))
        var benefit := float(cand.get("benefit", 0.0))
        var fraction := benefit
        var params: Dictionary = ActionsData.of(act)
        if not params.is_empty():
                fraction = benefit * float(params.get("score_fraction", 1.0))
        var urgency := BodyNeeds.urgency_of(h, str(cand.get("need", "")))
        if h.is_stocking() and str(cand.get("need", "")) == "food":
                urgency = maxf(urgency, Balance.STOCK_URGENCY)
        var score := urgency * fraction * Balance.SCORE_SCALE
        var dist := float(cand.get("dist_m", 0.0))
        score -= dist / Human.STEP * Balance.DISTANCE_PENALTY
        if act == h.last_verb:
                score += Balance.HABIT_LAST_BONUS
        if act == h.habit_verb:
                score += Habits.loyalty(h)
        if h.health < Balance.INJURED_HEALTH and dist > Balance.INJURED_DIST:
                score -= Balance.INJURED_PENALTY
        if h.warmth < Balance.COLD_WARMTH and act != "warm" and dist > Balance.COLD_DIST:
                score -= Balance.COLD_PENALTY
        if h.energy < Balance.TIRED_ENERGY and act != "rest" and dist > Balance.TIRED_DIST:
                score -= Balance.TIRED_PENALTY
        if act == "rest" and h.warmth < Balance.REST_FREEZING_WARMTH:
                score *= Balance.REST_FREEZING_MULT
        if act == "rest" and h.food < Balance.REST_STARVING_FOOD:
                score *= Balance.REST_STARVING_MULT
        return score