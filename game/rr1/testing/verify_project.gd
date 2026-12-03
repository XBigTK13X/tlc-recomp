extends SceneTree

var _failures: Array[String] = []

func _init():
	call_deferred("_run_checks")

func _assert_true(condition: bool, label: String):
	if not condition:
		_failures.append(label)
		printerr("FAIL: " + label)
	else:
		print("PASS: " + label)

func _run_checks():
	var game_data = root.get_node_or_null("GameData")
	var speech_queue = root.get_node_or_null("SpeechQueue")
	var scenes_singleton = root.get_node_or_null("Scenes")

	_assert_true(game_data != null, "GameData autoload present")
	_assert_true(speech_queue != null, "SpeechQueue autoload present")
	_assert_true(scenes_singleton != null, "Scenes autoload present")

	if game_data != null:
		_assert_true(game_data.cvc_words.size() == 214, "214 CVC words loaded")
		_assert_true(game_data.slot_masks.size() == 3, "3 slot masks loaded")
		_assert_true(game_data.sorter_masks.size() == 3, "3 sorter masks loaded")
		_assert_true(game_data.get_sprite_sources().size() == 6, "6 sprite DLL sources indexed")
		_assert_true(game_data.get_background_texture("RR1_256", 500) != null, "Station Hub background loaded")
		_assert_true(game_data.words_differ_by_one_letter("cat", "bat"), "1-letter diff true for cat/bat")
		_assert_true(not game_data.words_differ_by_one_letter("cat", "dog"), "1-letter diff false for cat/dog")
		_assert_true(game_data.get_word_match_mask("cat", "bat") == 3, "Word match mask cat/bat == 3")
		_assert_true(game_data.get_word_match_mask("cat", "cab") == 6, "Word match mask cat/cab == 6")
		_assert_true(game_data.get_word_match_mask("cat", "cot") == 5, "Word match mask cat/cot == 5")
		_assert_true(not game_data.get_word_audio_clip("cat").is_empty(), "Word audio clip resolves for cat")
		_assert_true(game_data.get_picture_sprite_ids().size() > 0, "Picture sprite IDs indexed")
		_assert_true(game_data.get_audio_stream("RR1_SND:600") != null, "Audio clip RR1_SND:600 loaded")

	var aseq_packed = load("res://scene/component/aseq_sprite.tscn")
	_assert_true(aseq_packed != null, "AseqSprite scene loads")
	if aseq_packed != null:
		var aseq_node = aseq_packed.instantiate()
		root.add_child(aseq_node)
		var loaded_ok = aseq_node.load_sheet("RR1_256", 500)
		_assert_true(loaded_ok and aseq_node.get_cel_count() == 24, "AseqSprite loads RR1_256:500 (24 cels)")
		aseq_node.play_track(0, false)
		_assert_true(int(aseq_node.get_current_event().get("x", 0)) == 393, "ASEQ track_bytes aligned (first x=393)")
		aseq_node.stop()
		var train_loaded = aseq_node.load_sheet("TRAIN256", 3001)
		_assert_true(train_loaded and aseq_node.get_track_count() == 1, "AseqSprite loads composite TRAIN256:3001")
		aseq_node.play_track(0, false)
		aseq_node.stop()
		aseq_node.queue_free()

	var scene_paths = [
		"res://scene/dev/aseq_viewer.tscn",
		"res://scene/game/station_hub.tscn",
		"res://scene/game/sorter_game.tscn",
		"res://scene/game/label_game.tscn",
		"res://scene/game/match_game.tscn",
		"res://scene/game/train_game.tscn"
	]
	for scene_path in scene_paths:
		var packed_scene = load(scene_path)
		_assert_true(packed_scene != null, "Scene loads: " + scene_path)
		if packed_scene != null:
			var instance = packed_scene.instantiate()
			root.add_child(instance)
			instance.queue_free()

	if _failures.is_empty():
		print("ALL CHECKS PASSED")
		quit(0)
	else:
		printerr("FAILED CHECKS: " + str(_failures.size()))
		quit(1)
