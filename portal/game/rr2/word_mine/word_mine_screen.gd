class_name Rr2WordMineScreen
extends Rr2Screen

enum Phase { IDLE, RESOLVING, OPENING_PANEL, PANEL, LEAVING }

const ACTIVITY = "word_mine"
const LESSON_HEARD_FLAG = 2
const LEVEL_COMPLETE_FLAG = 4
const SIGN_SPOT = "sign"
const MAT_SPOT = "mat"
const TILE_SPOT_PREFIX = "tile_"
const SIGN_HEAD_TRACK = 1
const MAT_HEAD_TRACK = 3
const COMPOUND_SOUND = 2
const ARROWS = {
	KEY_LEFT: Rr2WordMineRules.Direction.LEFT,
	KEY_RIGHT: Rr2WordMineRules.Direction.RIGHT,
	KEY_UP: Rr2WordMineRules.Direction.UP,
	KEY_DOWN: Rr2WordMineRules.Direction.DOWN,
}

var phase = Phase.IDLE
var rules: Rr2WordMineRules = null
var board: Rr2WordMineBoard = null
var word_sign: Rr2WordMineSign = null
var _resolution: Rr2WordMineResolution = null
var _queued_line = ""

func enter() -> void:
	show_scene(Rr2Assets.WORD_MINE_PLAY_PALETTE, Rr2Assets.WORD_MINE_PLAY_BACKGROUND)
	_resolution = Rr2WordMineResolution.create(self)
	_build_play()

func exit() -> void:
	stop_sound()
	save_progress()
	board.release()

func restart_at_level() -> void:
	sequence.cancel()
	sequence = TlcSequence.create(flow.clock, stage.sound_channel)
	stop_sound()
	save_progress()
	_clear_lesson_heard(rules.level)
	_clear_lesson_heard(module.level(ACTIVITY))
	module.session.save()
	_rebuild()

func advance_level() -> void:
	module.session.set_level(module.session.active_profile, ACTIVITY, rules.next_level())
	module.session.save()
	_rebuild()

func save_progress() -> void:
	var session = module.session
	var profile_name = session.active_profile
	session.set_score(profile_name, ACTIVITY, rules.level, rules.correct_count, rules.try_count)
	session.set_item_count(profile_name, ACTIVITY, rules.level, rules.item_count)
	session.set_gem_count(profile_name, ACTIVITY, rules.level, rules.gem_count)
	var flags = session.activity_flags(profile_name, ACTIVITY, rules.level) & ~LEVEL_COMPLETE_FLAG
	if rules.level_complete:
		flags |= LEVEL_COMPLETE_FLAG
	session.set_activity_flags(profile_name, ACTIVITY, rules.level, flags)
	session.save()

func play_effect(key: String) -> void:
	_play(key, TlcSoundChannel.Category.EFFECT)

func play_speech(key: String) -> void:
	_play(key, TlcSoundChannel.Category.SPEECH)

func pick_line(tile: Rr2WordMineTile) -> String:
	if rules.level == Rr2WordMineRules.COMPOUND_LEVEL:
		return _pair_line(tile.source_record / 2, tile.source_record % 2)
	return _record_line(tile.source_group, tile.source_record)

func answer_line(tile: Rr2WordMineTile) -> String:
	if rules.level == Rr2WordMineRules.COMPOUND_LEVEL:
		return _pair_line(rules.current.target_index, COMPOUND_SOUND)
	return _record_line(tile.source_group, tile.source_record + 1)

func finish_resolution() -> void:
	phase = Phase.IDLE

func finish_correct_answer() -> void:
	if not rules.has_correct_tile_left():
		_start_round()
		return
	var parts = rules.answered_tiles.map(func(tile_index): return rules.current.tiles[tile_index].text)
	word_sign.show_prompt(rules.current, rules.typed)
	word_sign.show_built(rules.current, parts)
	board.set_selection(-1)
	phase = Phase.IDLE

func on_tick() -> void:
	if phase == Phase.PANEL and is_top_screen():
		_close_mat()
	board.tick()
	if _queued_line != "" and phase == Phase.IDLE and not sound_channel().is_playing():
		var line = _queued_line
		_queued_line = ""
		play_speech(line)

func on_hotspot(spot_name: String) -> void:
	if phase != Phase.IDLE:
		return
	_queued_line = ""
	if spot_name == SIGN_SPOT:
		_speak_sign()
	elif spot_name == MAT_SPOT:
		_open_control_panel()
	elif spot_name.begins_with(TILE_SPOT_PREFIX):
		_pick(spot_name.trim_prefix(TILE_SPOT_PREFIX).to_int())

func on_key(keycode: Key) -> void:
	if phase != Phase.IDLE:
		return
	_queued_line = ""
	if keycode == KEY_ESCAPE:
		_leave()
	elif rules.level == Rr2WordMineRules.TYPING_LEVEL:
		_type_key(keycode)
	elif ARROWS.has(keycode):
		board.set_selection(rules.move_selection(ARROWS[keycode]))
	elif _is_enter(keycode) and rules.selected_tile >= 0:
		_pick(rules.selected_tile)

func _build_play() -> void:
	var session = module.session
	var profile_name = session.active_profile
	var level = module.level(ACTIVITY)
	rules = Rr2WordMineRules.create(level, module.words(), stage.random)
	var complete = session.activity_flags(profile_name, ACTIVITY, level) & LEVEL_COMPLETE_FLAG != 0
	rules.load_progress(session.correct_count(profile_name, ACTIVITY, level), session.try_count(profile_name, ACTIVITY, level), session.item_count(profile_name, ACTIVITY, level), session.gem_count(profile_name, ACTIVITY, level), complete)
	board = Rr2WordMineBoard.create(self, level)
	word_sign = Rr2WordMineSign.create(self, level)
	board.show_counts(rules.item_count, rules.gem_count)
	_add_hotspots()
	_start_round()

