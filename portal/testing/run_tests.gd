extends Node

const PlaceholderTests = preload("res://testing/suites/placeholder_tests.gd")
const PortalServicesTests = preload("res://testing/suites/portal_services_tests.gd")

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
	Portal.reset()
	var suites = [
		PlaceholderTests.new(),
		PortalServicesTests.new(),
	]
	for suite in suites:
		await suite.run(self)
	print("Headless suite finished with " + str(_failures) + " failure(s).")
	get_tree().quit(1 if _failures > 0 else 0)
