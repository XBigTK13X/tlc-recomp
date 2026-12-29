class_name RrsTowerRoomScreen
extends RrsRoomScreen

const LAST_ROW = 1
const SONG_REGIONS = {RrsAssets.TOWER_FIRST_SONG_REGION: 1, RrsAssets.TOWER_SECOND_SONG_REGION: 2}

var row = 0
var cracks: TlcActor = null
var startled_sam: TlcActor = null
var figures: Array = []

func enter() -> void:
	row = clampi(int(session().current_stop().tower_row), 0, LAST_ROW)
	var room: Dictionary = words().table(RrsAssets.TABLE_ACTIVITY_ROOMS)[RrsAssets.ACTIVITY_ROOM_FIELD_TOWER][row]
	open_room(str(room.composition), str(room.music))
	cracks = sheet_actor(RrsAssets.TOWER_CRACK_SHEETS[row])
	startled_sam = sheet_actor(RrsAssets.TOWER_SAM_STARTLED_SHEET)
	figures = RrsAssets.TOWER_FIGURE_SHEETS.map(sheet_actor)
	for row_index in room_composition.rows.size():
		var actor = room_composition.row_actor(row_index)
		if actor != null:
			actor.layer = FRONT_LAYER
			actor.play(FIRST_TRACK)
	startled_sam.hide_actor()

func zone_at(point: Vector2i) -> String:
	if not figures.any(func(actor): return actor.is_opaque_at(point)):
		for region in SONG_REGIONS:
			if region_has(region, point):
				return "song_%d" % region
		if region_has(RrsAssets.ROOM_OPEN_DOOR, point):
			return "door"
	return super(point)

func click(point: Vector2i) -> void:
	if is_locked or figures.any(func(actor): return actor.is_opaque_at(point)):
		return
	for region in SONG_REGIONS:
		if region_has(region, point):
			_play_song(SONG_REGIONS[region])
			return
	if region_has(RrsAssets.ROOM_OPEN_DOOR, point):
		break_floor()

func break_floor() -> void:
	is_locked = true
	for actor in figures:
		actor.hide_actor()
	startled_sam.play(FIRST_TRACK)
	startled_sam.resume()
	cracks.resume()
	play_sound(RrsAssets.TOWER_CRACK_SOUND)

func _update(_milliseconds: int) -> void:
	if is_locked and cracks.state == TlcActor.ActorState.HELD:
		leave_by_door()
		module.open_stop()

func _step() -> void:
	start_music()

func _press_enter() -> void:
	break_floor()

func _play_song(song_number: int) -> void:
	is_locked = true
	has_left = true
	module.replace_screen(RrsModule.SONG_SCREEN, song_number)