func _rebuild() -> void:
	board.release()
	release_owned_nodes()
	word_sign = null
	hotspots.clear()
	_queued_line = ""
	_build_play()

func _add_hotspots() -> void:
	if rules.level != Rr2WordMineRules.TYPING_LEVEL:
		for ii in Rr2WordMineRules.TILE_COUNT:
			hotspots.add_rect(TILE_SPOT_PREFIX + str(ii), Rr2Assets.WORD_MINE_TILE_RECTS[ii])
	hotspots.add_rect(SIGN_SPOT, Rr2Assets.WORD_MINE_SIGN_SPOT)
	hotspots.add_rect(MAT_SPOT, Rr2Assets.PANEL_ACTIVITY_OPEN_SPOTS[Rr2Assets.Activity.WORD_MINE])

func _start_round() -> void:
	if rules.new_round() == null:
		push_error("Rr2WordMineScreen: the word tables cannot fill a round at level " + str(rules.level))
		_leave()
		return
	_show_round()
	phase = Phase.IDLE

func _show_round() -> void:
	board.show_round(rules.current)
	word_sign.show_round(rules.current)

func _pick(tile_index: int) -> void:
	var remembered_tile = rules.selected_tile
	var outcome = rules.pick(tile_index)
	if outcome != Rr2WordMineRules.Outcome.IGNORED:
		_resolve(tile_index, outcome, remembered_tile)

func _resolve(tile_index: int, outcome: Rr2WordMineRules.Outcome, remembered_tile: int) -> void:
	phase = Phase.RESOLVING
	save_progress()
	_resolution.run(tile_index, outcome, remembered_tile)

func _type_key(keycode: Key) -> void:
	if _is_enter(keycode):
		_submit()
		return
	var changed = false
	if keycode == KEY_BACKSPACE:
		changed = rules.erase_letter()
	elif keycode >= KEY_A and keycode <= KEY_Z:
		changed = rules.type_letter(char(keycode))
	if not changed:
		return
	play_effect(Rr2Assets.WORD_MINE_TYPING_SOUND)
	word_sign.show_prompt(rules.current, rules.typed)
	board.set_selection(rules.selected_tile)

func _submit() -> void:
	match rules.submit():
		Rr2WordMineRules.Outcome.SKIPPED:
			_show_round()
			save_progress()
		Rr2WordMineRules.Outcome.WRONG:
			play_effect(Rr2Assets.WORD_MINE_TYPING_SOUND)
			word_sign.show_prompt(rules.current, rules.typed)
			board.set_selection(-1)
			save_progress()
		Rr2WordMineRules.Outcome.CORRECT:
			_resolve(rules.answered_tiles.back(), Rr2WordMineRules.Outcome.CORRECT, -1)

func _speak_sign() -> void:
	var target = rules.current.target_index
	if rules.level == Rr2WordMineRules.COMPOUND_LEVEL:
		play_speech(_pair_line(target, 1 if rules.current.blank_first else 0))
		_queued_line = _pair_line(target, COMPOUND_SOUND)
		return
	board.set_head(SIGN_HEAD_TRACK)
	if rules.level == Rr2WordMineRules.TYPING_LEVEL:
		play_speech(Rr2Assets.word_mine_record_sound(rules.level, module.words().patterns()[target].sound_id))
	else:
		play_speech(_record_line(target, 0))

func _pair_line(pair_index: int, part: int) -> String:
	return Rr2Assets.word_mine_sound(Rr2Assets.WORD_MINE_PAIR_SOUNDS[pair_index][part])

func _record_line(group_index: int, record_index: int) -> String:
	var record = module.words().family_words(rules.level, group_index)[record_index]
	return Rr2Assets.word_mine_record_sound(rules.level, record.sound_id)

func _open_control_panel() -> void:
	phase = Phase.OPENING_PANEL
	stop_sound()
	board.show_idle_head(MAT_HEAD_TRACK)
	board.mat.layer = Rr2Assets.WORD_MINE_MAT_PLAYING_LAYER
	board.mat.play(Rr2Assets.SheetTrack.FIRST)
	if not await sequence.until_held(board.mat):
		return
	phase = Phase.PANEL
	module.open_control_panel(ACTIVITY)

func _close_mat() -> void:
	board.mat.layer = Rr2Assets.WORD_MINE_MAT_LAYER
	board.mat.show_still(Rr2Assets.SheetTrack.FIRST)
	board.set_head(Rr2Assets.SheetTrack.FIRST)
	phase = Phase.IDLE

func _leave() -> void:
	phase = Phase.LEAVING
	stop_sound()
	module.show_main_menu()

func _clear_lesson_heard(level: int) -> void:
	var session = module.session
	var flags = session.activity_flags(session.active_profile, ACTIVITY, level)
	session.set_activity_flags(session.active_profile, ACTIVITY, level, flags & ~LESSON_HEARD_FLAG)

func _play(key: String, category: TlcSoundChannel.Category) -> void:
	var channel: TlcSoundChannel = sound_channel()
	if channel == null or channel.is_category_muted(category):
		return
	channel.stop()
	channel.play(key, LINE_PRIORITY, category)

func _is_enter(keycode: Key) -> bool:
	return keycode == KEY_ENTER or keycode == KEY_KP_ENTER
