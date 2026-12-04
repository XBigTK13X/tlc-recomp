extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const BROWSER_SCRIPT = "res://script/scene/dev/pack_browser.gd"
const MAT_SHEET = Rr1Assets.ENTRANCE_MAT_SWINGS_DOWN
const MAT_PALETTE = Rr1Assets.ENTRANCE_PALETTE
const STEP_COUNT = 5

func run(runner: Node) -> void:
	if not FileAccess.file_exists(EngineTestSupport.RETAIL_PACK_PATH):
		print("SKIP: no retail pack at " + EngineTestSupport.RETAIL_PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	var browser_script = load(BROWSER_SCRIPT)
	var browser = browser_script.init_container()
	browser.set_script(browser_script)
	browser.configure({"pack_path": EngineTestSupport.RETAIL_PACK_PATH})
	runner.add_child(browser)
	runner.assert_true(browser.pack != null and browser.kind == TlcPack.KIND_SHEETS, "the browser opens the pack and lists sheets")
	browser.set_palette(MAT_PALETTE)
	browser.select_key(MAT_SHEET)
	var player = browser.track_player
	for ii in STEP_COUNT:
		browser.handle_shortcut(KEY_RIGHT)
	runner.assert_true(player.ticks_played == STEP_COUNT and not player.actor.drawn_cels.is_empty(), "stepping " + MAT_SHEET + " track 0 draws cels")
	var cels_after_steps = player.actor.drawn_cels.duplicate(true)
	browser.handle_shortcut(KEY_LEFT)
	browser.handle_shortcut(KEY_RIGHT)
	runner.assert_true(player.ticks_played == STEP_COUNT and player.actor.drawn_cels == cels_after_steps, "stepping back and forward replays the same frame")
	runner.assert_true(browser.stage.palette_key == MAT_PALETTE and player.status_text().contains("tick " + str(STEP_COUNT)), "the readout shows the tick with the chosen palette")
	browser.handle_shortcut(KEY_BRACKETRIGHT)
	runner.assert_true(player.track_index == 1 % player.sheet.track_count and player.ticks_played == 0, "the track shortcut switches track and restarts")
	browser.handle_shortcut(KEY_SPACE)
	runner.assert_true(player.playing and not browser.clock.is_paused(), "space plays at the 100 ms clock")
	browser.handle_shortcut(KEY_SPACE)
	browser.show_kind(TlcPack.KIND_SOUNDS)
	browser.step_key(1)
	runner.assert_true(browser.selected_key != "" and browser.sound.current_key() == browser.selected_key, "selecting a sound plays it")
	browser.show_kind(TlcPack.KIND_FONTS)
	browser.step_key(1)
	runner.assert_true(browser.stage.text_layer.get_child_count() == 3, "selecting a font shows left, centered, and underlined previews")
	browser.show_kind(TlcPack.KIND_BACKGROUNDS)
	browser.step_key(1)
	runner.assert_true(browser.stage.background_key == browser.selected_key and browser.stage.palette_key == browser.selected_key and browser.stage.text_layer.get_child_count() == 0, "selecting a background shows it in its own palette")
	browser.show_kind(TlcPack.KIND_PALETTES)
	browser.step_key(1)
	runner.assert_true(browser.stage.background.texture.get_size() == Vector2(512, 384), "selecting a palette shows a 16x16 swatch")
	runner.remove_child(browser)
	browser.free()
	await EngineTestSupport.wait_frames(runner, 5)
	OS.remove_logger(counter)
	runner.assert_true(counter.error_count == 0, "the browser logs no errors (" + str(counter.messages) + ")")
