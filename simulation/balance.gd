extends RefCounted
# Константы баланса. Один смысл = одно имя.
# Группы: поиск, нужды, оценка, отдых, еда, мясо, костёр.

# Поиск и движение
const WIDE_SEARCH_STEPS := 260
const NORMAL_SEARCH_STEPS := 130
const WIDE_SEARCH_URGENT := 20.0
const WIDE_SEARCH_RETURN_DIST_SQ := 6400.0
const FIRE_LOW := 0.45
const WOOD_LOW := 0.5
const WOOD_TARGET := 3.0

# Нужды
const DISCOMFORT_THRESHOLD := 0.45
const INJURED_HEALTH := 45.0
const INJURED_DIST := 40.0
const INJURED_PENALTY := 8.0
const COLD_WARMTH := 25.0
const COLD_DIST := 30.0
const COLD_PENALTY := 6.0
const TIRED_ENERGY := 25.0
const TIRED_DIST := 40.0
const TIRED_PENALTY := 5.0
const REST_FREEZING_WARMTH := 15.0
const REST_FREEZING_MULT := 0.3
const REST_STARVING_FOOD := 15.0
const REST_STARVING_MULT := 0.35
const BOAR_DANGER_PENALTY := 10.0

# Оценка действия
# Запасы на зиму
const RAW_SPOIL_PER_DAY := 0.12     # сырое мясо портится; зимой мёрзнет и лежит
const CARRY_STORES := 8.0           # столько припасов помещается на себе
const CACHE_FOOD_CAP := 120.0
const CACHE_WOOD_CAP := 40.0
const FORAGE_BITE := 2.5 * WorldTime.MINUTES_PER_TICK / 60.0   # еды с куста в час
const FORAGE_YIELD := 2.0           # порций из взятого
const TAKE_FOOD := 4.0
const UNSTASH_BELOW := 1.5          # меньше этого при себе — пора в запасы
const CACHE_WOOD_GOAL := 20.0       # столько дров хватает, чтобы считать запас готовым
const RETHINK_EVERY := 30 / WorldTime.MINUTES_PER_TICK   # полчаса между обычными пересчётами цели
const CRISIS_THIRST := 30.0         # ниже этих чисел человек думает каждый тик
const CRISIS_FOOD := 25.0
const CRISIS_WARMTH := 30.0
const CRISIS_ENERGY := 20.0
const ASK_FOOD := 45.0              # голоднее — просит
const TAKE_OTHER_FOOD := 25.0       # голоднее — может взять чужое
const ASK_RANGE := 60.0             # дальше не пойдёт просить
const TALK_REACH := 4.0
const GIVE_KIN_FOOD := 30.0         # своему отдаст, если сам не голоднее этого
const GIVE_STRANGER_FOOD := 55.0    # чужому — только сытый
const KEEP_FOOD := 1.0              # столько оставляет себе
const GIFT_FOOD := 3.0
const REFUSAL_GRUDGE := 0.1
const GIFT_TRUST := 0.15
const GIFT_ATTACHMENT := 0.1
const THEFT_GRUDGE := 0.3
const THEFT_DISTRUST := 0.2
const TOO_ANGRY_TO_ASK := 0.5
const REPAY_DEBT := 0.2
const DEBT_PER_FOOD := 0.1
const REPAY_FOOD := 70.0
const REPAY_STORES := 4.0
const WATCHED_PENALTY := 15.0
const WITNESS_RANGE := 30.0
const FOLLOW_TRIES := 3.0
const HUT_SEE := 8.0                # с этого расстояния видно, что в хижине

# Одежда и жильё
const HIDE_PER_SEW := 0.5
const HIDE_PER_MEAT := 0.25          # четыре порции мяса — одна шкура
const CLOTHES_WARMTH := 0.4          # целая одежда убавляет остывание на столько
const CLOTHES_WEAR := 1.0 / (400.0 / WorldTime.YEAR_SQUEEZE * WorldTime.TICKS_PER_DAY)   # чуть больше года
const HUT_START := 0.6
const HUT_DECAY := 0.5 / (WorldTime.DAYS_PER_YEAR * WorldTime.TICKS_PER_DAY)   # в тик; в мороз вдвое-втрое быстрее

