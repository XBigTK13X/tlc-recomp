class_name Rr2WordMineResolution
extends RefCounted

const FAMILY_PICK_HEAD_TRACK = 1
const WRONG_BODY_TRACK = 0
const PICK_BODY_TRACKS = [3, 1]
const CHEER_BODY_TRACKS = [0, 3, 1]
const ANSWER_CART_BODY_TRACK = 5
const FULL_GOLD_BODY_TRACK = 1
const SOUND_POSE = 0
const WIPE_TICKS = 10

var screen: Rr2WordMineScreen

static func create(resolution_screen: Rr2WordMineScreen) -> Rr2WordMineResolution:
	var resolution = Rr2WordMineResolution.new()
	resolution.screen = resolution_screen
	return resolution

func run(tile_index: int, outcome: Rr2WordMineRules.Outcome, remembered_tile: int) -> void:
	var correct = outcome == Rr2WordMineRules.Outcome.CORRECT
	if not await _send_cart(tile_index, correct):
		return
	if correct:
		await _resolve_correct(tile_index)
	else:
		await _resolve_wrong(tile_index, remembered_tile)

func _send_cart(tile_index: int, correct: bool) -> bool:
	var board = screen.board
	board.set_selection(-1)
	board.set_body(_any(PICK_BODY_TRACKS) if correct else WRONG_BODY_TRACK)
	if screen.rules.level != Rr2WordMineRules.TYPING_LEVEL:
		board.set_head(_pick_head_track(tile_index))
		screen.play_speech(screen.pick_line(screen.rules.current.tiles[tile_index]))
	if not await screen.sequence.until_sound_idle():
		return false
	if correct:
		board.set_body(_any(CHEER_BODY_TRACKS))
	var cart = board.send_tile(tile_index)
	screen.play_effect(Rr2Assets.WORD_MINE_CART_LEAVES_SOUND)
	if not await screen.sequence.until_held(cart):
		return false
	cart.hide_actor()
	return true

func _resolve_wrong(tile_index: int, remembered_tile: int) -> void:
	var board = screen.board
	board.level_cover.show_still(Rr2Assets.SheetTrack.FIRST)
	board.wrong_cart.play(Rr2Assets.SheetTrack.FIRST)
	screen.play_effect(Rr2Assets.WORD_MINE_WRONG_CART_SOUND)
	if not await screen.sequence.until_finished(board.wrong_cart):
		return
	board.level_cover.hide_actor()
	screen.play_effect(Rr2Assets.WORD_MINE_WRONG_CART_END_SOUND)
	board.play_tile_burst(tile_index)
	if not await screen.sequence.until_sound_idle():
		return
	board.set_selection(screen.rules.restore_selection(remembered_tile))
	screen.finish_resolution()

func _resolve_correct(tile_index: int) -> void:
	var board = screen.board
	if not await send_answer_cart():
		return
	var tile = screen.rules.current.tiles[tile_index]
	screen.word_sign.show_filled(screen.rules.current, tile.text)
	if screen.rules.level != Rr2WordMineRules.TYPING_LEVEL:
		screen.head_list.start(_answer_head_list())
		screen.play_speech(screen.answer_line(tile))
	if not await screen.sequence.until_sound_idle():
		return
	if not await screen.sequence.until(func(): return not screen.head_list.running):
		return
	if screen.rules.reward_due():
		await _praise_and_reward(tile_index)
	else:
		await _small_reaction(tile_index)

func _small_reaction(tile_index: int) -> void:
	var board = screen.board
	var pose_index = _roll(board.poses.size())
	var pose = board.show_pose(pose_index)
	if pose_index == SOUND_POSE:
		screen.play_effect(Rr2Assets.WORD_MINE_REACTION_SOUND)
	board.play_tile_burst(tile_index)
	if not await screen.sequence.until_sound_idle():
		return
	if not await screen.sequence.until_held(pose):
		return
	screen.finish_correct_answer()

func _praise_and_reward(tile_index: int) -> void:
	screen.board.set_body(_any(CHEER_BODY_TRACKS))
	if not await screen.praise.run(tile_index):
		return
	var gem_index = screen.rules.gem_count
	var item_index = screen.rules.item_count
	var gold_is_full = screen.rules.add_item()
	var level_finished = gold_is_full and screen.rules.convert_items_to_gem()
	screen.save_progress()
	screen.board.add_gold(item_index)
	screen.play_effect(Rr2Assets.WORD_MINE_GOLD_SOUND)
	if not await _until_sparkles_hidden():
		return
	if gold_is_full:
		if not await _turn_gold_into_gem(gem_index):
			return
		if level_finished:
			await _finish_level()
			return
	if await wipe(WIPE_TICKS):
		screen.finish_correct_answer()

func _turn_gold_into_gem(gem_index: int) -> bool:
	var board = screen.board
	board.set_body(FULL_GOLD_BODY_TRACK)
	if not await _say(Rr2Assets.WORD_MINE_FULL_GOLD_SPEECH):
		return false
	if gem_index < Rr2WordMineRules.GEMS_PER_LEVEL - 1:
		if not await _say(Rr2Assets.WORD_MINE_NEXT_GEM_SPEECH):
			return false
	var conversion = board.convert_gold()
	if not await screen.sequence.until_finished(conversion):
		return false
	board.add_gem(gem_index)
	screen.play_effect(Rr2Assets.WORD_MINE_GEM_SOUND)
	return await _until_sparkles_hidden()

func _finish_level() -> void:
	screen.board.hide_board()
	screen.word_sign.set_visible(false)
	for line in Rr2Assets.WORD_MINE_LEVEL_FINISHED_SPEECH[screen.rules.level]:
		if not await _say(line):
			return
	screen.advance_level()

func send_answer_cart() -> bool:
	screen.board.answer_cart.play(Rr2Assets.SheetTrack.FIRST)
	screen.play_effect(Rr2Assets.WORD_MINE_ANSWER_CART_SOUND)
	screen.board.set_body(ANSWER_CART_BODY_TRACK)
	if not await screen.sequence.until_finished(screen.board.answer_cart):
		return false
	return await screen.sequence.until_sound_idle()

func wipe(ticks: int) -> bool:
	screen.board.set_scene_visible(false)
	screen.word_sign.set_visible(false)
	if not await screen.sequence.wait_ticks(ticks):
		return false
	screen.board.set_scene_visible(true)
	screen.word_sign.set_visible(true)
	return true

func _pick_head_track(tile_index: int) -> int:
	if screen.rules.level != Rr2WordMineRules.COMPOUND_LEVEL:
		return FAMILY_PICK_HEAD_TRACK
	var string_index = screen.rules.current.tiles[tile_index].source_record
	return Rr2WordMineScripts.PAIR_MOUTHS[string_index / 2][string_index % 2]

func _answer_head_list() -> Array:
	if screen.rules.level != Rr2WordMineRules.COMPOUND_LEVEL:
		return Rr2WordMineScripts.FAMILY_ANSWER_LIST
	return Rr2WordMineScripts.PAIR_MOUTHS[screen.rules.current.target_index].slice(2)

func _say(line: String) -> bool:
	screen.play_speech(line)
	return await screen.sequence.until_sound_idle()

func _until_sparkles_hidden() -> bool:
	if not await screen.sequence.until(screen.board.are_sparkles_hidden):
		return false
	return await screen.sequence.until_sound_idle()

func _any(tracks: Array) -> int:
	return tracks[_roll(tracks.size())]

func _roll(count: int) -> int:
	return screen.stage.random.randi_range(0, count - 1)
