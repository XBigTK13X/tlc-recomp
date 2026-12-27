extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const ErrorCounter = preload("res://testing/suites/error_counter.gd")
const StoryPlayer = preload("res://testing/suites/rr3_story_player.gd")
const StorySweep = preload("res://testing/suites/rr3_story_sweep.gd")
const PACK_PATH = "res://retail/rr3.tlczip"
const SAVE_DIRECTORY = "user://test_rr3_real_stories/"
const PROFILE_NAME = "Amy"
const SAMPLE_COUNT = 3
const PRESS_PICK = 4
const HEADLINE_ROWS = [Rr3PressRules.SCOOP_STORY_ROW, Rr3PressRules.CLUE_STORY_ROW, Rr3PressRules.PEEK_STORY_ROW, Rr3PressRules.ED_STORY_ROW]

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	_test_stories(runner)
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var counter = ErrorCounter.new()
	OS.add_logger(counter)
	_test_play_through(runner)
	OS.remove_logger(counter)
	var errors = counter.messages.filter(func(message): return not message.begins_with("FAIL: "))
	runner.assert_true(errors.is_empty(), "playing to a printed newspaper logs no error %s" % [errors.slice(0, SAMPLE_COUNT)])
	ShellTestSupport.clear_directory(SAVE_DIRECTORY.path_join(PROFILE_NAME))
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _start(runner: Node) -> StoryPlayer:
	var player = StoryPlayer.new()
	player.attach(runner, "rr3", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	player.module = Rr3Module.new()
	player.start_module()
	return player

func _test_stories(runner: Node) -> void:
	var player = _start(runner)
	var sweep = StorySweep.new(player.module)
	for activity in Rr3Session.ACTIVITIES:
		var faults = sweep.check(activity)
		runner.assert_true(faults.is_empty(), "every %s story fits, has its answers, sounds, and pictures: %d faults, %s" % [activity, faults.size(), faults.slice(0, SAMPLE_COUNT)])
	sweep.release()
	player.stop()

func _test_play_through(runner: Node) -> void:
	var player = _start(runner)
	player.mistakes = 1
	runner.assert_true(player.play_until(func(): return player.top() is Rr3SignInScreen), "the opening leads to the sign-in screen, not " + player.top_script())
	player.type_text(PROFILE_NAME)
	player.press(KEY_ENTER)
	for ii in Rr3Session.ACTIVITIES.size():
		_play_story(runner, player, ii)
	player.stop()
	player = _start(runner)
	player.play_until(func(): return player.top() is Rr3SignInScreen)
	player.press(KEY_ENTER)
	_open_from_menu(runner, player, PRESS_PICK)
	runner.assert_true(player.play_until(func(): return player.top() is Rr3PressScreen), "four stories open the press after signing in again, not " + player.top_script())
	if player.top() is Rr3PressScreen:
		_print_newspaper(runner, player)
	player.stop()

func _open_from_menu(runner: Node, player: StoryPlayer, pick: int) -> void:
	runner.assert_true(player.play_until(func(): return player.top() is Rr3MainMenuScreen), "the main menu opens before pick %d, not %s" % [pick, player.top_script()])
	player.settle()
	player.click_rect(Rr3Assets.MAIN_MENU_ACTIVITY_RECTS[pick])
	player.play_until(func(): return not player.top() is Rr3MainMenuScreen)

func _play_story(runner: Node, player: StoryPlayer, pick: int) -> void:
	var activity = Rr3Session.ACTIVITIES[pick]
	_open_from_menu(runner, player, pick)
	var earned = player.play_until(func(): return player.module.session.is_finished(PROFILE_NAME, activity) and player.between_stories())
	runner.assert_true(earned, "%s gives a story and starts the next one, not stuck in %s" % [activity, player.top_script()])
	player.press(KEY_ESCAPE)

func _print_newspaper(runner: Node, player: StoryPlayer) -> void:
	var screen = player.top() as Rr3PressScreen
	var opened: Array = []
	screen.open_folder = func(directory): opened.append(directory)
	runner.assert_true(HEADLINE_ROWS.all(func(row): return screen.rules.rows[row].text.strip_edges().length() > 1), "the page has all four stories")
	player.settle()
	player.click_spot(Rr3PressScreen.PRINT_SPOT)
	runner.assert_true(screen.is_previewing(), "the print button shows the page")
	player.click_rect(Rr3Assets.PRESS_PREVIEW_SAVE_RECT)
	var page_path = screen.newspaper_directory().path_join(Rr3PressPrinter.IMAGE_FILE)
	runner.assert_true(opened.size() == 1 and FileAccess.file_exists(page_path), "saving writes the newspaper page")
	DirAccess.remove_absolute(page_path)