# Добыча зимой: орудие, силки, лёд, навыки
const TOOL_WEAR := 1.0 / (120.0 * WorldTime.TICKS_PER_DAY)   # на 120 суток
const TRAP_DISTANCE := 30.0
const TRAP_WAIT := WorldTime.TICKS_PER_DAY   # сутки до проверки
const TRAP_CHANCE := 0.25          # плюс до 0.4 за умение
const TRAP_BREAKS := 0.12
const ICE_FISH_FACTOR := 0.6       # с орудием пробивают лёд
const SKILL_GAIN := 0.004
const LEARN_FOOD := 60.0            # голоднее этого — старается научиться лучше
const LEARN_RESERVE := 70.0
const LEARN_STORES := 30.0          # меньше этого в запасах — тоже
# Взрослые начинают уже умелыми, но разными: [от, до].
const START_SKILLS := {fish = [0.2, 0.8], trap = [0.2, 0.8], hunt = [0.0, 0.4], craft = [0.2, 0.7]}
# Плохая зима.
const BAD_WINTER_CHANCE := 0.25
const BAD_WINTER_COLD := 1.25
const BAD_WINTER_FISH := 0.5
const BAD_WINTER_TRAP := 0.5        # во столько раз реже добыча
const BAD_WINTER_BREAKS := 2.0      # во столько раз чаще ломаются

# Движение людей, метров в игровой час.
const WALK_M_PER_HOUR := 84.0       # на x1 это 1.4 м в реальную секунду
const RUN_M_PER_HOUR := 180.0
const ANIMAL_PACE := WALK_M_PER_HOUR / 20.0   # звери ускорены вместе с людьми
# Ночной сон.
const STROLL_CHANCE := 0.15         # как часто вместо отдыха идёт пройтись
const CAMP_RADIUS := 12.0          # ближе этого к хижине — уже «дома»
const RIVER_THIRST := 45.0         # хочет пить, а воды не видно — идёт к реке
const RIVER_NEAR := 10.0
const SLEEP_FROM_HOUR := 21.0
const SLEEP_TO_HOUR := 5.0
const SLEEP_NEEDS_ABOVE := 35.0     # жажда, голод и холод не ниже этого, чтобы лечь
const SLEEP_WAKE_BELOW := 20.0      # ниже этого просыпается
const SLEEP_ENERGY_PER_HOUR := 12.0
const SLEEP_DRAIN := 0.5            # во сне есть и пить хочется вдвое слабее
const METERS_PER_COST := 2.0        # расстояние в оценке дел; от тика не зависит
const BUSH_BITE_PER_HOUR := 2.5     # еды прямо с куста
# Тело, в игровой час.
const FOOD_PER_HOUR := 4.5
const WATER_PER_HOUR := 8.5
const ENERGY_PER_HOUR := 3.2
const TIRED_EXTRA_PER_HOUR := 0.8   # истощённый устаёт быстрее
const COLD_NIGHT_PER_HOUR := 5.0
const COLD_DAY_PER_HOUR := 1.5
const FIRE_WARMTH_PER_HOUR := 60.0
const HARM_PER_HOUR := 2.5
const HEAL_PER_HOUR := 0.3

const MIN_MEANINGFUL_SCORE := 4.0
const STOCK_RANGE := 45.0        # дальше от костра впрок не охотятся
const LOST_DISTANCE := 150.0     # замёрзший дальше этого сначала идёт домой
const HOME_LEG := 60.0           # домой идут отрезками: длинный путь не строится
const STOCK_URGENCY := 0.3     # насколько важна еда впрок для сытого
const SCORE_SCALE := 140.0
const DISTANCE_PENALTY := 0.45
const HABIT_LAST_BONUS := 3.0
const FRACTION_DRINK := 0.75
const FRACTION_EAT := 0.55
const FRACTION_WARM := 0.65

# Отдых и хижина
const REST_ENERGY_TOP := 85.0
const REST_ENERGY_SPAN := 70.0
const REST_BENEFIT_MIN := 0.15
const HUT_SEARCH_RADIUS := 90.0
const HUT_STAND_OFFSET := 3.4
const HUT_BENEFIT_BOOST := 1.35
const HUT_SOCIAL_RADIUS := 12.0
const HUT_SOCIAL_FACTOR := 0.5

# Еда и охота
const CARRIED_FOOD_MIN := 0.2
const CARRIED_FOOD_SPAN := 2.0
const CARRIED_BENEFIT_MIN := 0.2
const PREY_MEAT_DIVISOR := 8.0
const HUNT_BENEFIT_MIN := 0.2
const HUNT_BENEFIT_SCALE := 0.55
const HUNT_HUNGRY := 75.0
const FISH_BENEFIT := 0.45

