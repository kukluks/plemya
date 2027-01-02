class_name ActorsView extends RefCounted
# Фигурки людей и зверей: создаёт, обновляет и убирает их вслед за симуляцией.

const HUMAN_VIEW := preload("res://presentation/human_view.tscn")

var people := Node3D.new()
var animals := Node3D.new()
var _animals_by_id := {}
var _ring := MeshInstance3D.new()   # кольцо под выбранным человеком

func add_to(parent: Node) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.55
	torus.outer_radius = 0.72
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(1.0, 0.85, 0.3)
	torus.material = paint
	_ring.mesh = torus
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(_ring)
	parent.add_child(people)
	parent.add_child(animals)

# Новая симуляция (старт или загрузка): все фигурки заново.
func rebuild(sim: Simulation) -> void:
	for view in people.get_children():
		view.free()
	for human in sim.world.people:
		var view: HumanView = HUMAN_VIEW.instantiate()
		view.human = human
		people.add_child(view)
	for view in animals.get_children():
		view.free()
	_animals_by_id.clear()
	_sync_animals(sim)

func refresh(sim: Simulation, blend: float, delta: float) -> void:
	for view: HumanView in people.get_children():
		view.refresh(sim.land, blend, delta)
	_sync_animals(sim)
	for view: AnimalView in animals.get_children():
		view.refresh(sim.land, blend, delta)

func mark(index: int) -> void:
	_ring.visible = index < people.get_child_count() and (people.get_child(index) as HumanView).visible
	if _ring.visible:
		_ring.position = (people.get_child(index) as HumanView).position + Vector3(0, 0.08, 0)

# Животные рождаются и пропадают прямо в игре: показ догоняет список мира.
func _sync_animals(sim: Simulation) -> void:
	for animal in sim.world.animals:
		if not _animals_by_id.has(animal.id):
			var view := AnimalView.new()
			view.animal = animal
			animals.add_child(view)
			_animals_by_id[animal.id] = view
	for animal_id in _animals_by_id.keys():
		var view: AnimalView = _animals_by_id[animal_id]
		if view.animal.removed:
			_animals_by_id.erase(animal_id)
			view.queue_free()
