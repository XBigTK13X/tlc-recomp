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

func _count_nodes_of_class(root_node: Node, target_class: String) -> int:
	var count = 1 if root_node.is_class(target_class) else 0
	for child in root_node.get_children():
		count += _count_nodes_of_class(child, target_class)
	return count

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
		_assert_true(game_data.get_slot_letter_clip("a") == "RR1_SND:1000", "Slot letter clip 'a' == RR1_SND:1000")
		var wp_groups = game_data.get_word_picture_groups()
		var wp_total = 0
		for group_arr in wp_groups:
			if group_arr is Array:
				wp_total += group_arr.size()
		_assert_true(wp_groups.size() == 9 and wp_total == 70, "9 word-picture groups with 70 entries")
		var pal601 = game_data.get_palette_colors(601)
		_assert_true(pal601[0] == Color(1.0, 1.0, 1.0, 1.0), "Palette 601 index 0 opaque white")
		_assert_true(pal601[255] == Color(0.0, 0.0, 0.0, 1.0), "Palette 601 index 255 opaque black")
		var pal600 = game_data.get_palette_colors(600)
		_assert_true(pal600[2].is_equal_approx(Color(34.0 / 255.0, 0.0, 0.0, 1.0)), "Palette 600 index 2 raw RRGB dark maroon")
		var prev_match_lvl = game_data.get_skill_level("match")
		game_data.set_skill_level("match", 6)
		_assert_true(game_data.get_skill_level("match") == 6, "Match skill level supports 6")
		game_data.set_skill_level("match", prev_match_lvl)

	var nfnt_test = NfntLabel.new()
	root.add_child(nfnt_test)
	nfnt_test.setup("FONT", 50, "CAT")
	_assert_true(nfnt_test.measure_width("CAT") > 0, "NfntLabel measures CAT > 0 for FONT:50")
	for font_id in [500, 501, 502]:
		nfnt_test.setup("RR1_SND", font_id, "CAT")
		_assert_true(nfnt_test.measure_width("CAT") > 0, "NfntLabel measures CAT > 0 for RR1_SND:" + str(font_id))
	nfnt_test.queue_free()

	if speech_queue != null:
		var started_p2 = speech_queue.play_speech("RR1_SND:600", 2)
		var blocked_p1 = speech_queue.play_sfx("RR1_SND:601", 1)
		var yielded_p3 = speech_queue.play_speech("RR1_SND:602", 3)
		_assert_true(started_p2 and not blocked_p1 and yielded_p3, "SpeechQueue priority gating works (p2 blocks p1, yields to p3)")
		speech_queue.stop_audio()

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
		"res://scene/component/popup_overlay.tscn",
		"res://scene/game/title_screen.tscn",
		"res://scene/game/sign_in_screen.tscn",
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
			if scene_path == "res://scene/game/station_hub.tscn":
				_assert_true(_count_nodes_of_class(instance, "HBoxContainer") == 0, "Station Hub has 0 HBoxContainer HUD nodes")
			elif scene_path == "res://scene/game/match_game.tscn":
				_assert_true(_count_nodes_of_class(instance, "HBoxContainer") == 0, "Match has 0 HBoxContainer HUD nodes")
				var all_match_lvls_ok = true
				for lvl_num in range(1, 7):
					instance._set_skill_level(lvl_num)
					if instance._cards.size() != 10:
						all_match_lvls_ok = false
				_assert_true(all_match_lvls_ok, "Match levels 1..6 generate 10 cards")
			elif scene_path == "res://scene/game/label_game.tscn":
				_assert_true(_count_nodes_of_class(instance, "HBoxContainer") == 0 and _count_nodes_of_class(instance, "Button") == 0, "Label has 0 HBoxContainer or Button nodes")
				instance._set_skill_level(1)
				var l1_cans = instance._tile_nodes.size()
				var l1_y_ok = instance._tile_nodes.size() > 0 and is_equal_approx(instance._tile_nodes[0].position.y, 329.0)
				instance._set_skill_level(4)
				var l4_cans = instance._tile_nodes.size()
				_assert_true(l1_cans == 5 and l1_y_ok and l4_cans == 11, "Label spawns 5 cans at y=329 in L1 and 11 in L4")
			elif scene_path == "res://scene/game/sorter_game.tscn":
				_assert_true(_count_nodes_of_class(instance, "HBoxContainer") == 0, "Sorter has 0 HBoxContainer HUD nodes")
				var zero_pos_ok = true
				for child in instance.get_children():
					if child.get("current_source") == "SORT256" and int(child.get("current_res_id")) in [4090, 4110, 4140, 4160, 4070]:
						if child.position != Vector2.ZERO:
							zero_pos_ok = false
				_assert_true(zero_pos_ok, "Sorter embedded-coord actors spawned at Vector2.ZERO")
			elif scene_path == "res://scene/game/train_game.tscn":
				_assert_true(_count_nodes_of_class(instance, "HBoxContainer") == 0, "Train has 0 HBoxContainer HUD nodes")
				_assert_true(instance._train_sprite != null and instance._train_sprite.position == Vector2.ZERO, "Train composite sprite positioned at Vector2.ZERO")
			instance.queue_free()

	if speech_queue != null:
		speech_queue.stop_audio()

	if _failures.is_empty():
		print("ALL CHECKS PASSED")
		quit(0)
	else:
		printerr("FAILED CHECKS: " + str(_failures.size()))
		quit(1)
