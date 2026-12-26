class_name RrsSession
extends TlcProfileStore

const NAME_LIMIT = 15

var words: RrsWords = null
var random = RandomNumberGenerator.new()
var music_enabled = true
var unfinished: Dictionary = {}
var line_turns: Dictionary = {}
var skillway_memory: Dictionary = {}
var first_visit_heard = false

static func load_from(directory: String, game_words: RrsWords) -> RrsSession:
	var session = RrsSession.new()
	session.words = game_words
	session.random.randomize()
	session.load_directory(directory)
	return session

static func is_valid_name(profile_name: String) -> bool:
	return TlcProfileStore.is_valid_name(profile_name) and profile_name.length() <= NAME_LIMIT

func has_active() -> bool:
	return has_profile(active_profile)

func record() -> Dictionary:
	return profiles[active_profile] if has_active() else {}

func create_profile(profile_name: String) -> bool:
	return is_valid_name(profile_name) and super(profile_name)

func add_player(profile_name: String) -> bool:
	if not create_profile(profile_name):
		return false
	set_active_profile(profile_name)
	drop_unfinished()
	save()
	return true

func choose_player(profile_name: String) -> bool:
	if not set_active_profile(profile_name):
		return false
	RrsProgress.returning_sign_in(record())
	drop_unfinished()
	save()
	return true

func remove_player(profile_name: String) -> bool:
	var removes_active = profile_name == active_profile
	if not delete_profile(profile_name):
		return false
	if removes_active:
		drop_unfinished()
	save()
	return true

func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled

func next_turn(rotation_name: String, count: int) -> int:
	var turn: int = line_turns.get(rotation_name, 0) % count
	line_turns[rotation_name] = turn + 1
	return turn

func drop_unfinished() -> void:
	unfinished = {}

func take_door(region: int) -> bool:
	return has_active() and RrsProgress.take_door(record(), region, words.doors())

func advance() -> void:
	if has_active() and RrsProgress.advance(record(), words.play_order()):
		drop_unfinished()

func current_stop() -> Dictionary:
	return RrsProgress.current_stop(record(), words.play_order()) if has_active() else {}

func mark_finished() -> void:
	if has_active():
		RrsProgress.mark_finished(record())

func mark_rewarded() -> void:
	if has_active():
		RrsProgress.mark_rewarded(record())

func song_started() -> void:
	if has_active():
		RrsProgress.song_started(record())

func world_opened() -> void:
	if has_active():
		RrsProgress.world_opened(record())

func store_result(earned: int, possible: int, activity_points: int, bonus_points: int) -> void:
	if has_active():
		RrsProgress.store_result(record(), earned, possible, activity_points, bonus_points)

func commit_result() -> Dictionary:
	return RrsProgress.commit_result(record(), words.rank_limits()) if has_active() else {}

func flip_skillway_set(room: int) -> bool:
	return has_active() and RrsProgress.flip_skillway_set(record(), room)

func mark_runway_seen(runway: int) -> bool:
	return has_active() and RrsProgress.mark_runway_seen(record(), runway)

func _new_profile_record() -> Dictionary:
	var created = RrsProgress.new_record(random)
	created["created_at"] = Time.get_datetime_string_from_system(true)
	return created

func _restored_profile_record(stored: Dictionary) -> Dictionary:
	var restored = RrsProgress.restored(stored)
	restored["created_at"] = str(stored.get("created_at", ""))
	return restored