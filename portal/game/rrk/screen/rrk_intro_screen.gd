class_name RrkIntroScreen
extends RrkScreen

const CLICK_SPOT = "click"
const SKIP_SPOT = "skip"
const BACK_SPOT = "back"
const SIGN_IN_SCREEN = "sign_in"
const CAMPSITE_SCREEN = "campsite"

var start_stage = RrkIntroStages.FIRST_STAGE
var current_stage = 0
var skip_allowed = false
var players: Array = []
var timed_players: Array = []
var movie_active = false
var lit_room_shown = false
var phone_picked_up = false
var handed_off = false

func enter() -> void:
	skip_allowed = start_stage == RrkIntroStages.FIRST_STAGE
	hotspots.add_rect(CLICK_SPOT, full_screen())
	default_cursor = RrkAssets.CURSOR_ARROW
	hotspots.add_rect(SKIP_SPOT, Rect2i())
	hotspots.add_rect(BACK_SPOT, Rect2i())
	hotspots.bind_key(KEY_SPACE, SKIP_SPOT)
	hotspots.bind_key(KEY_ESCAPE, BACK_SPOT)
	begin_stage(start_stage)

func exit() -> void:
	_stop_movie()
	_free_players()
	var pool = module.host.sound_pool
	if pool != null:
		pool.stop_all()

func on_hotspot(spot_name: String) -> void:
	match spot_name:
		CLICK_SPOT:
			_on_click()
		SKIP_SPOT, BACK_SPOT:
			skip_to_sign_in()

func handle_back() -> void:
	skip_to_sign_in()

func skip_to_sign_in() -> void:
	if handed_off or not skip_allowed or current_stage > RrkIntroStages.LAST_SKIPPABLE_STAGE:
		return
	_hand_off_to_sign_in()

func on_tick() -> void:
	_check_progress()

func advance_animation(milliseconds: int) -> void:
	for player in players:
		player.advance(milliseconds)
	_check_progress()

func _on_click() -> void:
	if current_stage == RrkIntroStages.LIST_STAGE:
		_end_list_stage()
		return
	var pool = module.host.sound_pool
	if pool != null:
		pool.stop_all()
	if current_stage == RrkIntroStages.FIRST_STAGE:
		begin_stage(current_stage + 1)

func _end_list_stage() -> void:
	for player in timed_players:
		player.stop()
	begin_stage(current_stage + 1)

func begin_stage(stage_number: int) -> void:
	if handed_off:
		return
	_stop_movie()
	_free_players()
	current_stage = stage_number
	lit_room_shown = false
	phone_picked_up = false
	if stage_number == RrkIntroStages.HAND_OFF_STAGE:
		_hand_off_to_sign_in()
		return
	if stage_number == RrkIntroStages.CAMPSITE_STAGE:
		handed_off = true
		module.replace_screen(CAMPSITE_SCREEN, 0)
		return
	var background_key = RrkIntroStages.background(stage_number)
	show_scene(background_key, background_key)
	if stage_number == RrkIntroStages.MOVIE_STAGE:
		_start_movie()
		return
	_build_actors(stage_number)

func _build_actors(stage_number: int) -> void:
	var pool = module.host.use_sound_pool()
	var entries = RrkIntroStages.actors(stage_number)
	for entry in entries:
		var player = RrkSheetLoader.player(module.host.pack, entry.sheet, pool)
		if player == null:
			continue
		stage.actor_layer.add_child(player)
		player.z_index = entry.layer + entries.size() - players.size()
		player.set_placed_position(entry.position)
		var sequence_name = entry.sequence
		if sequence_name.is_empty() or not player.has_sequence(sequence_name):
			sequence_name = str(player.sequences.keys()[0])
		if stage_number == RrkIntroStages.LIST_STAGE and not entry.timed:
			player.show_cel(0)
		else:
			player.play_sequence(sequence_name)
		player.visible = entry.sheet != RrkAssets.INTRO_DUMMY
		if entry.sheet == RrkAssets.INTRO_DUMMY:
			player.placement_entered.connect(_on_list_placement)
		player.set_meta("sheet", entry.sheet)
		players.append(player)
		if entry.timed:
			timed_players.append(player)

func _start_movie() -> void:
	var player = module.host.use_movie_player()
	movie_active = true
	player.finished.connect(_on_movie_finished)
	player.play(module.host.pack, RrkAssets.INTRO_MOVIE_ENTRY)

func _stop_movie() -> void:
	if not movie_active:
		return
	movie_active = false
	var player = module.host.movie_player
	if player == null:
		return
	if player.finished.is_connected(_on_movie_finished):
		player.finished.disconnect(_on_movie_finished)
	player.skip()

func _on_movie_finished() -> void:
	if movie_active and current_stage == RrkIntroStages.MOVIE_STAGE:
		begin_stage(current_stage + 1)

func _check_progress() -> void:
	if handed_off or current_stage == RrkIntroStages.MOVIE_STAGE:
		return
	_check_dark_room()
	for player in timed_players:
		if player.playing:
			return
	if current_stage != RrkIntroStages.LIST_STAGE:
		var pool = module.host.sound_pool
		if pool != null and not pool.is_idle():
			return
	begin_stage(current_stage + 1)

func _check_dark_room() -> void:
	if current_stage != RrkIntroStages.LIT_ROOM_STAGE:
		return
	var mattie_cel = _player(RrkIntroStages.LIT_ROOM_SHEET).current_cel
	if mattie_cel >= RrkIntroStages.LIT_ROOM_CEL and not lit_room_shown:
		lit_room_shown = true
		show_scene(RrkIntroStages.LIT_ROOM_BACKGROUND, RrkIntroStages.LIT_ROOM_BACKGROUND)
	if mattie_cel >= RrkIntroStages.PHONE_PICKUP_CEL and not phone_picked_up:
		phone_picked_up = true
		var phone = _player(RrkAssets.INTRO_PHONE_CLIPS[0])
		phone.show_cel(RrkIntroStages.PHONE_OFF_HOOK_CEL)
		phone.set_placed_position(RrkIntroStages.PHONE_OFF_HOOK_POSITION)

func _on_list_placement(_sequence_name: String, placement: int) -> void:
	if placement == RrkIntroStages.LIST_REVEAL_PLACEMENT:
		for ii in RrkAssets.INTRO_LABELS.size():
			_player(RrkAssets.INTRO_LIST_ENTRIES[ii]).show_cel(1)
			_player(RrkAssets.INTRO_LABELS[ii]).show_cel(1)
	var item = RrkIntroStages.LIST_ITEM_PLACEMENTS.find(placement)
	if item >= 0:
		_player(RrkAssets.INTRO_LABELS[item]).show_cel(2)
		_player(RrkAssets.INTRO_SPECS[item]).show_cel(1)

func _player(sheet_key: String) -> RrkAnimationPlayer:
	for player in players:
		if player.get_meta("sheet") == sheet_key:
			return player
	return null

func _hand_off_to_sign_in() -> void:
	if handed_off:
		return
	handed_off = true
	_stop_movie()
	module.host.use_sound_pool().stop_all()
	module.replace_screen(SIGN_IN_SCREEN, 0)

func _free_players() -> void:
	for player in players:
		player.get_parent().remove_child(player)
		player.free()
	players.clear()
	timed_players.clear()
