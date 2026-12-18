extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const PACK_PATH = "res://retail/rr3.tlczip"
const SAVE_DIRECTORY = "user://test_rr3_printing_press/"
const PROFILE_NAME = "Amy"
const ED_STORY = "Zib blorp the quandle. Fip zan morple."
const STEP_LIMIT = 800

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: Rr3Module

	func screen() -> Rr3PressScreen:
		return module.flow.base_screen() as Rr3PressScreen

	func settle() -> void:
		step_until(func(): return not module.has_pending_change() and not module.dissolve.is_running(), STEP_LIMIT)

	func click_rect(rect: Rect2i) -> void:
		click(Vector2(rect.get_center()))

	func dialog() -> TlcFormDialog:
		return module.flow.top_screen() as TlcFormDialog

	func answer(button_name: String) -> void:
		var spot = dialog().button_spot(button_name)
		click_rect(dialog().hotspots.spot_rect(spot))
		settle()

	func dialog_text() -> String:
		return "".join(dialog().message_runs.map(func(run): return run.text))

	func pointer_move(point: Vector2) -> void:
		var event = InputEventMouseMotion.new()
		event.position = point
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		module.flow.handle_input(event)

	func pointer_release(point: Vector2) -> void:
		module.flow.handle_input(ShellTestSupport.EngineTestSupport.mouse_press(point, MOUSE_BUTTON_LEFT, false))

	func _module() -> TlcShellModule:
		return module

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_entry_and_layout(runner)
	_test_scrolling(runner)
	_test_leave_question(runner)
	_test_options(runner)
	await runner.get_tree().process_frame
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "the Printing Press logs no errors " + str(errors))

