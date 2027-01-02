extends SceneTree
# Полный набор проверок. Каждый SceneTree-тест запускается отдельным процессом,
# чтобы его quit() и код возврата не влияли на следующие наборы.

const SCRIPT_TESTS := [
	"res://tests/component_tests.gd",
	"res://tests/resource_tests.gd",
	"res://tests/goal_tests.gd",
	"res://tests/goap_tests.gd",
	"res://tests/life_tests.gd",
	"res://tests/store_tests.gd",
	"res://tests/order_tests.gd",
	"res://tests/family_tests.gd",
	"res://tests/why_tests.gd",
	"res://tests/butcher_tests.gd",
	"res://tests/agent_view_tests.gd",
	"res://tests/core_tests.gd",
]

func _init() -> void:
	var project_path := ProjectSettings.globalize_path("res://")
	var executable := OS.get_executable_path()
	var failures := 0
	var output: Array = []
	print("=== Основные тесты ===")
	var code := OS.execute(executable, ["--headless", "--path", project_path, "res://tests/tests.tscn"], output, true)
	_print_output(output)
	if code != 0:
		failures += 1
		push_error("Основные тесты завершились с кодом %d" % code)

	for script_path in SCRIPT_TESTS:
		output.clear()
		print("=== %s ===" % script_path)
		code = OS.execute(executable, ["--headless", "--path", project_path, "--script", script_path], output, true)
		_print_output(output)
		if code != 0:
			failures += 1
			push_error("%s завершился с кодом %d" % [script_path, code])

	if failures == 0:
		print("PLEMYA_ALL_TESTS_PASSED")
	else:
		push_error("Наборов с ошибками: %d" % failures)
	quit(1 if failures > 0 else 0)

func _print_output(output: Array) -> void:
	for line in output:
		print(str(line).strip_edges())
