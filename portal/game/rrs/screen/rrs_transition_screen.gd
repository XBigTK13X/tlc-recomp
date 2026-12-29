class_name RrsTransitionScreen
extends RrsScreen

const ROW_WORLD_FIRST_VISIT = "world_first_visit"
const ROW_SONGS = "songs"
const ROW_PROGRESS = "progress"
const ROW_OTHER = "other"
const ROOM_ROWS = ["science_room", "journal_room", "science_room", "email_room"]
const ROWS_BY_DESTINATION = {
	"world": "world",
	"skillway_entrance": "skillway_entrance",
	"runway_entrance": "runway_entrance",
	"mirror_hall": "mirror",
	"runway": ROW_OTHER,
	"skillway": ROW_OTHER,
	"science": ROW_OTHER,
	"journal": ROW_OTHER,
	"email": ROW_OTHER,
}
const EFFECT_PREFIX = "BEZEL:"
const SILENT_MILLISECONDS = 500
const PICTURE_LAYER = 0
const SEQUENCE_LAYER = 1

var destination = ""
var argument = 0
var row: Dictionary = {}
var sound_key = ""
var sequence_actor: TlcActor = null
var has_left = false
var _sound_handle = TlcSoundPool.NO_HANDLE
var _elapsed_milliseconds = 0

static func row_for(table: Dictionary, target: String, song_number: int, activity: int, random: RandomNumberGenerator) -> Dictionary:
	match target:
		"world":
			if activity < 0:
				return table[ROW_WORLD_FIRST_VISIT]
		"activity_room":
			return table[ROOM_ROWS[posmod(activity, ROOM_ROWS.size())]]
		"song":
			return table[ROW_SONGS][song_number - 1]
		"progress":
			var sounds: Array = table[ROW_PROGRESS].sounds
			return {"sound": sounds[random.randi_range(0, sounds.size() - 1)]}
	return table[ROWS_BY_DESTINATION[target]] if ROWS_BY_DESTINATION.has(target) else {}

func enter() -> void:
	stage.set_palette(RrsAssets.SIGN_IN_PALETTE)
	stage.set_background_texture(null)
	if row.has("picture"):
		_show_picture(str(row.picture))
	if row.has("sequence"):
		sequence_actor = create_actor(str(row.sequence), SEQUENCE_LAYER)
		sequence_actor.play(0, 0, TlcActor.NO_END_FRAME, 1)
		sequence_actor.place_corner(RrsAssets.TRANSITION_FALL_CORNER)
	if row.has("sound"):
		sound_key = str(row.sound)
		var category = TlcSoundChannel.Category.EFFECT if sound_key.begins_with(EFFECT_PREFIX) else TlcSoundChannel.Category.SPEECH
		_sound_handle = play_sound(sound_key, category)

func exit() -> void:
	has_left = true
	if sound_key != "":
		stop_sound_key(sound_key)

func on_advance(milliseconds: int) -> void:
	if has_left:
		return
	_elapsed_milliseconds += milliseconds
	if _has_ended():
		leave()

func leave() -> void:
	if has_left:
		return
	has_left = true
	module.replace_screen(destination, argument)

func handle_back() -> void:
	pass

func on_key_event(_event: InputEventKey) -> bool:
	return true

func zone_at(_point: Vector2i) -> String:
	return ANYWHERE_ZONE

func on_pointer(event: InputEventMouse) -> bool:
	var button = event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		leave()
	return true

func _show_picture(picture_key: String) -> void:
	if module.host.pack.keys(TlcPack.KIND_SHEETS).has(picture_key):
		create_actor(picture_key, PICTURE_LAYER).show_event(0)
	else:
		stage.set_background(picture_key)

func _has_ended() -> bool:
	if sound_key == "" and sequence_actor == null:
		return row.is_empty() or _elapsed_milliseconds >= SILENT_MILLISECONDS
	if module.host.sound_pool.is_active(_sound_handle):
		return false
	return sequence_actor == null or sequence_actor.state != TlcActor.ActorState.PLAYING
