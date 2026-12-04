extends Node

signal aseq_tick

const ASSETS_ROOT = "res://assets/"
const SAVE_PATH = "user://save_data.json"

var save_data: Dictionary = {}
var has_visited_station_hub: bool = false
var has_visited_sorter: bool = false
var _first_run: bool = false
var _tick_accumulator: float = 0.0
var _guest_profile: Dictionary = {}

var manifest_data: Dictionary = {}
var gamedata: Dictionary = {}

var cvc_words: Array[String] = []
var slot_masks: Array[String] = []
var sorter_masks: Array[String] = []
var ui_strings: Array[String] = []
var word_picture_groups: Array = []
var _word_picture_by_word: Dictionary = {}

var _backgrounds_by_key: Dictionary = {}
var _backgrounds_by_id: Dictionary = {}
var _sprites_by_key: Dictionary = {}
var _sprites_by_id: Dictionary = {}
var _sprites_by_source: Dictionary = {}
var _sprite_sources: Array[String] = []
var _audio_by_key: Dictionary = {}
var _audio_by_id: Dictionary = {}
var _audio_by_source: Dictionary = {}
var _fonts_by_key: Dictionary = {}
var _fonts_by_id: Dictionary = {}

var _texture_cache: Dictionary = {}
var _sheet_cache: Dictionary = {}
var _audio_cache: Dictionary = {}
var _font_meta_cache: Dictionary = {}
var _palette_cache: Dictionary = {}
var _palette_texture_cache: Dictionary = {}

func _ready():
	load_all_metadata()
	load_save_data()

func _process(delta: float):
	_tick_accumulator += delta
	while _tick_accumulator >= 0.1:
		_tick_accumulator -= 0.1
		aseq_tick.emit()

func load_all_metadata():
	manifest_data = _read_json_file(ASSETS_ROOT + "manifest.json")
	gamedata = _read_json_file(ASSETS_ROOT + "gamedata.json")
	_index_manifest()
	_index_gamedata()

func _read_json_file(resource_path: String) -> Dictionary:
	if not FileAccess.file_exists(resource_path):
		return {}
	var file_handle = FileAccess.open(resource_path, FileAccess.READ)
	if file_handle == null:
		return {}
	var raw_text = file_handle.get_as_text()
	file_handle.close()
	var parsed = JSON.parse_string(raw_text)
	if parsed is Dictionary:
		return parsed
	return {}

func _index_manifest():
	_backgrounds_by_key.clear()
	_backgrounds_by_id.clear()
	_sprites_by_key.clear()
	_sprites_by_id.clear()
	_sprites_by_source.clear()
	_sprite_sources.clear()
	_audio_by_key.clear()
	_audio_by_id.clear()
	_audio_by_source.clear()
	_fonts_by_key.clear()
	_fonts_by_id.clear()

	for bg_entry in manifest_data.get("backgrounds", []):
		var source_name = str(bg_entry.get("source", ""))
		var res_id = int(bg_entry.get("res_id", 0))
		var composite_key = _make_key(source_name, res_id)
		_backgrounds_by_key[composite_key] = bg_entry
		if not _backgrounds_by_id.has(res_id):
			_backgrounds_by_id[res_id] = bg_entry

	for sprite_entry in manifest_data.get("sprites", []):
		var source_name = str(sprite_entry.get("source", ""))
		var res_id = int(sprite_entry.get("res_id", 0))
		var composite_key = _make_key(source_name, res_id)
		_sprites_by_key[composite_key] = sprite_entry
		if not _sprites_by_id.has(res_id):
			_sprites_by_id[res_id] = sprite_entry
		if not _sprites_by_source.has(source_name):
			_sprites_by_source[source_name] = []
			_sprite_sources.append(source_name)
		_sprites_by_source[source_name].append(res_id)

	_sprite_sources.sort()
	for source_name in _sprites_by_source:
		_sprites_by_source[source_name].sort()

	for audio_entry in manifest_data.get("audio", []):
		var source_name = str(audio_entry.get("source", ""))
		var res_id = int(audio_entry.get("res_id", 0))
		var composite_key = _make_key(source_name, res_id)
		_audio_by_key[composite_key] = audio_entry
		if not _audio_by_id.has(res_id):
			_audio_by_id[res_id] = audio_entry
		if not _audio_by_source.has(source_name):
			_audio_by_source[source_name] = []
		_audio_by_source[source_name].append(res_id)

	for font_entry in manifest_data.get("fonts", []):
		var source_name = str(font_entry.get("source", ""))
		var res_id = int(font_entry.get("res_id", 0))
		var composite_key = _make_key(source_name, res_id)
		_fonts_by_key[composite_key] = font_entry
		if not _fonts_by_id.has(res_id):
			_fonts_by_id[res_id] = font_entry

