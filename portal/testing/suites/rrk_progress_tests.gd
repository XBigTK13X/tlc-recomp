extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")

const SAVE_DIRECTORY = "user://test_rrk_progress/"
const PACK_PATH = "res://retail/rrk.tlczip"
const CHANGE_TICKS = 3
const PLAYER_NAME = "Amy"
const SUPPLIES = [0, 3, 6, 9, 12]
const BAR_CELS = [0, 1, 2, 3, 4]
const SITE_POSITIONS = [Vector2i(25, 110), Vector2i(25, 150), Vector2i(25, 190), Vector2i(25, 230), Vector2i(25, 270)]
const BAR_POSITIONS = [Vector2i(230, 114), Vector2i(230, 154), Vector2i(230, 194), Vector2i(230, 234), Vector2i(230, 274)]
const REPORT_SITE = 2
const MODE_AFTER_PROGRESS = 12

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func top():
		return module.flow.top_screen()

	func press_spot(spot_name: String) -> void:
		click(Vector2(top().hotspots.spot_rect(spot_name).get_center()))
		step(3)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_hub(runner)
	_test_report(runner)
	_test_chart_and_back(runner)
	_test_print(runner)
	_test_gating(runner)

func _open(runner: Node) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrk", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = RrkModule.new()
	harness.start_module()
	var session = harness.module.session
	session.create_profile(PLAYER_NAME)
	session.set_active_profile(PLAYER_NAME)
	for ii in SUPPLIES.size():
		session.set_counter(ii + 1, SUPPLIES[ii])
	harness.module.replace_screen("progress", 0)
	harness.step(CHANGE_TICKS)
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _test_hub(runner: Node) -> void:
	var harness = _open(runner)
	var screen: RrkProgressScreen = harness.top()
	var ok = screen is RrkProgressScreen and screen.bar_cels() == BAR_CELS
	for ii in SITE_POSITIONS.size():
		ok = ok and screen.site_buttons[ii].placed_position() == SITE_POSITIONS[ii] and screen.bars[ii].placed_position() == BAR_POSITIONS[ii]
	ok = ok and screen.name_label.text == PLAYER_NAME and not screen.done_button.visible
	runner.assert_true(ok, "the hub shows a button and a bar per site and the player's name")
	_close(harness)

func _test_report(runner: Node) -> void:
	var harness = _open(runner)
	harness.press_spot(RrkProgressScreen.site_spot(REPORT_SITE))
	var screen: RrkProgressScreen = harness.top()
	var pack: TlcPack = harness.host.pack
	var site = harness.module.words().progress_report().sites[REPORT_SITE]
	var expected = pack.text(site.introduction_text).replace("%s", PLAYER_NAME) + "\n\n" + pack.text(site.level_texts[SUPPLIES[REPORT_SITE] / 3]).replace("%s", PLAYER_NAME)
	var ok = screen.view == RrkProgressScreen.VIEW_REPORT and screen.report.text == expected and expected.length() > 20
	ok = ok and screen.module.stage.background_key == RrkAssets.POP_PROGRESS_SKILLS_BACKGROUND and screen.done_button.visible and not screen.site_buttons[0].visible
	runner.assert_true(ok, "a site button opens its report: activity text then stage text with the name")
	harness.press_spot(RrkProgressReport.GO_BACK_SPOT)
	runner.assert_true(screen.view == RrkProgressScreen.VIEW_HUB and screen.report.body == null and screen.site_buttons[0].visible, "the go-back arrow returns to the hub")
	harness.press_spot(RrkProgressScreen.site_spot(0))
	harness.press_spot(RrkProgressScreen.DONE_SPOT)
	runner.assert_true(screen.view == RrkProgressScreen.VIEW_HUB and screen.module.stage.background_key == RrkAssets.POP_PROGRESS_BACKGROUND, "Done returns to the hub and its backdrop")
	_close(harness)

