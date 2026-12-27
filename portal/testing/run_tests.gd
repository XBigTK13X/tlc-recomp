extends Node

const GAME_PREFIX = "--game="
const SHELL_GROUP = "engine"
const SHARED_GAME_SUITES = ["real_pack_screens_tests"]
const RETAIL_GAME_PREFIXES = ["rr1_", "rr2_", "rr3_", "rrk_", "rrf_", "rrs_"]
const ONLY_PREFIX = "--only="
const ROUTES_PREFIX = "--routes="
const SHARD_PREFIX = "--shard="
const TestSupport = preload("res://testing/suites/test_support.gd")
const PlaceholderTests = preload("res://testing/suites/placeholder_tests.gd")
const RealPackScreensTests = preload("res://testing/suites/real_pack_screens_tests.gd")
const PortalServicesTests = preload("res://testing/suites/portal_services_tests.gd")
const GameRegistryTests = preload("res://testing/suites/game_registry_tests.gd")
const LauncherTests = preload("res://testing/suites/launcher_tests.gd")
const GameHostTests = preload("res://testing/suites/game_host_tests.gd")
const GameLifecycleTests = preload("res://testing/suites/game_lifecycle_tests.gd")
const EnginePackTests = preload("res://testing/suites/engine_pack_tests.gd")
const EngineClockTests = preload("res://testing/suites/engine_clock_tests.gd")
const EngineActorTests = preload("res://testing/suites/engine_actor_tests.gd")
const EngineActorRateTests = preload("res://testing/suites/engine_actor_rate_tests.gd")
const EngineCursorTests = preload("res://testing/suites/engine_cursor_tests.gd")
const EngineIndexedCanvasTests = preload("res://testing/suites/engine_indexed_canvas_tests.gd")
const EngineHotspotPointerTests = preload("res://testing/suites/engine_hotspot_pointer_tests.gd")
const EngineHeldControlsTests = preload("res://testing/suites/engine_held_controls_tests.gd")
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
const EnginePrintTests = preload("res://testing/suites/engine_print_tests.gd")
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
const RrsAssetsTests = preload("res://testing/suites/rrs_assets_tests.gd")
const RrsLipsTests = preload("res://testing/suites/rrs_lips_tests.gd")
const RrsSkillwayRulesTests = preload("res://testing/suites/rrs_skillway_rules_tests.gd")
const RrsSkillwayTests = preload("res://testing/suites/rrs_skillway_tests.gd")
const RrsSkillwayPartTwoTests = preload("res://testing/suites/rrs_skillway_part_two_tests.gd")
const RrsSkillwayMovementTests = preload("res://testing/suites/rrs_skillway_movement_tests.gd")
const RrsMirrorRulesTests = preload("res://testing/suites/rrs_mirror_rules_tests.gd")
const RrsMirrorTests = preload("res://testing/suites/rrs_mirror_tests.gd")
const RrsMirrorPartTwoTests = preload("res://testing/suites/rrs_mirror_part_two_tests.gd")
const RrsMirrorHallTests = preload("res://testing/suites/rrs_mirror_hall_tests.gd")
const RrsScienceRulesTests = preload("res://testing/suites/rrs_science_rules_tests.gd")
const RrsScienceTests = preload("res://testing/suites/rrs_science_tests.gd")
const RrsSciencePartTwoTests = preload("res://testing/suites/rrs_science_part_two_tests.gd")
const RrsRunwayRulesTests = preload("res://testing/suites/rrs_runway_rules_tests.gd")
const RrsRunwayTests = preload("res://testing/suites/rrs_runway_tests.gd")
const RrsRunwayPartTwoTests = preload("res://testing/suites/rrs_runway_part_two_tests.gd")
const RrsJournalRulesTests = preload("res://testing/suites/rrs_journal_rules_tests.gd")
const RrsJournalTests = preload("res://testing/suites/rrs_journal_tests.gd")
const RrsJournalPartTwoTests = preload("res://testing/suites/rrs_journal_part_two_tests.gd")
const RrsEmailRulesTests = preload("res://testing/suites/rrs_email_rules_tests.gd")
const RrsEmailTests = preload("res://testing/suites/rrs_email_tests.gd")
const RrsEmailPartTwoTests = preload("res://testing/suites/rrs_email_part_two_tests.gd")
const RrsModuleTests = preload("res://testing/suites/rrs_module_tests.gd")
const RrsClosingTests = preload("res://testing/suites/rrs_closing_tests.gd")
const RrsOpeningTests = preload("res://testing/suites/rrs_opening_tests.gd")
const RrsSessionTests = preload("res://testing/suites/rrs_session_tests.gd")
const RrsTextLayoutTests = preload("res://testing/suites/rrs_text_layout_tests.gd")
const RrsStoryEditorTests = preload("res://testing/suites/rrs_story_editor_tests.gd")
const RrsSignInTests = preload("res://testing/suites/rrs_sign_in_tests.gd")
const RrsWorldTests = preload("res://testing/suites/rrs_world_tests.gd")
const RrsBezelTests = preload("res://testing/suites/rrs_bezel_tests.gd")
const RrsOptionsTests = preload("res://testing/suites/rrs_options_tests.gd")
const RrsProgressTests = preload("res://testing/suites/rrs_progress_tests.gd")
const RrsLeavingTests = preload("res://testing/suites/rrs_leaving_tests.gd")
const RrsEntrancesTests = preload("res://testing/suites/rrs_entrances_tests.gd")
const RrsLevelEntrancesTests = preload("res://testing/suites/rrs_level_entrances_tests.gd")
const RrsFirstStretchTests = preload("res://testing/suites/rrs_first_stretch_tests.gd")
const RrfAssetsTests = preload("res://testing/suites/rrf_assets_tests.gd")
const RrfOpeningTests = preload("res://testing/suites/rrf_opening_tests.gd")
const RrfCharacterTests = preload("res://testing/suites/rrf_character_tests.gd")
const RrfModuleTests = preload("res://testing/suites/rrf_module_tests.gd")
const RrfSessionTests = preload("res://testing/suites/rrf_session_tests.gd")
const RrfSignInTests = preload("res://testing/suites/rrf_sign_in_tests.gd")
const RrfHubTests = preload("res://testing/suites/rrf_hub_tests.gd")
const RrfPictureSpellingRulesTests = preload("res://testing/suites/rrf_picture_spelling_rules_tests.gd")
const RrfPictureSpellingTests = preload("res://testing/suites/rrf_picture_spelling_tests.gd")
const RrfMissingWordsRulesTests = preload("res://testing/suites/rrf_missing_words_rules_tests.gd")
const RrfWordBlendsRulesTests = preload("res://testing/suites/rrf_word_blends_rules_tests.gd")
const RrfMissingWordsTests = preload("res://testing/suites/rrf_missing_words_tests.gd")
const RrfMissingWordsPartTwoTests = preload("res://testing/suites/rrf_missing_words_part_two_tests.gd")
const RrfWordBlendsTests = preload("res://testing/suites/rrf_word_blends_tests.gd")
const RrfWordBlendsPartTwoTests = preload("res://testing/suites/rrf_word_blends_part_two_tests.gd")
const RrfTreehouseTests = preload("res://testing/suites/rrf_treehouse_tests.gd")
const RrfTreehouseAmbientTests = preload("res://testing/suites/rrf_treehouse_ambient_tests.gd")
const RrfWeekDaysRulesTests = preload("res://testing/suites/rrf_week_days_rules_tests.gd")
const RrfWordProblemsRulesTests = preload("res://testing/suites/rrf_word_problems_rules_tests.gd")
const RrfWordProblemsTests = preload("res://testing/suites/rrf_word_problems_tests.gd")
const RrfWordProblemsPartTwoTests = preload("res://testing/suites/rrf_word_problems_part_two_tests.gd")
const RrfCoinCounterRulesTests = preload("res://testing/suites/rrf_coin_counter_rules_tests.gd")
const RrfCoinCounterTests = preload("res://testing/suites/rrf_coin_counter_tests.gd")
const RrfCoinCounterPartTwoTests = preload("res://testing/suites/rrf_coin_counter_part_two_tests.gd")
const RrfWeekDaysTests = preload("res://testing/suites/rrf_week_days_tests.gd")
const RrfStoreTests = preload("res://testing/suites/rrf_store_tests.gd")
const RrfStoreAmbientTests = preload("res://testing/suites/rrf_store_ambient_tests.gd")
const RrfAnimalMapRulesTests = preload("res://testing/suites/rrf_animal_map_rules_tests.gd")
const RrfAnimalRiddlesRulesTests = preload("res://testing/suites/rrf_animal_riddles_rules_tests.gd")
const RrfBoardMeasureRulesTests = preload("res://testing/suites/rrf_board_measure_rules_tests.gd")
const RrfBoardMeasureTests = preload("res://testing/suites/rrf_board_measure_tests.gd")
const RrfBoardMeasurePartTwoTests = preload("res://testing/suites/rrf_board_measure_part_two_tests.gd")
const RrfAnimalMapTests = preload("res://testing/suites/rrf_animal_map_tests.gd")
const RrfWorkshopTests = preload("res://testing/suites/rrf_workshop_tests.gd")
const RrfStudioTests = preload("res://testing/suites/rrf_studio_tests.gd")
const RrfFeelingsRulesTests = preload("res://testing/suites/rrf_feelings_rules_tests.gd")
const RrfFeelingsTests = preload("res://testing/suites/rrf_feelings_tests.gd")
const RrfFeelingsPartTwoTests = preload("res://testing/suites/rrf_feelings_part_two_tests.gd")
const RrfMissingNotesRulesTests = preload("res://testing/suites/rrf_missing_notes_rules_tests.gd")
const RrfPicturePaintingRulesTests = preload("res://testing/suites/rrf_picture_painting_rules_tests.gd")
const RrfPicturePaintingTests = preload("res://testing/suites/rrf_picture_painting_tests.gd")
const RrfPicturePaintingPartTwoTests = preload("res://testing/suites/rrf_picture_painting_part_two_tests.gd")
const RrfMissingNotesTests = preload("res://testing/suites/rrf_missing_notes_tests.gd")
const RrfMissingNotesPartTwoTests = preload("res://testing/suites/rrf_missing_notes_part_two_tests.gd")
const RrfAnimalRiddlesTests = preload("res://testing/suites/rrf_animal_riddles_tests.gd")
const RrfAnimalRiddlesPartTwoTests = preload("res://testing/suites/rrf_animal_riddles_part_two_tests.gd")
const RrfTravelTests = preload("res://testing/suites/rrf_travel_tests.gd")
const RrfFinaleTests = preload("res://testing/suites/rrf_finale_tests.gd")
const RrfOptionsTests = preload("res://testing/suites/rrf_options_tests.gd")
const RrfLeavingTests = preload("res://testing/suites/rrf_leaving_tests.gd")
const RrfProgressClockTests = preload("res://testing/suites/rrf_progress_clock_tests.gd")
const RrkIntroTests = preload("res://testing/suites/rrk_intro_tests.gd")
const RrkSignInTests = preload("res://testing/suites/rrk_sign_in_tests.gd")
const RrkCountingLakeRulesTests = preload("res://testing/suites/rrk_counting_lake_rules_tests.gd")
const RrkCountingLakeTests = preload("res://testing/suites/rrk_counting_lake_tests.gd")
const RrkCountingLakePartTwoTests = preload("res://testing/suites/rrk_counting_lake_part_two_tests.gd")
const RrkGetYourBearingsRulesTests = preload("res://testing/suites/rrk_get_your_bearings_rules_tests.gd")
const RrkGetYourBearingsTests = preload("res://testing/suites/rrk_get_your_bearings_tests.gd")
const RrkGetYourBearingsPartTwoTests = preload("res://testing/suites/rrk_get_your_bearings_part_two_tests.gd")
const RrkLeavingTests = preload("res://testing/suites/rrk_leaving_tests.gd")
const RrkPracticeTests = preload("res://testing/suites/rrk_practice_tests.gd")
const RrkCampsiteTests = preload("res://testing/suites/rrk_campsite_tests.gd")
const RrkCampLayerTests = preload("res://testing/suites/rrk_camp_layer_tests.gd")
const RrkPopTests = preload("res://testing/suites/rrk_pop_tests.gd")
const RrkProgressTests = preload("res://testing/suites/rrk_progress_tests.gd")
const RrkJukeboxTests = preload("res://testing/suites/rrk_jukebox_tests.gd")
const RrkPath1GatewayRulesTests = preload("res://testing/suites/rrk_path_1_gateway_rules_tests.gd")
const RrkPath2GatewayRulesTests = preload("res://testing/suites/rrk_path_2_gateway_rules_tests.gd")
const RrkPath3GatewayRulesTests = preload("res://testing/suites/rrk_path_3_gateway_rules_tests.gd")
const RrkPath4GatewayRulesTests = preload("res://testing/suites/rrk_path_4_gateway_rules_tests.gd")
const RrkPath5GatewayRulesTests = preload("res://testing/suites/rrk_path_5_gateway_rules_tests.gd")
const RrkPath1TrailGatewayTests = preload("res://testing/suites/rrk_path_1_trail_gateway_tests.gd")
const RrkPath2TrailGatewayTests = preload("res://testing/suites/rrk_path_2_trail_gateway_tests.gd")
const RrkPath3TrailGatewayTests = preload("res://testing/suites/rrk_path_3_trail_gateway_tests.gd")
const RrkPath4TrailGatewayTests = preload("res://testing/suites/rrk_path_4_trail_gateway_tests.gd")
const RrkPath5TrailGatewayTests = preload("res://testing/suites/rrk_path_5_trail_gateway_tests.gd")
const RrkPath1EntranceRulesTests = preload("res://testing/suites/rrk_path_1_entrance_rules_tests.gd")
const RrkPath3EntranceRulesTests = preload("res://testing/suites/rrk_path_3_entrance_rules_tests.gd")
const RrkPath4EntranceRulesTests = preload("res://testing/suites/rrk_path_4_entrance_rules_tests.gd")
const RrkPath5EntranceRulesTests = preload("res://testing/suites/rrk_path_5_entrance_rules_tests.gd")
const RrkPath2EntranceRulesTests = preload("res://testing/suites/rrk_path_2_entrance_rules_tests.gd")
const RrkPath1EntranceTests = preload("res://testing/suites/rrk_path_1_entrance_tests.gd")
const RrkPath3EntranceTests = preload("res://testing/suites/rrk_path_3_entrance_tests.gd")
const RrkPath4EntranceTests = preload("res://testing/suites/rrk_path_4_entrance_tests.gd")
const RrkPath5EntranceTests = preload("res://testing/suites/rrk_path_5_entrance_tests.gd")
const RrkPath2EntranceTests = preload("res://testing/suites/rrk_path_2_entrance_tests.gd")
const RrkActionReactionRulesTests = preload("res://testing/suites/rrk_action_reaction_rules_tests.gd")
const RrkActionReactionTests = preload("res://testing/suites/rrk_action_reaction_tests.gd")
const RrkSeasonsScrapbookRulesTests = preload("res://testing/suites/rrk_seasons_scrapbook_rules_tests.gd")
const RrkSeasonsScrapbookTests = preload("res://testing/suites/rrk_seasons_scrapbook_tests.gd")
const RrkCampLibraryRulesTests = preload("res://testing/suites/rrk_camp_library_rules_tests.gd")
const RrkCampLibraryTests = preload("res://testing/suites/rrk_camp_library_tests.gd")
const RrkCampLibraryShelfTests = preload("res://testing/suites/rrk_camp_library_shelf_tests.gd")
const RrkClosingRulesTests = preload("res://testing/suites/rrk_closing_rules_tests.gd")
const RrkClosingTests = preload("res://testing/suites/rrk_closing_tests.gd")
const RrkPlayfulPaintingRulesTests = preload("res://testing/suites/rrk_playful_painting_rules_tests.gd")
const RrkPlayfulPaintingTests = preload("res://testing/suites/rrk_playful_painting_tests.gd")
const RrkCampClockRulesTests = preload("res://testing/suites/rrk_camp_clock_rules_tests.gd")
const RrkCampClockTests = preload("res://testing/suites/rrk_camp_clock_tests.gd")
const RrkActivityDepthTests = preload("res://testing/suites/rrk_activity_depth_tests.gd")
const RrkNumberLumberRulesTests = preload("res://testing/suites/rrk_number_lumber_rules_tests.gd")
const RrkNumberLumberTests = preload("res://testing/suites/rrk_number_lumber_tests.gd")
const RrkNumberLumberPartTwoTests = preload("res://testing/suites/rrk_number_lumber_part_two_tests.gd")
const RrkDinerLineupRulesTests = preload("res://testing/suites/rrk_diner_lineup_rules_tests.gd")
const RrkDinerLineupTests = preload("res://testing/suites/rrk_diner_lineup_tests.gd")
const RrkDinerLineupPartTwoTests = preload("res://testing/suites/rrk_diner_lineup_part_two_tests.gd")
const RrkCanoeMatchRulesTests = preload("res://testing/suites/rrk_canoe_match_rules_tests.gd")
const RrkCanoeMatchTests = preload("res://testing/suites/rrk_canoe_match_tests.gd")
const RrkCanoeMatchPartTwoTests = preload("res://testing/suites/rrk_canoe_match_part_two_tests.gd")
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
const Rr3RealStoriesTests = preload("res://testing/suites/rr3_real_stories_tests.gd")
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
var _passes = 0

