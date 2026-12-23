class_name RrfAmbient
extends RefCounted

const TIMER = "ambient"
const FRAME_TIMER = "ambient_frames"
const NO_ENTRY = -1

var entries: Array[RrfAmbientEntry] = []
var actors: Array[TlcActor] = []
var last_index = NO_ENTRY
var pointed_entry = NO_ENTRY
var _screen: RrfScreen = null
var _enabled = Callable()

static func create(screen: RrfScreen, sheet_keys: Array, layers: Array, enabled: Callable) -> RrfAmbient:
	var entry_data: Array = []
	for ii in sheet_keys.size():
		var only_step = {"sheet": sheet_keys[ii], "pointer": RrfAssets.AMBIENT_POINTER_NONE, "shown": false, "runs": false}
		entry_data.append({"layer": layers[ii], "steps": [only_step]})
	return create_entries(screen, entry_data, enabled)

static func create_entries(screen: RrfScreen, entry_data: Array, enabled: Callable) -> RrfAmbient:
	var ambient = RrfAmbient.new()
	ambient._screen = screen
	ambient._enabled = enabled
	for data in entry_data:
		var entry = RrfAmbientEntry.create(screen, data)
		ambient.entries.append(entry)
		ambient.actors.append(entry.actor)
		if entry.runs():
			entry.start()
	screen.start_repeating(FRAME_TIMER, RrfScreen.TICK_MILLISECONDS, ambient.tick)
	ambient.restart_timer()
	return ambient

func restart_timer() -> void:
	_screen.start_repeating(TIMER, RrfScreen.AMBIENT_MILLISECONDS, attempt)

func is_playing() -> bool:
	return entries.any(func(entry): return entry.is_timed() and entry.is_playing())

func attempt() -> void:
	if is_playing() or not _enabled.call():
		return
	last_index = _screen.pick(TIMER + "_" + str(_screen.module.current_screen), entries.size())
	if entries[last_index].is_timed():
		entries[last_index].start()

func tick() -> void:
	if not _enabled.call():
		for entry in entries:
			entry.animate()
		return
	for ii in entries.size():
		if entries[ii].advance():
			pointed_entry = ii
	_follow_pointer(_screen.pointer_position)

func _follow_pointer(point: Vector2i) -> void:
	for ii in entries.size():
		var entry = entries[ii]
		if ii == pointed_entry or not entry.contains(point):
			continue
		if entry.is_waiting():
			entry.request()
			pointed_entry = ii
		elif entry.state == RrfAmbientEntry.State.PLAYING and entry.runs():
			entry.cut()
			pointed_entry = ii
	if pointed_entry != NO_ENTRY and not entries[pointed_entry].contains(point):
		pointed_entry = NO_ENTRY