func _index_gamedata():
	cvc_words.clear()
	for word_value in gamedata.get("cvc_words", []):
		cvc_words.append(str(word_value))
	slot_masks.clear()
	for mask_value in gamedata.get("slot_masks", []):
		slot_masks.append(str(mask_value))
	sorter_masks.clear()
	for mask_value in gamedata.get("sorter_masks", []):
		sorter_masks.append(str(mask_value))
	ui_strings.clear()
	for string_value in gamedata.get("ui_strings", []):
		ui_strings.append(str(string_value))
	word_picture_groups = gamedata.get("word_picture_groups", [])
	_word_picture_by_word.clear()
	for group_list in word_picture_groups:
		if group_list is Array:
			for entry in group_list:
				if entry is Dictionary:
					var word_key = str(entry.get("word", "")).to_lower()
					if not word_key.is_empty():
						_word_picture_by_word[word_key] = entry

func _make_key(source_name: String, res_id: int) -> String:
	return source_name + ":" + str(res_id)

func get_sprite_sources() -> Array[String]:
	return _sprite_sources.duplicate()

func get_sprite_ids_for_source(source_name: String) -> Array:
	return _sprites_by_source.get(source_name, []).duplicate()

func get_audio_ids_for_source(source_name: String) -> Array:
	return _audio_by_source.get(source_name, []).duplicate()

func load_texture(relative_path: String) -> Texture2D:
	if relative_path.is_empty():
		return null
	if _texture_cache.has(relative_path):
		return _texture_cache[relative_path]
	var resource_path = ASSETS_ROOT + relative_path
	if ResourceLoader.exists(resource_path):
		var loaded_resource = ResourceLoader.load(resource_path)
		if loaded_resource is Texture2D:
			_texture_cache[relative_path] = loaded_resource
			return loaded_resource
	if FileAccess.file_exists(resource_path):
		var absolute_path = ProjectSettings.globalize_path(resource_path)
		var image = Image.load_from_file(absolute_path)
		if image != null and not image.is_empty():
			var image_texture = ImageTexture.create_from_image(image)
			_texture_cache[relative_path] = image_texture
			return image_texture
	return null

const WINDOWS_STATIC_LOW = [
	Color(0.0, 0.0, 0.0, 1.0),
	Color(128.0 / 255.0, 0.0, 0.0, 1.0),
	Color(0.0, 128.0 / 255.0, 0.0, 1.0),
	Color(128.0 / 255.0, 128.0 / 255.0, 0.0, 1.0),
	Color(0.0, 0.0, 128.0 / 255.0, 1.0),
	Color(128.0 / 255.0, 0.0, 128.0 / 255.0, 1.0),
	Color(0.0, 128.0 / 255.0, 128.0 / 255.0, 1.0),
	Color(192.0 / 255.0, 192.0 / 255.0, 192.0 / 255.0, 1.0),
	Color(192.0 / 255.0, 220.0 / 255.0, 192.0 / 255.0, 1.0),
	Color(166.0 / 255.0, 202.0 / 255.0, 240.0 / 255.0, 1.0)
]

const WINDOWS_STATIC_HIGH = [
	Color(1.0, 251.0 / 255.0, 240.0 / 255.0, 1.0),
	Color(160.0 / 255.0, 160.0 / 255.0, 164.0 / 255.0, 1.0),
	Color(128.0 / 255.0, 128.0 / 255.0, 128.0 / 255.0, 1.0),
	Color(1.0, 0.0, 0.0, 1.0),
	Color(0.0, 1.0, 0.0, 1.0),
	Color(1.0, 1.0, 0.0, 1.0),
	Color(0.0, 0.0, 1.0, 1.0),
	Color(1.0, 0.0, 1.0, 1.0),
	Color(0.0, 1.0, 1.0, 1.0),
	Color(1.0, 1.0, 1.0, 1.0)
]

