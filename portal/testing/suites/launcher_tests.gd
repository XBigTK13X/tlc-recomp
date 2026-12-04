extends RefCounted

const TestSupport = preload("res://testing/suites/test_support.gd")

func run(runner: Node) -> void:
	await _test_no_games_installed(runner)
	await _test_picker_with_fixture(runner)
	await _test_keyboard_launch(runner)
	await _test_mouse_launch(runner)
	await _test_settings_menu(runner)
	TestSupport.clear_scene()

func _test_no_games_installed(runner: Node) -> void:
	Portal.Registry.load_registry(TestSupport.MISSING_REGISTRY_PATH)
	Portal.Scenes.goto(Portal.Scenes.GAME_PICKER)
	var shown = await TestSupport.wait_for_scene(runner, TestSupport.NO_GAMES_SCRIPT)
	runner.assert_true(shown != null, "with no registry the picker hands over to no_games_installed")
	await TestSupport.wait_frames(runner, 2)
	runner.assert_true(shown != null and shown.get_viewport().gui_get_focus_owner() != null, "no_games_installed focuses a button")

func _open_picker(runner: Node) -> Node:
	TestSupport.use_fixture_registry()
	Portal.Settings.set_last_game_id("")
	Portal.Scenes.goto(Portal.Scenes.GAME_PICKER)
	var picker = await TestSupport.wait_for_scene(runner, TestSupport.GAME_PICKER_SCRIPT)
	await TestSupport.wait_frames(runner, 2)
	return picker

func _test_picker_with_fixture(runner: Node) -> void:
	var picker = await _open_picker(runner)
	runner.assert_true(picker != null, "with the fixture registry the picker shows")
	if picker == null:
		return
	runner.assert_true(picker.tiles.size() == 1, "picker shows one tile for the fixture registry")
	var tile = picker.tiles[0]
	runner.assert_true(tile.text == "Fixture Game", "tile title comes from the registry")
	runner.assert_true(tile.icon != null and tile.icon.get_size() == Vector2(64, 48), "tile art comes from the module's launcher_art")
	var art_image = tile.icon.get_image() if tile.icon != null else null
	runner.assert_true(art_image != null and art_image.get_pixel(10, 0).to_rgba32() == Color8(10, 245, 70).to_rgba32(), "launcher art is rendered through the pack palette")
	runner.assert_true(picker.selected_game_id == "fixture", "first game is selected by default")
	runner.assert_true(picker.get_viewport().gui_get_focus_owner() == tile, "tile has keyboard and gamepad focus")
	runner.assert_true(picker.find_child("PlayButton", true, false) != null and picker.find_child("SettingsButton", true, false) != null and picker.find_child("QuitButton", true, false) != null, "picker has Play, Settings and Quit")
	picker.play_selected()
	var host = await TestSupport.wait_for_scene(runner, TestSupport.GAME_HOST_SCRIPT)
	runner.assert_true(host != null and host.game_id == "fixture" and host.module != null, "Play launches the selected game in GameHost")
	runner.assert_true(Portal.Settings.last_game_id() == "fixture", "launching remembers last_game_id")
	if host != null:
		host.exit_game()
	var back_in_picker = await TestSupport.wait_for_scene(runner, TestSupport.GAME_PICKER_SCRIPT)
	runner.assert_true(back_in_picker != null, "leaving the game returns to the picker")

func _test_keyboard_launch(runner: Node) -> void:
	var picker = await _open_picker(runner)
	if picker == null:
		runner.assert_true(false, "picker opens for keyboard launch")
		return
	TestSupport.press_key(runner, KEY_ENTER)
	var host = await TestSupport.wait_for_scene(runner, TestSupport.GAME_HOST_SCRIPT)
	runner.assert_true(host != null, "Enter on the focused tile launches the game")
	if host != null:
		host.exit_game()
		await TestSupport.wait_for_scene(runner, TestSupport.GAME_PICKER_SCRIPT)

func _test_mouse_launch(runner: Node) -> void:
	var picker = await _open_picker(runner)
	if picker == null:
		runner.assert_true(false, "picker opens for mouse launch")
		return
	var play_button = picker.play_button
	var window_position = runner.get_tree().root.get_final_transform() * play_button.get_global_rect().get_center()
	TestSupport.click_window(runner, window_position)
	var host = await TestSupport.wait_for_scene(runner, TestSupport.GAME_HOST_SCRIPT)
	runner.assert_true(host != null, "clicking Play launches the game")
	if host != null:
		host.exit_game()
		await TestSupport.wait_for_scene(runner, TestSupport.GAME_PICKER_SCRIPT)

func _test_settings_menu(runner: Node) -> void:
	Portal.Scenes.goto(Portal.Scenes.SETTINGS_MENU)
	var menu = await TestSupport.wait_for_scene(runner, TestSupport.SETTINGS_MENU_SCRIPT)
	runner.assert_true(menu != null, "settings menu opens")
	if menu == null:
		return
	menu.on_back_requested()
	runner.assert_true(await TestSupport.wait_for_scene(runner, TestSupport.GAME_PICKER_SCRIPT) != null, "back from settings returns to the picker")