func _ready() -> void:
	call_deferred("_run_all")

func assert_true(condition: bool, label: String) -> void:
	if condition:
		_passes += 1
		return
	_failures += 1
	printerr("FAIL: " + label)

func assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	var matches = actual == expected
	assert_true(matches, label if matches else label + " (got " + str(actual) + ", expected " + str(expected) + ")")

func _run_all() -> void:
	Portal.reset()
	var suites = [
		RealPackScreensTests.new(),
		PlaceholderTests.new(),
		PortalServicesTests.new(),
		GameRegistryTests.new(),
		LauncherTests.new(),
		GameHostTests.new(),
		GameLifecycleTests.new(),
		EnginePackTests.new(),
		EngineClockTests.new(),
		EngineActorTests.new(),
		EngineActorRateTests.new(),
		EngineCursorTests.new(),
		EngineIndexedCanvasTests.new(),
		EngineHotspotPointerTests.new(),
		EngineHeldControlsTests.new(),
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
		EnginePrintTests.new(),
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
		RrsAssetsTests.new(),
		RrsLipsTests.new(),
		RrsSkillwayRulesTests.new(),
		RrsSkillwayTests.new(),
		RrsSkillwayPartTwoTests.new(),
		RrsSkillwayMovementTests.new(),
		RrsMirrorRulesTests.new(),
		RrsMirrorTests.new(),
		RrsMirrorPartTwoTests.new(),
		RrsMirrorHallTests.new(),
		RrsScienceRulesTests.new(),
		RrsScienceTests.new(),
		RrsSciencePartTwoTests.new(),
		RrsRunwayRulesTests.new(),
		RrsRunwayTests.new(),
		RrsRunwayPartTwoTests.new(),
		RrsJournalRulesTests.new(),
		RrsJournalTests.new(),
		RrsJournalPartTwoTests.new(),
		RrsEmailRulesTests.new(),
		RrsEmailTests.new(),
		RrsEmailPartTwoTests.new(),
		RrsModuleTests.new(),
		RrsClosingTests.new(),
		RrsOpeningTests.new(),
		RrsSessionTests.new(),
		RrsTextLayoutTests.new(),
		RrsStoryEditorTests.new(),
		RrsSignInTests.new(),
		RrsWorldTests.new(),
		RrsBezelTests.new(),
		RrsOptionsTests.new(),
		RrsProgressTests.new(),
		RrsLeavingTests.new(),
		RrsEntrancesTests.new(),
		RrsLevelEntrancesTests.new(),
		RrsFirstStretchTests.new(),
		RrfAssetsTests.new(),
		RrfCharacterTests.new(),
		RrfModuleTests.new(),
		RrfOpeningTests.new(),
		RrfSessionTests.new(),
		RrfSignInTests.new(),
		RrfHubTests.new(),
		RrfTravelTests.new(),
		RrfFinaleTests.new(),
		RrfPictureSpellingRulesTests.new(),
		RrfPictureSpellingTests.new(),
		RrfMissingWordsRulesTests.new(),
		RrfWordBlendsRulesTests.new(),
		RrfMissingWordsTests.new(),
		RrfMissingWordsPartTwoTests.new(),
		RrfWordBlendsTests.new(),
		RrfWordBlendsPartTwoTests.new(),
		RrfTreehouseTests.new(),
		RrfTreehouseAmbientTests.new(),
		RrfWordProblemsRulesTests.new(),
		RrfWeekDaysRulesTests.new(),
		RrfCoinCounterRulesTests.new(),
		RrfCoinCounterTests.new(),
		RrfCoinCounterPartTwoTests.new(),
		RrfWeekDaysTests.new(),
		RrfWordProblemsTests.new(),
		RrfWordProblemsPartTwoTests.new(),
		RrfStoreTests.new(),
		RrfStoreAmbientTests.new(),
		RrfWorkshopTests.new(),
		RrfStudioTests.new(),
		RrfAnimalRiddlesRulesTests.new(),
		RrfMissingNotesTests.new(),
		RrfMissingNotesPartTwoTests.new(),
		RrfPicturePaintingTests.new(),
		RrfPicturePaintingPartTwoTests.new(),
		RrfAnimalRiddlesTests.new(),
		RrfAnimalRiddlesPartTwoTests.new(),
		RrfAnimalMapRulesTests.new(),
		RrfBoardMeasureRulesTests.new(),
		RrfBoardMeasureTests.new(),
		RrfBoardMeasurePartTwoTests.new(),
		RrfAnimalMapTests.new(),
		RrfFeelingsRulesTests.new(),
		RrfFeelingsTests.new(),
		RrfFeelingsPartTwoTests.new(),
		RrfMissingNotesRulesTests.new(),
		RrfPicturePaintingRulesTests.new(),
		RrfProgressClockTests.new(),
		RrfOptionsTests.new(),
		RrfLeavingTests.new(),
		RrkIntroTests.new(),
		RrkSignInTests.new(),
		RrkPracticeTests.new(),
		RrkCampsiteTests.new(),
		RrkCampLayerTests.new(),
		RrkPopTests.new(),
		RrkProgressTests.new(),
		RrkJukeboxTests.new(),
		RrkPath1GatewayRulesTests.new(),
		RrkPath2GatewayRulesTests.new(),
		RrkPath3GatewayRulesTests.new(),
		RrkPath4GatewayRulesTests.new(),
		RrkPath5GatewayRulesTests.new(),
		RrkPath1TrailGatewayTests.new(),
		RrkPath2TrailGatewayTests.new(),
		RrkPath3TrailGatewayTests.new(),
		RrkPath4TrailGatewayTests.new(),
		RrkPath5TrailGatewayTests.new(),
		RrkPath1EntranceRulesTests.new(),
		RrkPath2EntranceRulesTests.new(),
		RrkPath3EntranceRulesTests.new(),
		RrkPath4EntranceRulesTests.new(),
		RrkPath5EntranceRulesTests.new(),
		RrkPath1EntranceTests.new(),
		RrkPath2EntranceTests.new(),
		RrkPath3EntranceTests.new(),
		RrkPath4EntranceTests.new(),
		RrkPath5EntranceTests.new(),
		RrkActionReactionRulesTests.new(),
		RrkActionReactionTests.new(),
		RrkSeasonsScrapbookRulesTests.new(),
		RrkSeasonsScrapbookTests.new(),
		RrkPlayfulPaintingRulesTests.new(),
		RrkCampLibraryRulesTests.new(),
		RrkCampLibraryTests.new(),
		RrkCampLibraryShelfTests.new(),
		RrkClosingRulesTests.new(),
		RrkClosingTests.new(),
		RrkPlayfulPaintingTests.new(),
		RrkCampClockRulesTests.new(),
		RrkCampClockTests.new(),
		RrkActivityDepthTests.new(),
		RrkNumberLumberRulesTests.new(),
		RrkNumberLumberTests.new(),
		RrkNumberLumberPartTwoTests.new(),
		RrkDinerLineupRulesTests.new(),
		RrkDinerLineupTests.new(),
		RrkDinerLineupPartTwoTests.new(),
		RrkCanoeMatchRulesTests.new(),
		RrkCanoeMatchTests.new(),
		RrkCanoeMatchPartTwoTests.new(),
		RrkCountingLakeRulesTests.new(),
		RrkCountingLakeTests.new(),
		RrkCountingLakePartTwoTests.new(),
		RrkGetYourBearingsRulesTests.new(),
		RrkGetYourBearingsTests.new(),
		RrkGetYourBearingsPartTwoTests.new(),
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
		Rr3RealStoriesTests.new(),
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
	var selected = _selected(suites)
	var shard = TestSupport.argument_value(SHARD_PREFIX).split("/", false)
	for suite_index in selected.size():
		if not shard.is_empty() and suite_index % int(shard[1]) != int(shard[0]):
			continue
		var suite = selected[suite_index]
		var earlier_passes = _passes
		var started = Time.get_ticks_msec()
		await suite.run(self)
		print("PASSED: %d" % (_passes - earlier_passes))
		print("TIME: %d %s" % [Time.get_ticks_msec() - started, _suite_name(suite)])
	print("Headless suite finished with " + str(_failures) + " failure(s).")
	get_tree().quit(1 if _failures > 0 else 0)

func _suite_name(suite: RefCounted) -> String:
	return suite.get_script().resource_path.get_file().get_basename()

func _selected(suites: Array) -> Array:
	var wanted = Array(TestSupport.argument_list(ONLY_PREFIX))
	if wanted.is_empty() and not TestSupport.argument_list(ROUTES_PREFIX).is_empty():
		wanted = ["game_lifecycle"]
	if not wanted.is_empty():
		return suites.filter(func(suite): return wanted.any(func(part): return _suite_name(suite).contains(part)))
	var game_ids = Array(TestSupport.argument_list(GAME_PREFIX))
	if game_ids.is_empty():
		return suites
	return suites.filter(func(suite): return _belongs_to(_suite_name(suite), game_ids))

func _belongs_to(suite_name: String, game_ids: Array) -> bool:
	if SHARED_GAME_SUITES.has(suite_name):
		return game_ids != [SHELL_GROUP]
	if RETAIL_GAME_PREFIXES.any(func(prefix): return suite_name.begins_with(prefix)):
		return game_ids.any(func(game_id): return suite_name.begins_with(game_id + "_"))
	return game_ids.has(SHELL_GROUP)
