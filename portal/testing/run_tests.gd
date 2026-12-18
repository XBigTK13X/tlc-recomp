extends Node

const ONLY_PREFIX = "--only="
const ROUTES_PREFIX = "--routes="
const SHARD_PREFIX = "--shard="
const TestSupport = preload("res://testing/suites/test_support.gd")
const PlaceholderTests = preload("res://testing/suites/placeholder_tests.gd")
const PortalServicesTests = preload("res://testing/suites/portal_services_tests.gd")
const GameRegistryTests = preload("res://testing/suites/game_registry_tests.gd")
const LauncherTests = preload("res://testing/suites/launcher_tests.gd")
const GameHostTests = preload("res://testing/suites/game_host_tests.gd")
const GameLifecycleTests = preload("res://testing/suites/game_lifecycle_tests.gd")
const EnginePackTests = preload("res://testing/suites/engine_pack_tests.gd")
const EngineClockTests = preload("res://testing/suites/engine_clock_tests.gd")
const EngineActorTests = preload("res://testing/suites/engine_actor_tests.gd")
const EngineHotspotPointerTests = preload("res://testing/suites/engine_hotspot_pointer_tests.gd")
const RrkCursorTests = preload("res://testing/suites/rrk_cursor_tests.gd")
const EngineNativeSizeTests = preload("res://testing/suites/engine_native_size_tests.gd")
const EnginePersistentCelTests = preload("res://testing/suites/engine_persistent_cel_tests.gd")
const EngineDrawOrderTests = preload("res://testing/suites/engine_draw_order_tests.gd")
const EngineSoundTests = preload("res://testing/suites/engine_sound_tests.gd")
const EngineSoundPoolTests = preload("res://testing/suites/engine_sound_pool_tests.gd")
const EngineMusicTests = preload("res://testing/suites/engine_music_tests.gd")
const EngineTextBlockTests = preload("res://testing/suites/engine_text_block_tests.gd")
const EngineDialogTests = preload("res://testing/suites/engine_dialog_tests.gd")
const EngineTextFieldTests = preload("res://testing/suites/engine_text_field_tests.gd")
const EngineScrollBarTests = preload("res://testing/suites/engine_scroll_bar_tests.gd")
const EngineTextTests = preload("res://testing/suites/engine_text_tests.gd")
const EngineMovieTests = preload("res://testing/suites/engine_movie_tests.gd")
const EngineHotspotTests = preload("res://testing/suites/engine_hotspot_tests.gd")
const EngineScreenTests = preload("res://testing/suites/engine_screen_tests.gd")
const EngineShellTests = preload("res://testing/suites/engine_shell_tests.gd")
const PackBrowserTests = preload("res://testing/suites/pack_browser_tests.gd")
const Rr1AssetsTests = preload("res://testing/suites/rr1_assets_tests.gd")
const Rr2AssetsTests = preload("res://testing/suites/rr2_assets_tests.gd")
const Rr3AssetsTests = preload("res://testing/suites/rr3_assets_tests.gd")
const RrkAssetsTests = preload("res://testing/suites/rrk_assets_tests.gd")
const RrkTextTests = preload("res://testing/suites/rrk_text_tests.gd")
const RrkSessionTests = preload("res://testing/suites/rrk_session_tests.gd")
const RrkAnimationPlayerTests = preload("res://testing/suites/rrk_animation_player_tests.gd")
const RrkModuleTests = preload("res://testing/suites/rrk_module_tests.gd")
const RrkIntroTests = preload("res://testing/suites/rrk_intro_tests.gd")
const RrkSignInTests = preload("res://testing/suites/rrk_sign_in_tests.gd")
const RrkLeavingTests = preload("res://testing/suites/rrk_leaving_tests.gd")
const RrkPracticeTests = preload("res://testing/suites/rrk_practice_tests.gd")
const RrkCampsiteTests = preload("res://testing/suites/rrk_campsite_tests.gd")
const RrkCampLayerTests = preload("res://testing/suites/rrk_camp_layer_tests.gd")
const RrkPopTests = preload("res://testing/suites/rrk_pop_tests.gd")
const RrkProgressTests = preload("res://testing/suites/rrk_progress_tests.gd")
const RrkJukeboxTests = preload("res://testing/suites/rrk_jukebox_tests.gd")
const RrkPath1GatewayRulesTests = preload("res://testing/suites/rrk_path_1_gateway_rules_tests.gd")
const RrkPath1TrailGatewayTests = preload("res://testing/suites/rrk_path_1_trail_gateway_tests.gd")
const RrkPath1EntranceRulesTests = preload("res://testing/suites/rrk_path_1_entrance_rules_tests.gd")
const RrkPath1EntranceTests = preload("res://testing/suites/rrk_path_1_entrance_tests.gd")
const RrkCampClockRulesTests = preload("res://testing/suites/rrk_camp_clock_rules_tests.gd")
const RrkCampClockTests = preload("res://testing/suites/rrk_camp_clock_tests.gd")
const Rr3SessionTests = preload("res://testing/suites/rr3_session_tests.gd")
const Rr3WordsTests = preload("res://testing/suites/rr3_words_tests.gd")
const Rr3ShellTests = preload("res://testing/suites/rr3_shell_tests.gd")
const Rr3SignInTests = preload("res://testing/suites/rr3_sign_in_tests.gd")
const Rr3MainMenuTests = preload("res://testing/suites/rr3_main_menu_tests.gd")
const Rr3OptionsTests = preload("res://testing/suites/rr3_options_tests.gd")
const Rr3ClueHoundsRulesTests = preload("res://testing/suites/rr3_clue_hounds_rules_tests.gd")
const Rr3ClueHoundsTests = preload("res://testing/suites/rr3_clue_hounds_tests.gd")
const Rr3ClueHoundsPartTwoTests = preload("res://testing/suites/rr3_clue_hounds_part_two_tests.gd")
const Rr3WhatsTheScoopRulesTests = preload("res://testing/suites/rr3_whats_the_scoop_rules_tests.gd")
const Rr3WhatsTheScoopTests = preload("res://testing/suites/rr3_whats_the_scoop_tests.gd")
const Rr3WhatsTheScoopPartTwoTests = preload("res://testing/suites/rr3_whats_the_scoop_part_two_tests.gd")
const Rr3EdWordsRulesTests = preload("res://testing/suites/rr3_ed_words_rules_tests.gd")
const Rr3EdWordsTests = preload("res://testing/suites/rr3_ed_words_tests.gd")
const Rr3EdWordsPartTwoTests = preload("res://testing/suites/rr3_ed_words_part_two_tests.gd")
const Rr3PrintingPressRulesTests = preload("res://testing/suites/rr3_printing_press_rules_tests.gd")
const Rr3PrintingPressTests = preload("res://testing/suites/rr3_printing_press_tests.gd")
const Rr3PrintingPressPartTwoTests = preload("res://testing/suites/rr3_printing_press_part_two_tests.gd")
const Rr3SneakPeekRulesTests = preload("res://testing/suites/rr3_sneak_peek_rules_tests.gd")
const Rr3SneakPeekTests = preload("res://testing/suites/rr3_sneak_peek_tests.gd")
const Rr3SneakPeekPartTwoTests = preload("res://testing/suites/rr3_sneak_peek_part_two_tests.gd")
const Rr2SessionTests = preload("res://testing/suites/rr2_session_tests.gd")
const Rr2WordsTests = preload("res://testing/suites/rr2_words_tests.gd")
const Rr2ShellTests = preload("res://testing/suites/rr2_shell_tests.gd")
const Rr2SignInTests = preload("res://testing/suites/rr2_sign_in_tests.gd")
const Rr2MainMenuTests = preload("res://testing/suites/rr2_main_menu_tests.gd")
const Rr2ControlPanelTests = preload("res://testing/suites/rr2_control_panel_tests.gd")
const Rr2WordMineRulesTests = preload("res://testing/suites/rr2_word_mine_rules_tests.gd")
const Rr2WordMineTests = preload("res://testing/suites/rr2_word_mine_tests.gd")
const Rr2WordMineLessonTests = preload("res://testing/suites/rr2_word_mine_lesson_tests.gd")
const Rr2VowelPondRulesTests = preload("res://testing/suites/rr2_vowel_pond_rules_tests.gd")
const Rr2MatchRulesTests = preload("res://testing/suites/rr2_match_rules_tests.gd")
const Rr2MatchTests = preload("res://testing/suites/rr2_match_tests.gd")
const Rr2VowelPondTests = preload("res://testing/suites/rr2_vowel_pond_tests.gd")
const Rr2VowelPondLessonTests = preload("res://testing/suites/rr2_vowel_pond_lesson_tests.gd")
const Rr2DanceRulesTests = preload("res://testing/suites/rr2_dance_rules_tests.gd")
const Rr2DanceTests = preload("res://testing/suites/rr2_dance_tests.gd")
const Rr2DanceSequenceTests = preload("res://testing/suites/rr2_dance_sequence_tests.gd")
const Rr1SessionTests = preload("res://testing/suites/rr1_session_tests.gd")
const Rr1SignInRosterTests = preload("res://testing/suites/rr1_sign_in_roster_tests.gd")
const Rr1ShellTests = preload("res://testing/suites/rr1_shell_tests.gd")
const Rr1SignInTests = preload("res://testing/suites/rr1_sign_in_tests.gd")
const Rr1HubTests = preload("res://testing/suites/rr1_hub_tests.gd")
const Rr1ControlPanelTests = preload("res://testing/suites/rr1_control_panel_tests.gd")
const Rr1MatchRulesTests = preload("res://testing/suites/rr1_match_rules_tests.gd")
const Rr1MatchTests = preload("res://testing/suites/rr1_match_tests.gd")
const Rr1LabelRulesTests = preload("res://testing/suites/rr1_label_rules_tests.gd")
const Rr1LabelTests = preload("res://testing/suites/rr1_label_tests.gd")
const Rr1SortRulesTests = preload("res://testing/suites/rr1_sort_rules_tests.gd")
const Rr1SortTests = preload("res://testing/suites/rr1_sort_tests.gd")
const Rr1TrainRulesTests = preload("res://testing/suites/rr1_train_rules_tests.gd")
const Rr1TrainTests = preload("res://testing/suites/rr1_train_tests.gd")

