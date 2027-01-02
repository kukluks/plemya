class_name HumanPanel extends PanelContainer
# Кто как живёт: нужды, запасы, цель, план и последние события.
# Только читает симуляцию. Tab или кнопка сворачивают панель.

const NEEDS := [["health", "Здоровье", Color(0.82, 0.28, 0.26)], ["food", "Сытость", Color(0.85, 0.60, 0.22)],
	["thirst", "Вода", Color(0.27, 0.58, 0.82)], ["warmth", "Тепло", Color(0.90, 0.43, 0.20)], ["energy", "Силы", Color(0.45, 0.70, 0.34)], ["reserve", "Запасы тела", Color(0.70, 0.62, 0.50)]]
const VERBS := {"drink": "пьёт", "eat": "ест", "warm": "греется", "rest": "отдыхает", "sleep": "спит", "sit": "сидит", "butcher": "разделывает тушу",
	"hunt": "охотится", "fish": "ловит рыбу", "gather": "собирает хворост", "fuel": "кормит костёр", "dry": "сушит мясо",
	"flee": "уходит в укрытие", "wander": "бродит", "go_to": "идёт", "make_tool": "делает орудие", "set_trap": "ставит силок", "check_trap": "проверяет силок", "sew": "шьёт одежду", "repair": "чинит хижину", "forage": "собирает припасы", "stash": "складывает припасы", "unstash": "берёт из запасов", "ask": "просит еды", "give": "несёт еду"}
const GOALS := {"get_safe": "спастись", "drink_now": "напиться", "eat_now": "поесть", "warm_up": "согреться", "rest": "отдохнуть",
	"gather_wood": "запасти дров", "tend_fire": "поддержать костёр", "dry_meat": "насушить мяса", "stock_meat": "запасти мяса", "winter_stock": "запастись на зиму", "make_tool": "сделать орудие", "traps": "заняться силками", "make_clothes": "одеться", "fix_hut": "починить хижину"}
const LOG_LINES := 8

var body := VBoxContainer.new()
var title: Label
var bars := {}
var stock: Label
var fear: Label
var now: Label
var goal: Label
var plan: Label
var reason: Label
var history: Label
var fold := Button.new()
var wait := 0.0
var _people := 1
var selected := 0               # номер человека в списке, о ком панель
var asking := false             # открыта страница «Почему?»
var why_page := ScrollContainer.new()
var why_label: Label
var why_button := Button.new()
var state_page := VBoxContainer.new()