# Мясо
const MEAT_FOR_BUTCHER := 4.0
const CARCASS_SEARCH_RADIUS := 70.0
const CARCASS_MEAT_DIVISOR := 4.0
const BUTCHER_BENEFIT_MIN := 0.15
const MEAT_FOR_DRY := 0.8
const DRY_MEAT_CAP := 16.0
const FIRE_FOR_DRY := 0.05

# Костёр и дрова
const WOOD_FOR_FUEL := 0.5
const FIRE_OUT := 0.15
const FIRE_TARGET_TOP := 0.85
const FIRE_FUEL_LIMIT := 0.95
const GATHER_FIRE_WEIGHT := 170.0
const GATHER_BENEFIT_WEIGHT := 30.0
const GATHER_CAP_HALF := 70.0
const GATHER_CAP_LOW := 120.0
const GATHER_EMERGENCY_SCORE := 100.0
const GATHER_STARVING_MULT := 0.5
const FOOD_STARVING := 15.0
const FUEL_BASE_WEIGHT := 110.0
const FUEL_URGENCY_WEIGHT := 60.0
# --- Охота ---
const HUNT_RADIUS := 140.0
const PREY_MIN_GROWTH := 0.6
const HUNT_MAX_TICKS := 4200 / WorldTime.MINUTES_PER_TICK   # 70 часов погони
const HUNT_MAX_DIST := 170.0
const HUNT_STRIKE_DIST := 1.8
const STRIKE_COOLDOWN := 30 / WorldTime.MINUTES_PER_TICK   # полчаса между ударами
const STRIKE_CHANCE_BASE := 0.55
const STRIKE_CHANCE_RABBIT := 0.45
const STRIKE_CHANCE_BOAR := 0.5
const BOAR_HIT_BACK_CHANCE := 0.45
const BOAR_HIT_DAMAGE_MIN := 5.0
const BOAR_HIT_DAMAGE_MAX := 11.0

# --- Движение ---
const HURT_HEALTH := 40.0
const HURT_SPEED_MULT := 0.75
const STAND_TOLERANCE := 0.72
const SEEK_NEAR_DIST := 3.0

# --- Еда и мясо ---
const MEAT_MIN := 0.05
const BUTCHER_BITE := 3.5 * WorldTime.MINUTES_PER_TICK / 60.0   # мяса в час
const FORCED_CARCASS_SEARCH := 240.0
const DRY_BITE := 1.5 * WorldTime.MINUTES_PER_TICK / 60.0   # мяса на сушку в час
const DRY_MEAT_LOSS := 0.5
const FISH_CAUGHT_FOOD := 16.0
const FISH_BASE_CHANCE := 1.2 * WorldTime.MINUTES_PER_TICK / 60.0   # поклёвок в час у неумелого
const HUNT_FORCED_BENEFIT := 0.6

# --- Костёр и дрова ---
const GATHER_WOOD_BITE := 3.0 * WorldTime.MINUTES_PER_TICK / 60.0   # хвороста в час
const FIRE_FUEL_BURN := 2.5 * WorldTime.MINUTES_PER_TICK / 60.0   # дров в костёр в час
const FIRE_FUEL_HEAT := 0.36
const FIRE_FULL := 1.0
const WOOD_FOR_FUEL_MIN := 0.25
const MEAT_FOR_DRY_MIN := 0.3
# --- Действия: восстановление и отдых ---
const DRINK_THIRST_GAIN := 250.0 * WorldTime.MINUTES_PER_TICK / 60.0   # вода: 250 в час
const EAT_BUSH_FOOD_MULT := 50.0
const WARM_SATISFIED := 85.0
const REST_SATISFIED := 85.0
const REST_HUT_GAIN := 80.0 * WorldTime.MINUTES_PER_TICK / 60.0   # силы в час
const REST_GROUND_GAIN := 55.0 * WorldTime.MINUTES_PER_TICK / 60.0   # силы в час
const HUT_RADIUS := 4.5

# --- Действия: сбор и сушка ---
const GATHER_MIN_YIELD := 1.0
const DRY_PIECE_MULT := 2.0

# --- Действия: охота и старт ---
const STRIKE_DAMAGE := 1.0
const MIN_HEALTH := 1.0
const START_RANGE_TOLERANCE := 0.5
const STAND_OFFSET := 1.5
const ARRIVED_EPS := 0.001
const WANDER_ATTEMPTS := 10
const WANDER_IDLE_TICKS := 18 / WorldTime.MINUTES_PER_TICK   # постоял после прогулки
const GOOD_ENOUGH := 60.0

# Satisficing: если ON, агент берёт первое действие со score >= GOOD_ENOUGH.
# Меняет поведение. По умолчанию OFF.
const SATISFICING_ENABLED := false