var _failures = 0

func _ready() -> void:
	call_deferred("_run_all")

func assert_true(condition: bool, label: String) -> void:
	if condition:
		print("PASS: " + label)
	else:
		_failures += 1
		printerr("FAIL: " + label)

func assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	var matches = actual == expected
	assert_true(matches, label if matches else label + " (got " + str(actual) + ", expected " + str(expected) + ")")

func _run_all() -> void:
	Portal.reset()
	var suites = [
		PlaceholderTests.new(),
		PortalServicesTests.new(),
		GameRegistryTests.new(),
		LauncherTests.new(),
		GameHostTests.new(),
		GameLifecycleTests.new(),
		EnginePackTests.new(),
		EngineClockTests.new(),
		EngineActorTests.new(),
		EngineHotspotPointerTests.new(),
		RrkCursorTests.new(),
		EngineNativeSizeTests.new(),
		EnginePersistentCelTests.new(),
		EngineDrawOrderTests.new(),
		EngineSoundTests.new(),
		EngineSoundPoolTests.new(),
		EngineMusicTests.new(),
		EngineTextBlockTests.new(),
		EngineDialogTests.new(),
		EngineTextFieldTests.new(),
		EngineScrollBarTests.new(),
		EngineTextTests.new(),
		EngineHotspotTests.new(),
		EngineMovieTests.new(),
		EngineScreenTests.new(),
		EngineShellTests.new(),
		PackBrowserTests.new(),
		Rr1AssetsTests.new(),
		Rr1SessionTests.new(),
		Rr1SignInRosterTests.new(),
		Rr1ShellTests.new(),
		Rr1SignInTests.new(),
		Rr1HubTests.new(),
		Rr1ControlPanelTests.new(),
		Rr1MatchRulesTests.new(),
		Rr1MatchTests.new(),
		Rr1LabelRulesTests.new(),
		Rr1LabelTests.new(),
		Rr1SortRulesTests.new(),
		Rr1SortTests.new(),
		Rr1TrainRulesTests.new(),
		Rr1TrainTests.new(),
		Rr2AssetsTests.new(),
		Rr3AssetsTests.new(),
		RrkAssetsTests.new(),
		RrkTextTests.new(),
		RrkSessionTests.new(),
		RrkAnimationPlayerTests.new(),
		RrkModuleTests.new(),
		RrkIntroTests.new(),
		RrkSignInTests.new(),
		RrkPracticeTests.new(),
		RrkCampsiteTests.new(),
		RrkCampLayerTests.new(),
		RrkPopTests.new(),
		RrkProgressTests.new(),
		RrkJukeboxTests.new(),
		RrkPath1GatewayRulesTests.new(),
		RrkPath1TrailGatewayTests.new(),
		RrkPath1EntranceRulesTests.new(),
		RrkPath1EntranceTests.new(),
		RrkCampClockRulesTests.new(),
		RrkCampClockTests.new(),
		RrkLeavingTests.new(),
		Rr3SessionTests.new(),
		Rr3WordsTests.new(),
		Rr3ShellTests.new(),
		Rr3SignInTests.new(),
		Rr3MainMenuTests.new(),
		Rr3OptionsTests.new(),
		Rr3WhatsTheScoopRulesTests.new(),
		Rr3WhatsTheScoopTests.new(),
		Rr3WhatsTheScoopPartTwoTests.new(),
		Rr3ClueHoundsRulesTests.new(),
		Rr3ClueHoundsTests.new(),
		Rr3ClueHoundsPartTwoTests.new(),
		Rr3SneakPeekRulesTests.new(),
		Rr3SneakPeekTests.new(),
		Rr3EdWordsTests.new(),
		Rr3EdWordsPartTwoTests.new(),
		Rr3SneakPeekPartTwoTests.new(),
		Rr3EdWordsRulesTests.new(),
		Rr3PrintingPressRulesTests.new(),
		Rr3PrintingPressTests.new(),
		Rr3PrintingPressPartTwoTests.new(),
		Rr2SessionTests.new(),
		Rr2WordsTests.new(),
		Rr2ShellTests.new(),
		Rr2SignInTests.new(),
		Rr2MainMenuTests.new(),
		Rr2ControlPanelTests.new(),
		Rr2WordMineRulesTests.new(),
		Rr2WordMineTests.new(),
		Rr2WordMineLessonTests.new(),
		Rr2VowelPondRulesTests.new(),
		Rr2MatchRulesTests.new(),
		Rr2MatchTests.new(),
		Rr2VowelPondTests.new(),
		Rr2VowelPondLessonTests.new(),
		Rr2DanceRulesTests.new(),
		Rr2DanceTests.new(),
		Rr2DanceSequenceTests.new(),
	]
	var wanted = TestSupport.argument_list(ONLY_PREFIX)
	if wanted.is_empty() and not TestSupport.argument_list(ROUTES_PREFIX).is_empty():
		wanted = PackedStringArray(["game_lifecycle"])
	var shard = TestSupport.argument_value(SHARD_PREFIX).split("/", false)
	for suite_index in suites.size():
		if not shard.is_empty() and suite_index % int(shard[1]) != int(shard[0]):
			continue
		var suite = suites[suite_index]
		var suite_name: String = suite.get_script().resource_path.get_file().get_basename()
		if not wanted.is_empty() and not Array(wanted).any(func(part): return suite_name.contains(part)):
			continue
		var started = Time.get_ticks_msec()
		await suite.run(self)
		print("TIME: %d %s" % [Time.get_ticks_msec() - started, suite_name])
	print("Headless suite finished with " + str(_failures) + " failure(s).")
	get_tree().quit(1 if _failures > 0 else 0)
