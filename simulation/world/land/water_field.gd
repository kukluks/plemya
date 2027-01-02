extends RefCounted
# Для каждой клетки карты: сколько шагов до водопоя в обход преград.
# Считается один раз на карту; зверю остаётся идти туда, где число меньше.
const MapGrid = preload("res://simulation/world/land/map_grid.gd")
const SIDES := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var steps := PackedInt32Array()   # -1 = воды отсюда не достичь

func build(grid: MapGrid, is_bank: Callable) -> void:
	var width := MapGrid.CELLS
	steps.resize(width * width)
	steps.fill(-1)
	var queue := PackedInt32Array()
	queue.resize(width * width)
	var tail := 0
	var blocked := grid.blocked
	for idx in width * width:
		if blocked[idx] == 0 and is_bank.call(idx):
			steps[idx] = 0
			queue[tail] = idx
			tail += 1
	var head := 0
	while head < tail:
		var idx := queue[head]
		head += 1
		var x := idx % width
		for next: int in [idx - width, idx + width, idx - 1 if x > 0 else -1, idx + 1 if x < width - 1 else -1]:
			if next >= 0 and next < width * width and steps[next] < 0 and blocked[next] == 0:
				steps[next] = steps[idx] + 1
				queue[tail] = next
				tail += 1

# Середина соседней клетки, что ближе к воде. Сам pos — если уже на берегу или пути нет.
func next_point(grid: MapGrid, pos: Vector2) -> Vector2:
	var cell := grid.cell_of(pos)
	var best := cell
	var best_steps := steps[grid.cell_index(cell)]
	if best_steps <= 0:
		return pos
	for side: Vector2i in SIDES:
		var next := cell + side
		if next.x < 0 or next.y < 0 or next.x >= MapGrid.CELLS or next.y >= MapGrid.CELLS:
			continue
		var value := steps[grid.cell_index(next)]
		if value >= 0 and value < best_steps:
			best = next
			best_steps = value
	return grid.cell_center(best)

func steps_at(grid: MapGrid, pos: Vector2) -> int:
	return steps[grid.cell_index(grid.cell_of(pos))]
