class_name RrkSession
extends TlcProfileStore

const NAME_LIMIT = 15
const CAMPSITE_TRIVIA_LIMIT = 41

var practice = false
var pop_allowed = true
var last_sign_path = 0
var snapshot: Dictionary = {}

static func load_from(directory: String) -> RrkSession:
	var session = RrkSession.new()
	session.load_directory(directory)
	return session

static func is_valid_name(profile_name: String) -> bool:
	return TlcProfileStore.is_valid_name(profile_name) and profile_name.length() <= NAME_LIMIT

func has_active() -> bool:
	return has_profile(active_profile)

func record() -> Dictionary:
	return profiles[active_profile] if has_active() else {}

func counter(path: int) -> int:
	return RrkProgress.counter(record(), path) if has_active() else 0

func set_counter(path: int, value: int) -> bool:
	return _write(not practice and RrkProgress.set_counter(record(), path, value))

func award_supply(path: int) -> bool:
	return _write(not practice and RrkProgress.award_supply(record(), path))

func bonus(path: int) -> int:
	return RrkProgress.bonus(record(), path) if has_active() else 0

func bonus_due(path: int) -> bool:
	return has_active() and not practice and RrkProgress.bonus_due(record(), path)

func award_bonus(path: int) -> bool:
	return _write(not practice and RrkProgress.award_bonus(record(), path))

func level(path: int) -> int:
	return RrkProgress.level(record(), path, practice) if has_active() else 1

func practice_level(path: int) -> int:
	return RrkProgress.practice_level(record(), path) if has_active() else 1

func set_practice_level(path: int, new_level: int) -> bool:
	return _write(RrkProgress.set_practice_level(record(), path, new_level))

func total_collected() -> int:
	return RrkProgress.total_collected(record()) if has_active() else 0

func is_complete() -> bool:
	return has_active() and RrkProgress.is_complete(record())

func party_due() -> bool:
	return not practice and is_complete()

func playthrough_is_second() -> bool:
	return has_active() and RrkProgress.playthrough_is_second(record())

func reset_for_replay() -> bool:
	if not has_active():
		return false
	RrkProgress.reset_for_replay(record())
	return _write(true)

func story_due() -> bool:
	return has_active() and not practice and RrkProgress.story_due(record())

func next_story_clip() -> int:
	if not has_active() or practice:
		return 0
	var clip = RrkProgress.next_story_clip(record())
	_write(true)
	return clip

func story_id() -> int:
	return record().get("story_id", 0)

func story_limit() -> int:
	return record().get("story_limit", RrkProgress.STORY_EVEN_LIMIT)

func lenny_next(limit: int) -> int:
	if not has_active() or practice:
		return 0
	var clip = RrkProgress.lenny_next(record(), limit)
	_write(true)
	return clip

func lenny_position() -> int:
	return record().get("factoid_id", 0)

func trivia_limit() -> int:
	return record().get("trivia_limit", RrkProgress.TRIVIA_EVEN_LIMIT)

func take_departure_snapshot(path: int) -> void:
	snapshot = RrkProgress.departure_snapshot(record(), path) if has_active() else {}

func announcement_code() -> int:
	if not has_active():
		return RrkProgress.ANNOUNCE_NONE
	return RrkProgress.announcement_code(record(), snapshot)

func intro_played(path: int) -> bool:
	return RrkProgress.valid_path(path) and has_active() and record().intro_flags[path - 1] == 1

func mark_intro_played(path: int) -> bool:
	return _set_flag("intro_flags", path)

func clear_intro_played(path: int) -> bool:
	if not RrkProgress.valid_path(path) or not has_active():
		return false
	record().intro_flags[path - 1] = 0
	return _write(true)

func scene_e_intro_played(path: int) -> bool:
	return RrkProgress.valid_path(path) and has_active() and record().scene_e_flags[path - 1] == 1

func mark_scene_e_intro_played(path: int) -> bool:
	return _set_flag("scene_e_flags", path)

func visited(index: int) -> bool:
	return has_active() and index >= 0 and index < RrkProgress.VISITED_COUNT and record().visited[index] == 1

func mark_visited(index: int) -> bool:
	if not has_active() or index < 0 or index >= RrkProgress.VISITED_COUNT:
		return false
	record().visited[index] = 1
	return _write(true)

func painting() -> Array:
	return record().painting.duplicate(true) if has_active() else []

func set_painting(records: Array) -> void:
	if has_active():
		record().painting = records.duplicate(true)
		_write(true)

func library_books() -> Array:
	return record().library_books.duplicate(true) if has_active() else []

func set_library_book(slot: int, book: Array) -> bool:
	if not has_active() or slot < 0 or slot >= RrkProgress.LIBRARY_BOOK_COUNT or book.size() != RrkProgress.LIBRARY_BOOK_SIZE:
		return false
	record().library_books[slot] = book.duplicate()
	return _write(true)

func music_enabled() -> bool:
	return has_active() and record().music == 1

func set_music_enabled(enabled: bool) -> void:
	_set_setting("music", int(enabled))

func printing_enabled() -> bool:
	return has_active() and record().printing == 1

func set_printing_enabled(enabled: bool) -> void:
	_set_setting("printing", int(enabled))

func spike_speed() -> int:
	return record().get("spike_speed", 0)

func set_spike_speed(speed: int) -> void:
	_set_setting("spike_speed", clampi(speed, 0, 3))

func _set_flag(key: String, path: int) -> bool:
	if not RrkProgress.valid_path(path) or not has_active():
		return false
	record()[key][path - 1] = 1
	return _write(true)

func _set_setting(key: String, value: int) -> void:
	if has_active():
		record()[key] = value
		_write(true)

func _write(changed: bool) -> bool:
	if changed:
		save()
	return changed

func create_profile(profile_name: String) -> bool:
	return is_valid_name(profile_name) and super(profile_name)

func _new_profile_record() -> Dictionary:
	var created = RrkProgress.new_record()
	created["created_at"] = Time.get_datetime_string_from_system(true)
	return created

func _restored_profile_record(stored: Dictionary) -> Dictionary:
	var restored = RrkProgress.restored(stored)
	restored["created_at"] = str(stored.get("created_at", ""))
	return restored
