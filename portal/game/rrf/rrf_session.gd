class_name RrfSession
extends TlcProfileStore

const PAINTING_SLOTS = 4
const FIELD_PAINTINGS = "paintings"
const FIELD_CREATED_AT = "created_at"

var clock_table: Dictionary = {}

static func load_from(directory: String, progress_clock_table: Dictionary) -> RrfSession:
	var session = RrfSession.new()
	session.clock_table = progress_clock_table
	session.load_directory(directory)
	return session

func sign_in(profile_name: String) -> bool:
	return _write(set_active_profile(profile_name))

func has_active() -> bool:
	return has_profile(active_profile)

func record() -> Dictionary:
	return profiles[active_profile] if has_active() else {}

func progress() -> RrfProgress:
	var source = record() if has_active() else RrfProgress.new_record()
	return RrfProgress.create(source, clock_table)

func count_round(activity: String) -> bool:
	return has_active() and _write(progress().count_round(activity))

func finished_projects() -> int:
	return progress().finished_projects()

func finish_project() -> bool:
	if not has_active():
		return false
	progress().finish_project()
	return _write(true)

func level(activity: String) -> int:
	return progress().level(activity)

func rounds(activity: String) -> int:
	return progress().rounds(activity)

func is_complete(activity: String) -> bool:
	return has_active() and progress().is_complete(activity)

func total_rounds() -> int:
	return progress().total_rounds()

func hour() -> int:
	return progress().hour()

func hours_left() -> int:
	return progress().hours_left()

func due_hour() -> int:
	return progress().due_hour() if has_active() else 0

func mark_hour_shown(shown: int) -> bool:
	return has_active() and _write(progress().mark_hour_shown(shown))

func raise_paintings() -> bool:
	return has_active() and _write(progress().raise_paintings(saved_painting_slots().size()))

func is_finished() -> bool:
	return has_active() and progress().is_finished()

func solved(place: String) -> int:
	return progress().solved(place)

func count_solved(place: String) -> bool:
	if not has_active():
		return false
	progress().count_solved(place)
	return _write(true)

func is_first_visit(screen_name: String) -> bool:
	return progress().is_first_visit(screen_name)

func clear_first_visit(screen_name: String) -> bool:
	return has_active() and _write(progress().clear_first_visit(screen_name))

func painting(slot: int) -> PackedByteArray:
	if not has_active():
		return PackedByteArray()
	return Marshalls.base64_to_raw(record()[FIELD_PAINTINGS].get(str(slot), ""))

func set_painting(slot: int, pixels: PackedByteArray) -> bool:
	if not has_active() or slot < 0 or slot >= PAINTING_SLOTS or pixels.is_empty():
		return false
	record()[FIELD_PAINTINGS][str(slot)] = Marshalls.raw_to_base64(pixels)
	return _write(true)

func saved_painting_slots() -> Array:
	if not has_active():
		return []
	return range(PAINTING_SLOTS).filter(func(slot): return record()[FIELD_PAINTINGS].has(str(slot)))

func _write(changed: bool) -> bool:
	if changed:
		save()
	return changed

func _new_profile_record() -> Dictionary:
	var created = RrfProgress.new_record()
	created[FIELD_PAINTINGS] = {}
	created[FIELD_CREATED_AT] = Time.get_datetime_string_from_system(true)
	return created

func _restored_profile_record(stored: Dictionary) -> Dictionary:
	var restored = RrfProgress.restored(stored)
	restored[FIELD_PAINTINGS] = {}
	var paintings = stored.get(FIELD_PAINTINGS, {})
	if paintings is Dictionary:
		for slot in PAINTING_SLOTS:
			if paintings.get(str(slot)) is String:
				restored[FIELD_PAINTINGS][str(slot)] = paintings[str(slot)]
	restored[FIELD_CREATED_AT] = str(stored.get(FIELD_CREATED_AT, ""))
	return restored