signal person_chosen(human_index: int)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_top = 16.0
	offset_right = -16.0
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 300
	margin.add_child(rows)
	var head := HBoxContainer.new()
	rows.add_child(head)
	title = label(head, 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	fold.text = "–"
	fold.focus_mode = Control.FOCUS_NONE
	fold.custom_minimum_size = Vector2(32, 28)
	fold.pressed.connect(toggle)
	head.add_child(fold)
	for arrow in [["<", -1], [">", 1]]:
		var button := Button.new()
		button.text = arrow[0]
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(32, 28)
		button.pressed.connect(step_person.bind(arrow[1]))
		head.add_child(button)
	rows.add_child(body)
	why_button.text = "Почему? (I)"
	why_button.focus_mode = Control.FOCUS_NONE
	why_button.pressed.connect(toggle_why)
	body.add_child(why_button)
	body.add_child(state_page)
	why_page.custom_minimum_size = Vector2(0, 430)
	why_page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	why_page.visible = false
	body.add_child(why_page)
	why_label = label(why_page, 13)
	why_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for need in NEEDS:
		var line := HBoxContainer.new()
		state_page.add_child(line)
		var name_label := label(line, 14)
		name_label.text = need[1]
		name_label.custom_minimum_size.x = 96
		var bar := ProgressBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_theme_stylebox_override("fill", UiTheme.box(need[2], 5, 0))
		bar.add_theme_font_size_override("font_size", 12)
		bar.show_percentage = true
		line.add_child(bar)
		bars[need[0]] = bar
	stock = label(state_page, 13)
	fear = label(state_page, 13)
	state_page.add_child(HSeparator.new())
	now = label(state_page, 16)
	goal = label(state_page, 14)
	plan = label(state_page, 14)
	reason = label(state_page, 13)
	reason.modulate.a = 0.75
	state_page.add_child(HSeparator.new())
	history = label(state_page, 12)

func label(parent: Node, font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

func toggle_why() -> void:
	asking = not asking
	why_page.visible = asking
	state_page.visible = not asking
	why_button.text = "Назад к состоянию (I)" if asking else "Почему? (I)"
	wait = 0.0
	reset_size()

func step_person(way: int) -> void:
	choose(posmod(selected + way, maxi(1, _people)))
	person_chosen.emit(selected)

func choose(index: int) -> void:
	selected = index
	wait = 0.0

func toggle() -> void:
	body.visible = not body.visible
	fold.text = "–" if body.visible else "+"
	reset_size()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event as InputEventKey).physical_keycode == KEY_TAB:
		toggle()
	elif event.is_pressed() and not event.is_echo() and (event as InputEventKey).physical_keycode == KEY_I:
		toggle_why()

# Вызывается каждый кадр, а перерисовывает пять раз в секунду.
func refresh(sim: Simulation, delta: float) -> void:
	wait -= delta
	if wait > 0.0 or sim.world.people.is_empty():
		return
	wait = 0.2
	_people = sim.world.people.size()
	selected = posmod(selected, _people)
	var h: Human = sim.world.people[selected]
	title.text = h.name
	if asking:
		why_label.text = WhyText.why(sim, h)
	for need in NEEDS:
		bars[need[0]].value = h.body.reserve if need[0] == "reserve" else float(h.get(need[0]))
	stock.text = "Мясо %.1f · сушёное %.1f · дрова %.1f" % [h.meat, h.dry_meat, h.wood]
	var store := sim.world.store_of(sim.land.nearest_hut(h.pos), h.family)
	stock.text += "\nВ хижине: еда %.0f · дрова %.0f" % [float(store.get("dry_meat", 0.0)) + float(store.get("plants", 0.0)), store.get("wood", 0.0)]
	fear.text = "Страх %d%% · стресс %d%% · тяга к костру %d%%" % [h.emotion.fear * 100, h.emotion.stress * 100, h.emotion.attachment * 100]
	stock.text += "\nОдежда %d%% · шкуры %.1f · хижина %d%%" % [h.clothes * 100, h.inventory.amount_of("hide"), sim.world.hut_condition(sim.land.nearest_hut(h.pos)) * 100]
	stock.text += "\nОрудие %d%% · умения: рыбалка %d%%, силки %d%%, охота %d%%" % [h.tool * 100, h.skill("fish") * 100, h.skill("trap") * 100, h.skill("hunt") * 100]
	var walking := " (идёт)" if h.phase == "seek" else ""
	now.text = "Сейчас: " + ("умер" if h.dead else "думает" if h.phase == "idle" else str(VERBS.get(h.verb, h.verb)) + walking)
	goal.text = "Цель: " + str(GOALS.get(h.goal.type, "нет, живёт как придётся"))
	var steps: Array[String] = []
	for i in h.plan.steps.size():
		var text := str(VERBS.get(h.plan.steps[i], "ест из запаса" if h.plan.steps[i] == "eat_inventory" else h.plan.steps[i]))
		steps.append("[%s]" % text if i == h.plan.step else text)
	plan.text = str({"invented": "Придумал: ", "learned": "Свой рецепт: "}.get(h.plan.origin, "План: ")) + " → ".join(steps)
	plan.visible = not steps.is_empty()
	reason.text = h.why
	history.text = recent(sim, h)

func recent(sim: Simulation, h: Human) -> String:
	var lines: Array[String] = []
	var events := sim.journal.events
	var i := events.size() - 1
	while i >= 0 and i > events.size() - 600 and lines.size() < LOG_LINES:
		var text := describe(events[i]) if events[i].actor in [h.id, -1] else ""
		if not text.is_empty():
			var time := WorldTime.new()
			time.tick = events[i].tick
			lines.push_front("%s — %s" % [time.text().get_slice(", ", 3), text])
		i -= 1
	return "\n".join(lines)

func describe(e: SimEvent) -> String:
	var verb := str(VERBS.get(str(e.data.get("verb", "")), e.data.get("verb", "")))
	match e.type:
		&"goal_set": return "захотел " + str(GOALS.get(str(e.data.goal), e.data.goal))
		&"action_started": return verb
		&"action_interrupted": return "бросил дело: " + verb
		&"recipe_learned": return "научился: " + str(GOALS.get(str(e.data.goal), e.data.goal))
		&"plan_failed": return "не вышло: " + verb
		&"season_started": return "пришла новая пора: " + str(e.data.season)
		&"fire_out": return "костёр погас"
		&"fire_lit": return "костёр снова горит"
		&"death": return "умер: " + str(e.data.cause)
		&"wolf_bites_human": return "укусил волк"
		&"gift": return "выпросил еды"
		&"refused": return "получил отказ"
		&"took": return "взял из чужих запасов"
		&"gave": return "поделился едой"
		&"seen_taking": return "это видели"
	return ""
