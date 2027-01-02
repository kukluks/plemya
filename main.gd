extends Node
# Точка входа — только склейка: симуляция, видимый мир, люди, панель.
# Сохранение живёт в presentation/game_save.gd, просвет в листве — в leaf_peek.gd.

const TICKS_PER_SECOND := 1.0    # на скорости x1
const MAX_TICKS_PER_FRAME := 32  # чтобы слабый компьютер замедлял время, а не зависал

@export var seed_value := 1      # поменяй в инспекторе, и мир будет другим

var sim: Simulation
var speed := 1.0                 # 0 = пауза, меньше 1 = медленнее обычного
var debt := 0.0                  # какая часть следующего тика уже прошла

var world: WorldView = preload("res://world.tscn").instantiate()   # видимый мир: земля, лес, свет
var actors := ActorsView.new()
var leaf_peek := LeafPeek.new()
var human_panel := HumanPanel.new()

@onready var picture: PixelView = $PixelView
@onready var control: CameraControl = $CameraControl
@onready var panel: SpeedPanel = $UI/SpeedPanel

func _ready() -> void:
	picture.view.add_child(world)
	actors.add_to(picture.view)
	panel.theme = UiTheme.make()
	human_panel.theme = panel.theme
	$UI.add_child(human_panel)
	panel.speed_chosen.connect(set_speed)
	panel.save_pressed.connect(save_game)
	panel.load_pressed.connect(load_game)
	human_panel.person_chosen.connect(look_at_person)
	show_simulation(Simulation.create(seed_value, 2))
	set_speed(1)

# --- Время и картинка ---

func _process(delta: float) -> void:
	debt = minf(debt + delta * TICKS_PER_SECOND * speed, MAX_TICKS_PER_FRAME)
	while debt >= 1.0:
		sim.step()
		debt -= 1.0
	actors.refresh(sim, debt, delta)
	leaf_peek.update(control, actors.people, delta)
	world.refresh(sim.time, debt, speed >= 64, delta)
	var fire_levels: Array[float] = []
	for idx in sim.land.fire_indices:
		fire_levels.append(sim.world.fire_at(idx))
	world.set_fires(fire_levels)
	world.fit_to_zoom(picture.drawn_tall, picture.camera.far)
	panel.show_time(sim.time.text())
	human_panel.refresh(sim, delta)
	actors.mark(human_panel.selected)


# --- Выбор человека: щелчок по нему или стрелки в панели ---

const CLICK_REACH := 24.0     # на сколько пикселей картинки можно промахнуться

func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	var at := picture.picture_point(click.position)
	var best := -1
	var best_d := CLICK_REACH
	for i in actors.people.get_child_count():
		var view: HumanView = actors.people.get_child(i)
		var d := picture.camera.unproject_position(view.global_position + Vector3(0, 0.9, 0)).distance_to(at)
		if view.visible and d < best_d:
			best = i
			best_d = d
	if best >= 0:
		human_panel.choose(best)

func look_at_person(index: int) -> void:
	var pos: Vector2 = sim.world.people[index].pos
	control.goal_focus = pos.clampf(-CameraControl.EDGE, CameraControl.EDGE)

func set_speed(value: float) -> void:
	speed = value
	panel.show_speed(value)

# --- Люди и звери на экране (actors_view.gd) ---

func show_simulation(new_sim: Simulation) -> void:
	sim = new_sim
	debt = 0.0
	actors.rebuild(sim)
	human_panel.choose(0)

# --- Сохранение (файл — в game_save.gd) ---

func save_game() -> void:
	if not GameSave.save(sim):
		panel.show_message("Не удалось сохранить")
		return
	panel.show_message("Сохранено. Отпечаток мира: " + sim.fingerprint())

func load_game() -> void:
	if not GameSave.exists():
		panel.show_message("Сохранения ещё нет")
		return
	var loaded := GameSave.load_sim()
	if loaded == null:
		panel.show_message("Сохранение повреждено или от другой версии")
		return
	show_simulation(loaded)
	set_speed(0)
	panel.show_message("Загружено. Отпечаток мира: " + sim.fingerprint())
