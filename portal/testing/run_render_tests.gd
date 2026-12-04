extends Node

const EngineRenderTests = preload("res://testing/suites/engine_render_tests.gd")

var _failures = 0

func _ready() -> void:
	call_deferred("_run_all")

func assert_true(condition: bool, label: String) -> void:
	if condition:
		print("PASS: " + label)
	else:
		_failures += 1
		printerr("FAIL: " + label)

func _run_all() -> void:
	await EngineRenderTests.new().run(self)
	print("Render suite finished with " + str(_failures) + " failure(s).")
	get_tree().quit(1 if _failures > 0 else 0)
