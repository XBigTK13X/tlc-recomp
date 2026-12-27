class_name RrsClosingRoomScreen
extends RrsScreen

const SIGN_IN_SCREEN = "sign_in"
const ROOM_ROW = 2

func enter() -> void:
	silence_sounds()
	module.host.use_music_player().stop()
	show_scene(RrsAssets.TOWER_PALETTES[ROOM_ROW], RrsAssets.TOWER_BACKGROUNDS[ROOM_ROW])

func on_tick() -> void:
	module.replace_screen(SIGN_IN_SCREEN)

func handle_back() -> void:
	pass

func on_key_event(_event: InputEventKey) -> bool:
	return true

func on_pointer(_event: InputEventMouse) -> bool:
	return true
