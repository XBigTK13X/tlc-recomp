extends RefCounted

const EngineTestSupport = preload("res://testing/suites/engine_test_support.gd")
const OPEN_TIME_LIMIT_MSEC = 200
const UNPREFIXED_PACK_PATH = "user://engine_pack_unprefixed.tlczip"

func run(runner: Node) -> void:
	_test_padded_riff(runner)
	_test_unprefixed_keys(runner)
	_test_vorbis_sounds(runner)
	if not FileAccess.file_exists(EngineTestSupport.RETAIL_PACK_PATH):
		print("SKIP: TlcPack retail suite, no pack at " + EngineTestSupport.RETAIL_PACK_PATH)
		return
	var started_usec = Time.get_ticks_usec()
	var pack = TlcPack.open_path(EngineTestSupport.RETAIL_PACK_PATH)
	var open_msec = (Time.get_ticks_usec() - started_usec) / 1000.0
	runner.assert_true(pack != null and pack.is_open(), "retail pack opens")
	if pack == null:
		return
	runner.assert_true(open_msec < OPEN_TIME_LIMIT_MSEC, "retail pack opens in under 200 ms (" + str(snappedf(open_msec, 0.1)) + " ms)")
	var counts = pack.manifest().counts
	_test_palettes(runner, pack, int(counts.palettes))
	_test_backgrounds(runner, pack, int(counts.backgrounds))
	_test_sheets(runner, pack, int(counts.sheets))
	_test_sounds(runner, pack, int(counts.sounds))
	_test_fonts(runner, pack, int(counts.fonts))
	_test_tables(runner, pack)
	_test_cache_and_close(runner, pack)

func _test_unprefixed_keys(runner: Node) -> void:
	var writer = ZIPPacker.new()
	writer.open(UNPREFIXED_PACK_PATH)
	for entry in ["manifest.json", "sheets/12.json", "sounds/12_0.wav", "sounds/13_0.ogg", "backgrounds/7.png", "sheets/first/3.json"]:
		writer.start_file(entry)
		writer.write_file("{}".to_utf8_buffer())
		writer.close_file()
	writer.close()
	var pack = TlcPack.open_path(UNPREFIXED_PACK_PATH)
	runner.assert_true(pack.keys(TlcPack.KIND_SHEETS) == ["12", "first:3"], "plain and prefixed sheet keys are both listed")
	runner.assert_true(pack.keys(TlcPack.KIND_SOUNDS) == ["12_0", "13_0"] and pack.has_sound("12_0") and pack.has_sound("13_0") and not pack.has_sound("14_0") and pack.keys(TlcPack.KIND_BACKGROUNDS) == ["7"], "plain WAV, Vorbis, and background keys are listed")
	runner.assert_true(TlcPack.resource_entry(TlcPack.KIND_SHEETS, "12", ".json") == "sheets/12.json", "a plain key has no folder")
	runner.assert_true(TlcPack.background_entry("7") == "backgrounds/7.png", "a plain background key has no folder")
	pack.close()
	DirAccess.remove_absolute(UNPREFIXED_PACK_PATH)

func _test_vorbis_sounds(runner: Node) -> void:
	var pack = EngineTestSupport.fixture_pack()
	var stream = pack.sound(EngineTestSupport.FIXTURE_TONE)
	runner.assert_true(stream is AudioStreamOggVorbis and pack.sound(EngineTestSupport.FIXTURE_TONE) == stream, "an .ogg entry loads as a cached Vorbis stream")
	runner.assert_true(TlcSoundStream.sample_rate(stream) == 11025 and is_equal_approx(stream.get_length(), 1.0), "a Vorbis clip keeps its rate and length")
	runner.assert_true(pack.keys(TlcPack.KIND_SOUNDS).size() == 3 and pack.has_sound(EngineTestSupport.FIXTURE_TONE), "Vorbis keys are listed")
	pack.close()

func _test_palettes(runner: Node, pack: TlcPack, expected_count: int) -> void:
	var keys = pack.keys(TlcPack.KIND_PALETTES)
	var all_valid = true
	for key in keys:
		var texture = pack.palette_texture(key)
		all_valid = all_valid and texture is ImageTexture and texture.get_size() == Vector2(256, 1) and pack.has(key)
	runner.assert_true(keys.size() == expected_count and all_valid, "every palette loads as a 256x1 texture (" + str(keys.size()) + ")")

