extends RefCounted

const TestSupport = preload("res://testing/suites/test_support.gd")
const BAD_VERSION_REGISTRY_PATH = "user://registry_bad_version.json"

func run(runner: Node) -> void:
	_test_missing_registry(runner)
	_test_unsupported_registry_version(runner)
	_test_fixture_registry(runner)

func _test_missing_registry(runner: Node) -> void:
	Portal.Registry.load_registry(TestSupport.MISSING_REGISTRY_PATH)
	runner.assert_true(Portal.Registry.available_games().is_empty(), "missing registry means zero games")
	runner.assert_true(Portal.Registry.listed_game_ids().is_empty(), "missing registry lists nothing")

func _test_unsupported_registry_version(runner: Node) -> void:
	var registry_file = FileAccess.open(BAD_VERSION_REGISTRY_PATH, FileAccess.WRITE)
	registry_file.store_string(JSON.stringify({"format_version": 99, "games": [{"game_id": "fixture", "title": "Fixture", "pack": "user://none.tlczip", "module": "res://testing/fixture/fixture_module.gd"}]}))
	registry_file.close()
	Portal.Registry.load_registry(BAD_VERSION_REGISTRY_PATH)
	runner.assert_true(Portal.Registry.available_games().is_empty(), "registry with unsupported format_version means zero games")

func _test_fixture_registry(runner: Node) -> void:
	if not TestSupport.use_fixture_registry():
		runner.assert_true(false, "fixture registry argument is present")
		return
	runner.assert_true(Portal.Registry.listed_game_ids() == ["fixture", "stale", "orphan"], "registry keeps well-formed entries and drops malformed ones")
	var available = Portal.Registry.available_games()
	runner.assert_true(available.map(func(entry): return entry.game_id) == ["fixture"], "only the game with a module and a current pack is available")
	runner.assert_true(available.size() == 1 and available[0].title == "Fixture Game", "available entry carries its registry title")
	runner.assert_true(Portal.Registry.open_game("stale") == null, "pack with the wrong format_version does not open as a game")
	runner.assert_true(Portal.Registry.open_game("orphan") == null, "entry without a module does not open as a game")
	var pack = Portal.Registry.open_game(TestSupport.FIXTURE_GAME_ID)
	runner.assert_true(pack != null and pack.is_open(), "open_game returns an open TlcPack")
	if pack == null:
		return
	runner.assert_true(TlcPack.SUPPORTED_FORMAT_VERSIONS.has(pack.format_version()) and pack.game_id() == "fixture", "pack manifest reports format_version and game_id")
	var palette = pack.palette_texture("FIXTURE_256:1")
	runner.assert_true(palette != null and palette.get_size() == Vector2(256, 1), "fixture palette loads as a 256x1 texture")
	var background = pack.background_image("FIXTURE_256:1")
	runner.assert_true(background != null and background.get_format() == Image.FORMAT_L8 and background.get_size() == Vector2i(64, 48), "fixture background loads as L8 64x48")
	runner.assert_true(background != null and background.get_data()[65] == 65, "fixture background keeps palette indices")
	runner.assert_true(pack.palette_texture("FIXTURE_256:1") == palette, "palette textures are cached by key")
	pack.close()
	runner.assert_true(not pack.is_open() and pack.read_entry("manifest.json").is_empty(), "closed pack reads nothing")
	var second_pack = Portal.Registry.open_game(TestSupport.FIXTURE_GAME_ID)
	runner.assert_true(second_pack != null and second_pack.is_open(), "packs reopen after close")
	if second_pack != null:
		second_pack.close()