func _test_chart_and_back(runner: Node) -> void:
	var harness = _open(runner)
	var screen: RrkProgressScreen = harness.top()
	harness.press_spot(RrkProgressScreen.CHART_SPOT)
	var ok = screen.view == RrkProgressScreen.VIEW_CHART and screen.module.stage.background_key == RrkAssets.POP_PROGRESS_CHART_BACKGROUND
	harness.press_spot(RrkProgressScreen.DONE_SPOT)
	ok = ok and screen.view == RrkProgressScreen.VIEW_HUB
	runner.assert_true(ok, "the chart page opens and Done returns to the hub")
	harness.press_spot(RrkProgressScreen.BACK_SPOT)
	var campsite = harness.top()
	runner.assert_true(campsite is RrkCampsiteScreen and campsite.mode == MODE_AFTER_PROGRESS, "the back button goes to the campsite in mode 12")
	_close(harness)
	var escaped = _open(runner)
	escaped.press(KEY_ESCAPE)
	escaped.step(CHANGE_TICKS)
	runner.assert_true(escaped.top() is RrkCampsiteScreen, "Escape on the hub goes to the campsite")
	_close(escaped)

func _print_directory(harness: Harness) -> String:
	return TlcPageExport.directory_for(harness.host.save_directory, RrkAssets.PRINT_DIRECTORY, PLAYER_NAME)

func _test_print(runner: Node) -> void:
	var harness = _open(runner)
	var screen: RrkProgressScreen = harness.top()
	var directory = _print_directory(harness)
	harness.press_spot(RrkProgressScreen.PRINT_SPOT)
	var previewing = screen.print_job.is_open() and screen.print_job.page.get_size() == RrkPrintPage.page_size(RrkAssets.PRINT_HUB_RECT)
	harness.press_spot(RrkPrintPreview.CANCEL_SPOT)
	runner.assert_true(previewing and not screen.print_job.is_open() and not FileAccess.file_exists(directory.path_join(RrkAssets.PRINT_IMAGE_FILES["hub"])), "Print previews the hub page and Cancel writes nothing")
	harness.press_spot(RrkProgressScreen.PRINT_SPOT)
	harness.press_spot(RrkPrintPreview.SAVE_SPOT)
	var saved = FileAccess.file_exists(directory.path_join(RrkAssets.PRINT_IMAGE_FILES["hub"]))
	var page = Image.load_from_file(directory.path_join(RrkAssets.PRINT_IMAGE_FILES["hub"])) if saved else null
	var colored = page != null and page.get_size() == RrkPrintPage.page_size(RrkAssets.PRINT_HUB_RECT) and page.get_pixel(0, 0) == Color.WHITE and page.get_pixel(320, 240) != Color.WHITE
	harness.press_spot(RrkPrintPreview.BLOCK_SPOT)
	runner.assert_true(saved and colored and not screen.print_job.is_open(), "Save writes the hub page and a click closes the message")
	harness.press_spot(RrkProgressScreen.site_spot(1))
	harness.press_spot(RrkProgressScreen.PRINT_SPOT) if screen.hotspots.has_spot(RrkProgressScreen.PRINT_SPOT) and screen.hotspots.is_enabled(RrkProgressScreen.PRINT_SPOT) else null
	runner.assert_true(not screen.print_job.is_open(), "the report page has no hub print button")
	screen.begin_print()
	harness.step(2)
	harness.press(KEY_ENTER)
	harness.step(2)
	var report_files = FileAccess.file_exists(directory.path_join(RrkAssets.PRINT_IMAGE_FILES["report"])) and FileAccess.file_exists(directory.path_join(RrkAssets.PRINT_TEXT_FILES["report"]))
	var text = FileAccess.get_file_as_string(directory.path_join(RrkAssets.PRINT_TEXT_FILES["report"]))
	runner.assert_true(report_files and text.contains("\r\n") and text.contains(PLAYER_NAME), "Enter saves the report page image and its text file")
	_close(harness)

func _test_gating(runner: Node) -> void:
	var harness = _open(runner)
	var session = harness.module.session
	session.set_printing_enabled(false)
	var gated = true
	for kind in ["scrapbook", "painting", "library"]:
		gated = gated and not RrkPopRules.print_button_shown(session, kind)
	var open_kinds = true
	for kind in ["hub", "report", "certificate"]:
		open_kinds = open_kinds and RrkPopRules.print_button_shown(session, kind)
	var hub_button = harness.top().small_buttons["print"].visible
	session.set_printing_enabled(true)
	var restored = RrkPopRules.print_button_shown(session, "library")
	runner.assert_true(gated and open_kinds and hub_button and restored, "Printing off hides the Scrapbook, Painting, and Library buttons and not the hub, report, or certificate")
	_close(harness)