func get_palette_colors(palette_id: int) -> PackedColorArray:
	if _palette_cache.has(palette_id):
		return _palette_cache[palette_id]
	var pal_path = ASSETS_ROOT + "palettes/palette_" + str(palette_id) + ".json"
	var pal_data = _read_json_file(pal_path)
	var colors := PackedColorArray()
	var raw_colors = pal_data.get("colors", [])
	for color_idx in range(raw_colors.size()):
		var rgb_entry = raw_colors[color_idx]
		if rgb_entry is Array and rgb_entry.size() >= 3:
			colors.append(Color(float(rgb_entry[0]) / 255.0, float(rgb_entry[1]) / 255.0, float(rgb_entry[2]) / 255.0, 1.0))
	while colors.size() < 256:
		colors.append(Color(0.0, 0.0, 0.0, 1.0))
	_palette_cache[palette_id] = colors
	return colors

func get_palette_texture(palette_id: int) -> ImageTexture:
	if _palette_texture_cache.has(palette_id):
		return _palette_texture_cache[palette_id]
	var colors = get_palette_colors(palette_id)
	var pal_image = Image.create(256, 1, false, Image.FORMAT_RGBA8)
	for ii in range(mini(colors.size(), 256)):
		pal_image.set_pixel(ii, 0, colors[ii])
	var pal_tex = ImageTexture.create_from_image(pal_image)
	_palette_texture_cache[palette_id] = pal_tex
	return pal_tex

func get_background_texture(source_name: String, res_id: int) -> Texture2D:
	var entry = _backgrounds_by_key.get(_make_key(source_name, res_id), {})
	if entry.is_empty():
		entry = _backgrounds_by_id.get(res_id, {})
	if entry.is_empty():
		return null
	return load_texture(str(entry.get("file", "")))

func get_sprite_manifest(source_name: String, res_id: int) -> Dictionary:
	var composite_key = _make_key(source_name, res_id)
	if _sheet_cache.has(composite_key):
		return _sheet_cache[composite_key]
	var entry = _sprites_by_key.get(composite_key, {})
	if entry.is_empty():
		entry = _sprites_by_id.get(res_id, {})
	if entry.is_empty():
		return {}
	var manifest_rel_path = str(entry.get("manifest", ""))
	var sheet_data = _read_json_file(ASSETS_ROOT + manifest_rel_path)
	if not sheet_data.is_empty():
		_sheet_cache[composite_key] = sheet_data
	return sheet_data

func get_sprite_cel_textures(source_name: String, res_id: int) -> Array[Texture2D]:
	var textures: Array[Texture2D] = []
	var sheet_data = get_sprite_manifest(source_name, res_id)
	if sheet_data.is_empty():
		return textures
	var entry = _sprites_by_key.get(_make_key(source_name, res_id), {})
	if entry.is_empty():
		entry = _sprites_by_id.get(res_id, {})
	var manifest_rel_path = str(entry.get("manifest", ""))
	var base_dir = manifest_rel_path.get_base_dir()
	var cel_count = int(sheet_data.get("cel_count", 0))
	for cel_index in range(cel_count):
		var cel_filename = "cel_%03d.png" % cel_index
		var cel_rel_path = base_dir + "/" + cel_filename
		var cel_texture = load_texture(cel_rel_path)
		if cel_texture != null:
			textures.append(cel_texture)
	return textures

func get_sprite_cel_index_textures(source_name: String, res_id: int) -> Array[Texture2D]:
	var textures: Array[Texture2D] = []
	var sheet_data = get_sprite_manifest(source_name, res_id)
	if sheet_data.is_empty():
		return textures
	var entry = _sprites_by_key.get(_make_key(source_name, res_id), {})
	if entry.is_empty():
		entry = _sprites_by_id.get(res_id, {})
	var manifest_rel_path = str(entry.get("manifest", ""))
	var base_dir = manifest_rel_path.get_base_dir()
	var cel_count = int(sheet_data.get("cel_count", 0))
	for cel_index in range(cel_count):
		var cel_filename = "cel_%03d_idx.png" % cel_index
		var cel_rel_path = base_dir + "/" + cel_filename
		var cel_texture = load_texture(cel_rel_path)
		if cel_texture != null:
			textures.append(cel_texture)
	return textures