func _start(runner: Node) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var session = Rr3Session.load_from(SAVE_DIRECTORY)
	session.create_profile(PROFILE_NAME)
	session.set_active_profile(PROFILE_NAME)
	session.save()
	var harness = Harness.new()
	harness.attach(runner, "rr3", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.module = Rr3Module.new()
	harness.start_module()
	_earn_stories(harness)
	harness.module.show_main_menu()
	harness.settle()
	harness.press(KEY_5)
	harness.step_until(func(): return harness.module.flow.base_screen() is Rr3PressMovie, STEP_LIMIT)
	harness.settle()
	harness.press(KEY_ENTER)
	harness.step_until(func(): return harness.screen() != null, STEP_LIMIT)
	harness.settle()
	return harness

func _earn_stories(harness: Harness) -> void:
	var module = harness.module
	var session = module.session
	var scoop_stories = module.words().scoop_stories(0)
	var texts: Dictionary = JSON.parse_string(harness.pack.read_entry(Rr3Module.TEXTS_ENTRY).get_string_from_utf8())
	var records_key = texts.keys().filter(func(key): return texts[key].has("records"))[0]
	var saved = [
		{"text_id": int(scoop_stories[0].text_id)},
		{"text_id": int(module.words().scoop_stories(1)[0].text_id)},
		{"text_id": records_key.get_slice(":", 1).to_int()},
		{"text": ED_STORY},
	]
	for ii in Rr3Session.ACTIVITIES.size():
		session.set_story(PROFILE_NAME, Rr3Session.ACTIVITIES[ii], saved[ii])
		session.set_finished(PROFILE_NAME, Rr3Session.ACTIVITIES[ii], true)
	session.save()

func _board_children(screen: Rr3PressScreen, type: Variant) -> Array:
	return screen.board.get_children().filter(func(child): return is_instance_of(child, type))

func _headline_y(screen: Rr3PressScreen) -> int:
	var found = screen.page_view.placements.filter(func(entry): return entry.row == Rr3PressRules.SCOOP_HEADLINE_ROW)
	return found[0].point.y if found.size() == 1 else -1

func _test_entry_and_layout(runner: Node) -> void:
	var harness = _start(runner)
	var screen = harness.screen()
	runner.assert_true(screen != null and screen.stage.palette_key == Rr3Assets.PRESS_PALETTE, "key 5 with four stories enters the press with palette 210")
	var saved = Rr3Session.load_from(SAVE_DIRECTORY)
	runner.assert_true(Rr3Session.ACTIVITIES.all(func(activity): return not harness.module.session.is_finished(PROFILE_NAME, activity) and not saved.is_finished(PROFILE_NAME, activity)), "the four finished flags are cleared and saved")
	var rects = _board_children(screen, TlcInkRect)
	runner.assert_true(rects.any(func(rect): return rect.rect == Rr3Assets.PRESS_PAGE_RECT and rect.ink == Rr3Assets.PRESS_PAPER_INK and rect.filled), "the page is filled in colour 15")
	runner.assert_true(rects[0].rect == Rr3Assets.PRESS_SCREEN_RECT and rects[0].ink == Rr3Assets.PRESS_SCREEN_INK, "the screen fill is drawn first")
	var cels = _board_children(screen, Rr3CelSprite)
	runner.assert_true(cels.any(func(sprite): return sprite.cel == Rr3Assets.PRESS_PRINT_CEL and Vector2i(sprite.position) == Vector2i(398, 132)), "the print button is at (398,132)")
	runner.assert_true(cels.any(func(sprite): return sprite.cel == Rr3Assets.PRESS_EXIT_CEL and Vector2i(sprite.position) == Vector2i(398, 288)), "the exit button is at (398,288)")
	runner.assert_true(screen.scroll_bar.rect.position == Vector2i(349, 10) and screen.scroll_bar.maximum == Rr3PressRules.LAST_TOP_ROW, "the scroll bar is at (349,10) with last row 72")
	var placements = screen.page_view.placements
	runner.assert_true(placements[0].row == Rr3PressRules.BYLINE_ROW and placements[0].kind == Rr3PressRow.Kind.TEXT and placements[0].point == Vector2i(5, 10), "the byline is the first line at y 10")
	runner.assert_true(screen.rules.rows[Rr3PressRules.BYLINE_ROW].text.contains(PROFILE_NAME), "the byline names the player")
	var headline = placements.filter(func(entry): return entry.row == Rr3PressRules.SCOOP_HEADLINE_ROW)
	var width = screen.page_view.picture_size(Rr3PressRules.Picture.SCOOP_HEADLINE).x
	runner.assert_true(headline.size() == 1 and headline[0].point == Vector2i(5 + (Rr3PressRules.PAGE_WIDTH - width) / 2, 10 + 2 * Rr3PressRules.ROW_HEIGHT), "the Scoop headline is centered on row 10's line")
	runner.assert_true(screen.page_view.get_child_count() > 0 and screen.page_view.placements.size() <= Rr3PressRules.VIEW_ROWS, "at most 18 lines are drawn")
	var ed_rows = range(Rr3PressRules.ED_STORY_ROW, Rr3PressRules.END_STRIP_ROW).filter(func(row): return screen.rules.rows[row].kind == Rr3PressRow.Kind.TEXT)
	runner.assert_true(ed_rows.size() > 0 and screen.rules.rows[ed_rows[0]].text.begins_with("Zib"), "the Ed Words story fills its slot")
	runner.assert_true(screen.rules.rows[Rr3PressRules.PEEK_STORY_ROW].kind == Rr3PressRow.Kind.TEXT, "the Sneak Peek story resolves through its text id")
	harness.stop()

func _test_scrolling(runner: Node) -> void:
	var harness = _start(runner)
	var screen = harness.screen()
	harness.sounds.clear()
	harness.press(KEY_DOWN)
	runner.assert_true(screen.rules.top_row == 1 and screen.scroll_bar.value == 1, "Down moves one row and the bar follows")
	runner.assert_true(_headline_y(screen) == 10 + Rr3PressRules.ROW_HEIGHT, "the view redraws from the new top row")
	harness.press(KEY_UP)
	harness.press(KEY_UP)
	runner.assert_true(screen.rules.top_row == 0 and screen.scroll_bar.value == 0, "Up clamps at 0")
	harness.press(KEY_PAGEDOWN)
	runner.assert_true(screen.rules.top_row == 18 and screen.scroll_bar.value == 18, "Page Down moves 18 rows")
	for ii in 4:
		harness.press(KEY_PAGEDOWN)
	runner.assert_true(screen.rules.top_row == 72, "Page Down clamps at 72")
	harness.press(KEY_PAGEUP)
	runner.assert_true(screen.rules.top_row == 54 and screen.scroll_bar.value == 54, "Page Up moves 18 rows back")
	harness.press(KEY_HOME)
	harness.press(KEY_SPACE)
	harness.press(KEY_F1)
	runner.assert_true(screen.rules.top_row == 54 and harness.module.flow.overlays().is_empty(), "other keys do nothing")
	screen.scroll_to(0)
	var thumb = Vector2(screen.scroll_bar.thumb_rect().get_center())
	harness.click(thumb)
	var bottom = Vector2(thumb.x, Rr3Assets.PRESS_SCROLL_RECT.end.y - 1)
	harness.pointer_move(bottom)
	harness.pointer_release(bottom)
	var lines = screen.rules.visible_lines()
	runner.assert_true(screen.rules.top_row == 72 and screen.scroll_bar.value == 72, "dragging the thumb to the bottom reaches row 72")
	runner.assert_true(lines.size() == 14 and screen.rules.top_row + lines.size() - 1 == 85, "the last visible index is 85")
	harness.step(5)
	runner.assert_true(harness.sounds.is_empty(), "the board requests no sound " + str(harness.sounds))
	harness.stop()

func _test_leave_question(runner: Node) -> void:
	var harness = _start(runner)
	var screen = harness.screen()
	var title = harness.module.ui_text(Rr3Assets.UI_LEAVE_PRESS + Rr3Assets.UI_TITLE_SUFFIX)
	harness.press(KEY_PAGEDOWN)
	harness.press(KEY_ESCAPE)
	runner.assert_true(harness.dialog() != null and harness.dialog_text().contains(title), "Escape asks the Leaving the Printing Press question")
	harness.press(KEY_ESCAPE)
	harness.settle()
	runner.assert_true(harness.module.flow.overlays().is_empty() and harness.screen() == screen and screen.rules.top_row == 18, "Escape on the question answers No and keeps the top row")
	harness.click_rect(Rr3Assets.PRESS_EXIT_RECT)
	runner.assert_true(harness.dialog() != null and harness.dialog_text().contains(title), "the exit button asks the same question")
	harness.answer(Rr3QuestionDialog.NO)
	runner.assert_true(harness.module.flow.overlays().is_empty() and harness.screen() == screen, "No stays on the board")
	runner.assert_true(harness.module.handle_back(), "Android back is taken by the press")
	runner.assert_true(harness.dialog() != null and harness.dialog_text().contains(title), "Android back asks the same question")
	harness.answer(Rr3QuestionDialog.YES)
	runner.assert_true(harness.module.flow.base_screen() is Rr3MainMenuScreen, "Yes goes to the main menu")
	harness.press(KEY_5)
	harness.step_until(func(): return not harness.module.flow.overlays().is_empty(), STEP_LIMIT)
	runner.assert_true(harness.module.flow.top_screen() is Rr3PressNotReadyScreen, "the press is not ready again after leaving")
	harness.stop()

func _test_options(runner: Node) -> void:
	var harness = _start(runner)
	var title = harness.module.ui_text(Rr3Assets.UI_LEAVE_PRESS + Rr3Assets.UI_TITLE_SUFFIX)
	harness.click_rect(Rr3Assets.PRESS_OPTIONS_BUTTON_RECT)
	var options = harness.module.flow.top_screen() as Rr3OptionsScreen
	runner.assert_true(options != null and options.commands() == Rr3OptionsRules.commands_for(Rr3MainMenuRules.PRINTING_PRESS), "the options overlay lists the Press commands")
	for command in [Rr3OptionsRules.RETURN_TO_MENU, Rr3OptionsRules.NEW_PLAYER, Rr3OptionsRules.SAVE_EXIT]:
		if not harness.module.flow.top_screen() is Rr3OptionsScreen:
			harness.click_rect(Rr3Assets.PRESS_OPTIONS_BUTTON_RECT)
		harness.click_rect(harness.module.flow.top_screen().hotspots.spot_rect(command))
		harness.step_until(func(): return harness.dialog() != null, STEP_LIMIT)
		runner.assert_true(harness.dialog() != null and harness.dialog_text().contains(title), command + " asks the leave question")
		harness.answer(Rr3QuestionDialog.NO)
		runner.assert_true(harness.screen() != null and harness.module.flow.overlays().is_empty(), command + " No stays on the board")
	harness.stop()
