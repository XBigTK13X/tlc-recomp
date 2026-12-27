class_name RrkPracticeScreen
extends RrkScreen

const BUTTON_PREFIX = "site_"
const SIGN_IN_SPOT = "sign_in"
const SIGN_IN_SCREEN = "sign_in"
const SITE_SCREEN = "skill_site"

var buttons: Array = []
var signs: Array = []
var sign_in_player: RrkAnimationPlayer = null
var prompt_handle = -1
var clip_handles: Dictionary = {}
var played_clips: Array = []
var _pool: TlcSoundPool = null

static func spot_for(button_index: int) -> String:
	return BUTTON_PREFIX + str(button_index)

func enter() -> void:
	module.session.practice = true
	show_scene(RrkAssets.PRACTICE_PALETTE, RrkAssets.PRACTICE_BACKGROUND)
	_pool = module.host.use_sound_pool()
	_build_signs()
	_build_buttons()
	_build_sign_in()
	hotspots.entered.connect(_on_entered)
	hotspots.bind_key(KEY_ESCAPE, SIGN_IN_SPOT)
	prompt_handle = _pool.play(RrkAssets.PRACTICE_PROMPT_SOUND, TlcSoundChannel.Category.SPEECH)

func exit() -> void:
	if hotspots.entered.is_connected(_on_entered):
		hotspots.entered.disconnect(_on_entered)
	if _pool != null:
		_pool.stop_all()
	for player in buttons + signs + [sign_in_player]:
		if player != null:
			player.get_parent().remove_child(player)
			player.free()
	buttons.clear()
	signs.clear()
	sign_in_player = null

func handle_back() -> void:
	open_sign_in()

func on_hotspot(spot_name: String) -> void:
	if spot_name == SIGN_IN_SPOT:
		open_sign_in()
	elif spot_name.begins_with(BUTTON_PREFIX):
		open_site(int(spot_name.trim_prefix(BUTTON_PREFIX)))

func open_site(button_index: int) -> void:
	if button_index < 0 or button_index >= RrkAssets.PRACTICE_BUTTON_SITES.size():
		return
	module.session.practice = true
	module.session.pop_allowed = false
	module.show_screen(SITE_SCREEN, RrkAssets.PRACTICE_BUTTON_SITES[button_index])

func open_sign_in() -> void:
	module.replace_screen(SIGN_IN_SCREEN, 0)

func play_site_clip(button_index: int) -> int:
	var site = RrkAssets.PRACTICE_BUTTON_SITES[button_index]
	var key = RrkAssets.PRACTICE_SITE_SOUNDS[site - 1]
	played_clips.append(key)
	var handle = _pool.play(key, TlcSoundChannel.Category.SPEECH)
	clip_handles[button_index] = handle
	return handle

func _on_entered(spot_name: String) -> void:
	if spot_name.begins_with(BUTTON_PREFIX):
		play_site_clip(int(spot_name.trim_prefix(BUTTON_PREFIX)))

func _build_signs() -> void:
	for ii in RrkAssets.PRACTICE_SIGN_POSITIONS.size():
		var player = _add_player(RrkAssets.PRACTICE_SIGNS, RrkAssets.PRACTICE_SIGN_LAYER, RrkAssets.PRACTICE_SIGN_POSITIONS[ii], ii)
		if player != null:
			signs.append(player)

func _build_buttons() -> void:
	for ii in RrkAssets.PRACTICE_BUTTON_POSITIONS.size():
		var base_cel = ii * RrkAssets.PRACTICE_CELS_PER_BUTTON
		var player = _add_player(RrkAssets.PRACTICE_BUTTONS, RrkAssets.PRACTICE_BUTTON_LAYER, RrkAssets.PRACTICE_BUTTON_POSITIONS[ii], base_cel)
		if player == null:
			continue
		buttons.append(player)
		hotspots.add_rect(spot_for(ii), Rect2i(RrkAssets.PRACTICE_BUTTON_POSITIONS[ii], player.cel_regions[base_cel].size))
		add_button_face(spot_for(ii), player, base_cel, true)

func _build_sign_in() -> void:
	sign_in_player = _add_player(RrkAssets.PRACTICE_SIGN_IN, RrkAssets.PRACTICE_BUTTON_LAYER, RrkAssets.PRACTICE_SIGN_IN_POSITION, 0)
	if sign_in_player != null:
		hotspots.add_rect(SIGN_IN_SPOT, Rect2i(RrkAssets.PRACTICE_SIGN_IN_POSITION, sign_in_player.cel_regions[0].size))
		spot_cursors[SIGN_IN_SPOT] = RrkAssets.CURSOR_ARROW_WEST
		add_button_face(SIGN_IN_SPOT, sign_in_player, 0, true)

func _add_player(sheet_key: String, layer: int, position: Vector2i, cel: int) -> RrkAnimationPlayer:
	var player = RrkSheetLoader.player(module.host.pack, sheet_key, null)
	if player == null:
		return null
	stage.actor_layer.add_child(player)
	player.z_index = layer_base + layer
	player.set_placed_position(position)
	player.show_cel(cel)
	return player