func _test_backgrounds(runner: Node, pack: TlcPack, expected_count: int) -> void:
	var keys = pack.keys(TlcPack.KIND_BACKGROUNDS)
	var all_valid = true
	for key in keys:
		var texture = pack.background_texture(key)
		all_valid = all_valid and texture is ImageTexture and texture.get_size() == Vector2(TlcStage.NATIVE_SIZE) and texture.get_image().get_format() == Image.FORMAT_L8 and not texture.get_image().has_mipmaps()
	runner.assert_true(keys.size() == expected_count and all_valid, "every background loads as a 512x384 L8 texture without mipmaps (" + str(keys.size()) + ")")

func _test_sheets(runner: Node, pack: TlcPack, expected_count: int) -> void:
	var keys = pack.keys(TlcPack.KIND_SHEETS)
	var all_valid = true
	var failures: Array = []
	for key in keys:
		var sheet = pack.sheet(key)
		var valid = sheet is TlcAnimationSheet and sheet.tracks.size() == sheet.track_count and sheet.cel_regions.size() == sheet.cel_count and sheet.atlas_texture != null and sheet.meta.size() == 3
		if valid:
			var atlas_size = Vector2i(sheet.atlas_texture.get_size())
			for region in sheet.cel_regions:
				valid = valid and Rect2i(Vector2i.ZERO, atlas_size).encloses(region)
			for track in sheet.tracks:
				for event in track:
					valid = valid and (not event.is_cel() or event.code < sheet.cel_count)
		if not valid:
			failures.append(key)
		all_valid = all_valid and valid
	runner.assert_true(keys.size() == expected_count and all_valid, "every sheet loads with consistent tracks, cels, and atlas regions (" + str(keys.size()) + ") " + str(failures))

func _test_sounds(runner: Node, pack: TlcPack, expected_count: int) -> void:
	var keys = pack.keys(TlcPack.KIND_SOUNDS)
	var all_valid = true
	for key in keys:
		var stream = pack.sound(key)
		all_valid = all_valid and stream != null and TlcSoundStream.frame_count(stream) > 0
	runner.assert_true(keys.size() == expected_count and all_valid, "every sound loads and is not empty (" + str(keys.size()) + ")")

func _test_fonts(runner: Node, pack: TlcPack, expected_count: int) -> void:
	var keys = pack.keys(TlcPack.KIND_FONTS)
	var all_valid = true
	for key in keys:
		var font = pack.font(key)
		all_valid = all_valid and font is TlcBitmapFont and font.glyph_count() == 256 and font.atlas_image.get_height() == font.line_height()
	runner.assert_true(keys.size() == expected_count and all_valid, "every font loads with 256 glyphs and an atlas one line tall (" + str(keys.size()) + ")")

func _test_tables(runner: Node, pack: TlcPack) -> void:
	var tables = pack.tables()
	var has_all = true
	for table_name in ["words", "slot_masks", "sorter_masks", "word_picture_groups"]:
		has_all = has_all and tables.has(table_name)
	runner.assert_true(has_all, "tables() returns the game data tables")

func _test_cache_and_close(runner: Node, pack: TlcPack) -> void:
	var sheet_key = pack.keys(TlcPack.KIND_SHEETS)[0]
	runner.assert_true(pack.sheet(sheet_key) == pack.sheet(sheet_key), "sheets are cached by key")
	runner.assert_true(pack.sound("MISSING:1") == null and pack.sheet("MISSING:1") == null and not pack.has("MISSING:1"), "missing keys return null")
	pack.close()
	runner.assert_true(not pack.is_open() and pack.keys(TlcPack.KIND_SHEETS).is_empty() and pack.sheet(sheet_key) == null, "close() drops caches and entries")

func _test_padded_riff(runner: Node) -> void:
	var odd = PackedByteArray([82, 73, 70, 70, 5, 0, 0, 0, 87, 65, 86, 69, 1])
	var padded = TlcSoundStream.padded_riff(odd)
	runner.assert_true(padded.size() == odd.size() + 1 and padded[padded.size() - 1] == 0 and padded.decode_u32(4) == padded.size() - 8 and odd.size() == 13, "an odd-length RIFF gets its missing pad byte and a matching RIFF size")
	var even = padded.duplicate()
	runner.assert_true(TlcSoundStream.padded_riff(even) == even, "an even-length RIFF is unchanged")