func resolve_audio_relative_path(clip_identifier) -> String:
	if clip_identifier is int:
		var entry = _audio_by_id.get(clip_identifier, {})
		return str(entry.get("file", ""))
	var text_id = str(clip_identifier)
	if _audio_by_key.has(text_id):
		return str(_audio_by_key[text_id].get("file", ""))
	if text_id.is_valid_int():
		var numeric_id = int(text_id)
		var entry = _audio_by_id.get(numeric_id, {})
		return str(entry.get("file", ""))
	return text_id

func get_audio_stream(clip_identifier) -> AudioStream:
	var relative_path = resolve_audio_relative_path(clip_identifier)
	if relative_path.is_empty():
		return null
	if _audio_cache.has(relative_path):
		return _audio_cache[relative_path]
	var resource_path = ASSETS_ROOT + relative_path
	if ResourceLoader.exists(resource_path):
		var loaded_stream = ResourceLoader.load(resource_path)
		if loaded_stream is AudioStream:
			_audio_cache[relative_path] = loaded_stream
			return loaded_stream
	if FileAccess.file_exists(resource_path):
		var absolute_path = ProjectSettings.globalize_path(resource_path)
		var wav_stream = AudioStreamWAV.load_from_file(absolute_path)
		if wav_stream != null:
			_audio_cache[relative_path] = wav_stream
			return wav_stream
	return null

func get_font_meta(source_name: String, res_id: int) -> Dictionary:
	var composite_key = _make_key(source_name, res_id)
	if _font_meta_cache.has(composite_key):
		return _font_meta_cache[composite_key]
	var entry = _fonts_by_key.get(composite_key, {})
	if entry.is_empty():
		entry = _fonts_by_id.get(res_id, {})
	if entry.is_empty():
		return {}
	var meta_rel_path = str(entry.get("meta", ""))
	var font_meta = _read_json_file(ASSETS_ROOT + meta_rel_path)
	if not font_meta.is_empty():
		_font_meta_cache[composite_key] = font_meta
	return font_meta

func letter_matches_slot_mask(letter: String, mask_string: String) -> bool:
	if letter.length() != 1:
		return false
	var lower_letter = letter.to_lower()
	return mask_string.find(lower_letter) != -1

func get_allowed_letters_for_slot(slot_index: int) -> Array[String]:
	var letters: Array[String] = []
	if slot_index < 0 or slot_index >= slot_masks.size():
		return letters
	var mask_string = slot_masks[slot_index]
	for char_index in range(mask_string.length()):
		var char_value = mask_string[char_index]
		if char_value != "_" and char_value != "-":
			letters.append(char_value)
	return letters

func filter_words_by_slot_masks(mask_zero: String, mask_one: String, mask_two: String) -> Array[String]:
	var matched_words: Array[String] = []
	for word_value in cvc_words:
		if word_value.length() != 3:
			continue
		if not mask_zero.is_empty() and not letter_matches_slot_mask(word_value[0], mask_zero):
			continue
		if not mask_one.is_empty() and not letter_matches_slot_mask(word_value[1], mask_one):
			continue
		if not mask_two.is_empty() and not letter_matches_slot_mask(word_value[2], mask_two):
			continue
		matched_words.append(word_value)
	return matched_words

func word_matches_sorter_mask(word_value: String, letter_index: int, mask_string: String) -> bool:
	if word_value.length() != 3 or letter_index < 0 or letter_index > 2:
		return false
	var alphabet_index = word_value.to_lower().unicode_at(letter_index) - "a".unicode_at(0)
	if alphabet_index < 0 or alphabet_index >= mask_string.length():
		return false
	return mask_string[alphabet_index] == "1"

func filter_words_by_sorter_mask(letter_index: int, mask_string: String) -> Array[String]:
	var matched_words: Array[String] = []
	for word_value in cvc_words:
		if word_matches_sorter_mask(word_value, letter_index, mask_string):
			matched_words.append(word_value)
	return matched_words

func words_differ_by_one_letter(word_a: String, word_b: String) -> bool:
	if word_a.length() != 3 or word_b.length() != 3:
		return false
	var difference_count = 0
	for char_index in range(3):
		if word_a[char_index].to_lower() != word_b[char_index].to_lower():
			difference_count += 1
	return difference_count == 1

func get_word_match_mask(word_a: String, word_b: String) -> int:
	if word_a.length() != 3 or word_b.length() != 3:
		return 0
	var lower_a = word_a.to_lower()
	var lower_b = word_b.to_lower()
	var mask_val = 0
	if lower_a[0] == lower_b[0]:
		mask_val += 4
	if lower_a[1] == lower_b[1]:
		mask_val += 2
	if lower_a[2] == lower_b[2]:
		mask_val += 1
	return mask_val

func get_word_audio_clip(word_value: String) -> String:
	var word_index = cvc_words.find(word_value.to_lower())
	if word_index >= 0:
		var clip_key = "RR1_SND:" + str(8001 + word_index)
		if _audio_by_key.has(clip_key):
			return clip_key
	return ""

func has_audio_clip(clip_key: String) -> bool:
	return _audio_by_key.has(clip_key)

func get_letter_phonics_clip(letter: String, variant_index: int = -1) -> String:
	if letter.length() != 1:
		return ""
	var upper_code = letter.to_upper().unicode_at(0)
	if upper_code < 65 or upper_code > 90:
		return ""
	var chosen_variant = variant_index if (variant_index >= 0 and variant_index < 4) else (randi() % 4)
	var res_id = 1500 + (upper_code - 65) * 4 + chosen_variant
	var clip_key = "RR1_SND:" + str(res_id)
	if _audio_by_key.has(clip_key):
		return clip_key
	return ""

func get_word_phonics_sequence(word_value: String) -> Array:
	var sequence: Array = []
	var clean_word = word_value.strip_edges().to_lower()
	for char_idx in range(clean_word.length()):
		var phonics_clip = get_letter_phonics_clip(clean_word[char_idx])
		if not phonics_clip.is_empty():
			sequence.append(phonics_clip)
	var word_clip = get_word_audio_clip(clean_word)
	if not word_clip.is_empty():
		sequence.append(word_clip)
	return sequence

func get_picture_audio_clip(pic_id: int) -> String:
	var clip_key = "RR1_SND:" + str(pic_id)
	if _audio_by_key.has(clip_key):
		return clip_key
	var alt_key = "RR1_SND:" + str(pic_id + 100)
	if _audio_by_key.has(alt_key):
		return alt_key
	return ""

func get_slot_letter_clip(letter: String) -> String:
	var lower_letter = letter.to_lower()
	if lower_letter.length() != 1:
		return ""
	var res_id = lower_letter.unicode_at(0) + 903
	var clip_key = "RR1_SND:" + str(res_id)
	if _audio_by_key.has(clip_key):
		return clip_key
	return ""

func get_word_picture_groups() -> Array:
	return word_picture_groups

func get_word_picture_entry(word: String) -> Dictionary:
	return _word_picture_by_word.get(word.to_lower(), {})

func get_picture_sfx_clip(base_sfx_id: int, offset: int = 0) -> String:
	var clip_key = "RR1_SND:" + str(base_sfx_id + offset)
	if _audio_by_key.has(clip_key):
		return clip_key
	return ""

func get_picture_sprite_ids() -> Array:
	var picture_ids: Array = []
	for sprite_id in get_sprite_ids_for_source("RR1_256"):
		var numeric_id = int(sprite_id)
		if numeric_id >= 7000 and numeric_id <= 7089:
			picture_ids.append(numeric_id)
	return picture_ids

func _default_profile_data() -> Dictionary:
	return {
		"speed_off": false,
		"skill_levels": {
			"sorter": 1,
			"train": 1,
			"match": 1,
			"label": 1
		},
		"completed_rounds": {
			"sorter": 0,
			"train": 0,
			"match": 0,
			"label": 0
		},
		"scores": {
			"sorter": 0,
			"train": 0,
			"match": 0,
			"label": 0
		}
	}

func load_save_data():
	save_data = {
		"active_profile": "",
		"profiles": {},
		"control_panel_seen": false
	}
	if not FileAccess.file_exists(SAVE_PATH):
		_first_run = true
		return
	_first_run = false
	var file_handle = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file_handle == null:
		return
	var parsed = JSON.parse_string(file_handle.get_as_text())
	file_handle.close()
	if parsed is Dictionary and parsed.has("profiles") and parsed["profiles"] is Dictionary:
		save_data = parsed
		if not save_data.has("control_panel_seen"):
			save_data["control_panel_seen"] = false
		var active_name = str(save_data.get("active_profile", ""))
		if save_data["profiles"].is_empty():
			save_data["active_profile"] = ""
		elif not save_data["profiles"].has(active_name):
			save_data["active_profile"] = str(save_data["profiles"].keys()[0])

func write_save_data():
	var file_handle = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file_handle == null:
		return
	file_handle.store_string(JSON.stringify(save_data, "\t"))
	file_handle.close()

func is_first_run() -> bool:
	return _first_run

func get_profile_names() -> Array[String]:
	var names: Array[String] = []
	var profiles_dict: Dictionary = save_data.get("profiles", {})
	for key_name in profiles_dict.keys():
		names.append(str(key_name))
	names.sort()
	return names

func get_active_profile_name() -> String:
	return str(save_data.get("active_profile", ""))

func get_active_profile() -> Dictionary:
	var profiles_dict: Dictionary = save_data.get("profiles", {})
	var active_name = get_active_profile_name()
	if active_name.is_empty():
		if _guest_profile.is_empty():
			_guest_profile = _default_profile_data()
		return _guest_profile
	if not profiles_dict.has(active_name):
		profiles_dict[active_name] = _default_profile_data()
	return profiles_dict[active_name]

func set_active_profile(profile_name: String):
	var trimmed = profile_name.strip_edges()
	if trimmed.is_empty():
		return
	var profiles_dict: Dictionary = save_data.get("profiles", {})
	if not profiles_dict.has(trimmed):
		profiles_dict[trimmed] = _default_profile_data()
	save_data["active_profile"] = trimmed
	write_save_data()

func delete_profile(profile_name: String) -> bool:
	var profiles_dict: Dictionary = save_data.get("profiles", {})
	if not profiles_dict.has(profile_name):
		return false
	profiles_dict.erase(profile_name)
	if get_active_profile_name() == profile_name:
		save_data["active_profile"] = "" if profiles_dict.is_empty() else str(profiles_dict.keys()[0])
	write_save_data()
	return true

func get_skill_level(activity_key: String) -> int:
	var profile = get_active_profile()
	var levels: Dictionary = profile.get("skill_levels", {})
	var max_level = 6 if activity_key == "match" else 4
	return clampi(int(levels.get(activity_key, 1)), 1, max_level)

func set_skill_level(activity_key: String, level: int):
	var profile = get_active_profile()
	if not profile.has("skill_levels"):
		profile["skill_levels"] = {}
	var max_level = 6 if activity_key == "match" else 4
	profile["skill_levels"][activity_key] = clampi(level, 1, max_level)
	write_save_data()

func get_speed_off() -> bool:
	return bool(get_active_profile().get("speed_off", false))

func set_speed_off(enabled: bool):
	var profile = get_active_profile()
	profile["speed_off"] = enabled
	write_save_data()

func is_control_panel_first_open() -> bool:
	return not bool(save_data.get("control_panel_seen", false))

func mark_control_panel_opened():
	save_data["control_panel_seen"] = true
	write_save_data()

func get_completed_rounds(activity_key: String) -> int:
	var profile = get_active_profile()
	var rounds: Dictionary = profile.get("completed_rounds", {})
	return int(rounds.get(activity_key, 0))

func get_activity_score(activity_key: String) -> int:
	var profile = get_active_profile()
	var scores: Dictionary = profile.get("scores", {})
	return int(scores.get(activity_key, 0))

func record_round_completed(activity_key: String, points_earned: int):
	var profile = get_active_profile()
	if not profile.has("completed_rounds"):
		profile["completed_rounds"] = {}
	if not profile.has("scores"):
		profile["scores"] = {}
	profile["completed_rounds"][activity_key] = int(profile["completed_rounds"].get(activity_key, 0)) + 1
	profile["scores"][activity_key] = int(profile["scores"].get(activity_key, 0)) + points_earned
	write_save_data()

func toggle_fullscreen():
	var current_mode = DisplayServer.window_get_mode()
	if current_mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
