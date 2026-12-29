extends Rr1Screen

enum PlayState { ACCEPT_FIRST, OPENING_FIRST, ACCEPT_SECOND, OPENING_SECOND, RESOLVING, CELEBRATING, TALKING }

const MAT_LAYER = 6
const BODY_LAYER = 6
const HEAD_LAYER = 7
const PRIZE_LAYER = 6
const CARD_PRIORITY = 0
const PRAISE_PRIORITY = 0
const PRIZE_SOUND_PRIORITY = 10
const MISMATCH_DELAY_TICKS = 20
const PRIZE_THAT_HIDES_MAT = 2
const RABBIT_SPOT = "rabbit"
const RABBIT_HOTSPOT = Rect2i(31, 1, 85, 121)
const MAT_SPOT = "mat"
const MAT_HOTSPOT = Rect2i(403, 20, 72, 102)
const DOOR_SPOT_PREFIX = "door_"

var group_index = Rr1Words.NO_GROUP
var rules: MatchRules = null
var board: MatchBoard = null
var mat: TlcActor = null
var body: TlcActor = null
var head: TlcActor = null
var prize: TlcActor = null
var prize_choice = -1
var play_state = PlayState.ACCEPT_FIRST
var deal_count = 0
var _help_requested = false

static func door_spot(slot: int) -> String:
	return DOOR_SPOT_PREFIX + str(slot)

func enter() -> void:
	show_scene(Rr1Assets.MATCH_PALETTE, Rr1Assets.MATCH_BACKGROUND)
	board = MatchBoard.create(self)
	for slot in MatchRules.SLOT_COUNT:
		hotspots.add_rect(door_spot(slot), MatchBoard.door_rect(slot))
	hotspots.add_rect(RABBIT_SPOT, RABBIT_HOTSPOT)
	hotspots.add_rect(MAT_SPOT, MAT_HOTSPOT)
	mat = create_placed_actor(Rr1Assets.MATCH_MAT, MAT_LAYER, Rr1Assets.MATCH_MAT_POSITION)
	mat.show_still(Rr1Assets.SheetTrack.FIRST)
	head = create_placed_actor(Rr1Assets.MATCH_RABBIT_TALKING_HEAD, HEAD_LAYER, Rr1Assets.MATCH_RABBIT_TALKING_HEAD_POSITION)
	head.reset_when_sound_idle = true
	_deal(group_index)
	_accept(PlayState.ACCEPT_FIRST)

func exit() -> void:
	stop_sound()

func control_panel_context() -> String:
	return Rr1Module.MATCH_ACTIVITY

func play_help() -> void:
	_help_requested = true

func dealt_cards() -> Array[MatchCard]:
	return rules.cards

func is_accepting() -> bool:
	return play_state == PlayState.ACCEPT_FIRST or play_state == PlayState.ACCEPT_SECOND

func on_tick() -> void:
	if not is_top_screen() or not is_accepting():
		return
	if module.match_level() != rules.level:
		_change_level()
	elif word_group_changed():
		_change_word_group()
	elif _help_requested:
		_help_requested = false
		_play_hint(true)

func options_spot() -> String:
	return MAT_SPOT

func can_toggle_options() -> bool:
	return super() and is_accepting()

func on_hotspot(spot_name: String) -> void:
	if not is_accepting():
		return
	if spot_name.begins_with(DOOR_SPOT_PREFIX):
		var slot = int(spot_name.trim_prefix(DOOR_SPOT_PREFIX))
		if play_state == PlayState.ACCEPT_FIRST:
			_take_first(slot)
		else:
			_take_second(slot)
	elif spot_name == RABBIT_SPOT:
		_play_hint(false)
	elif spot_name == MAT_SPOT:
		module.open_control_panel(Rr1Module.MATCH_ACTIVITY)

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		module.show_station_hub()
	elif keycode == KEY_F1 and is_accepting():
		play_help()

func _accept(state: PlayState) -> void:
	play_state = state
	hotspots.set_enabled(RABBIT_SPOT, true)
	hotspots.set_enabled(MAT_SPOT, true)
	hotspots.input_locked = false

func _lock(state: PlayState) -> void:
	play_state = state
	hotspots.set_enabled(RABBIT_SPOT, false)
	hotspots.set_enabled(MAT_SPOT, false)
	hotspots.input_locked = true

func _deal(requested_group: int) -> void:
	var words = module.words()
	dealt_group = requested_group if requested_group >= 0 and requested_group < words.group_count() else words.random_group(stage.random)
	chosen_group = dealt_group
	rules = MatchRules.start_round(module.match_level(), words.group(dealt_group), stage.random)
	board.deal(rules)
	deal_count += 1
	for slot in MatchRules.SLOT_COUNT:
		hotspots.set_enabled(door_spot(slot), rules.card_at(slot) != null)
	if body == null:
		body = create_placed_actor(Rr1Assets.MATCH_RABBIT_BODY, BODY_LAYER, Rr1Assets.MATCH_RABBIT_BODY_POSITION)
		body.show_still(Rr1Assets.SheetTrack.FIRST)
	if not head.is_active():
		head.play(head.track_index)

func _take_first(slot: int) -> void:
	if not rules.open(slot):
		return
	_lock(PlayState.OPENING_FIRST)
	if await _reveal(slot, 0):
		_accept(PlayState.ACCEPT_SECOND)

func _take_second(slot: int) -> void:
	if not rules.open(slot):
		return
	_lock(PlayState.OPENING_SECOND)
	if await _reveal(slot, 1):
		await _resolve()

func _reveal(slot: int, opener: int) -> bool:
	board.open(slot, opener)
	hotspots.buffers_click_while_locked = false
	if not await sequence.until_held(board.door(slot)):
		return false
	hotspots.discard_buffered_click()
	hotspots.buffers_click_while_locked = opener == 1
	head.select_track(Rr1Assets.MatchRabbitHeadTrack.CARD_WORD)
	var channel = sound_channel()
	if channel != null:
		channel.play(MatchRules.card_sound(rules.card_at(slot), rules.level), CARD_PRIORITY, TlcSoundChannel.Category.SPEECH)
	head.resume()
	return await sequence.until_sound_idle()

func _resolve() -> void:
	play_state = PlayState.RESOLVING
	var first_slot = rules.opened[0]
	var second_slot = rules.opened[1]
	var waited = false
	if rules.opened_pair_matches():
		board.animate_picture(first_slot)
		board.animate_picture(second_slot)
		waited = await sequence.until(func(): return _has_buffered_click() or not (board.is_picture_playing(first_slot) or board.is_picture_playing(second_slot)))
	else:
		waited = await sequence.wait_ticks_unless(MISMATCH_DELAY_TICKS, _has_buffered_click)
	if not waited:
		return
	stop_sound()
	hotspots.buffers_click_while_locked = false
	if rules.resolve():
		for slot in [first_slot, second_slot]:
			board.remove(slot)
			hotspots.set_enabled(door_spot(slot), false)
	else:
		board.close(first_slot)
		board.close(second_slot)
	if rules.is_round_complete():
		hotspots.discard_buffered_click()
		await _celebrate()
		return
	_accept(PlayState.ACCEPT_FIRST)

func _has_buffered_click() -> bool:
	return hotspots.buffered_click() != ""

func _celebrate() -> void:
	_lock(PlayState.CELEBRATING)
	var channel = sound_channel()
	if channel != null:
		channel.play(Rr1Assets.MATCH_PRAISE[stage.random.randi_range(0, Rr1Assets.MATCH_PRAISE.size() - 1)], PRAISE_PRIORITY, TlcSoundChannel.Category.SPEECH)
	head.resume()
	if not await sequence.until_sound_idle():
		return
	head.hide_actor()
	release_actor(body)
	body = null
	prize_choice = stage.random.randi_range(0, Rr1Assets.MATCH_PRIZES.size() - 1)
	if prize_choice == PRIZE_THAT_HIDES_MAT:
		mat.hide_actor()
	prize = create_placed_actor(Rr1Assets.MATCH_PRIZES[prize_choice], PRIZE_LAYER, Vector2i.ZERO)
	prize.screen_callback.connect(_on_prize_callback)
	prize.play(Rr1Assets.SheetTrack.FIRST)
	if not await sequence.until_held(prize):
		return
	release_actor(prize)
	prize = null
	mat.show_still(Rr1Assets.SheetTrack.FIRST)
	_deal(Rr1Words.NO_GROUP)
	_accept(PlayState.ACCEPT_FIRST)

func _on_prize_callback(code: int, _event: TlcAnimationEvent) -> void:
	if code == Rr1Assets.MATCH_CALLBACK_STOP_SOUND:
		stop_sound()
		return
	if code > Rr1Assets.MATCH_CALLBACK_PRIZE_SOUND_FIRST or code < Rr1Assets.MATCH_CALLBACK_PRIZE_SOUND_LAST:
		return
	var sounds: Array = Rr1Assets.MATCH_PRIZE_SOUNDS[prize_choice]
	var sound_index = Rr1Assets.MATCH_CALLBACK_PRIZE_SOUND_FIRST - code
	var channel = sound_channel()
	if sound_index < sounds.size() and channel != null:
		channel.play(sounds[sound_index], PRIZE_SOUND_PRIORITY, TlcSoundChannel.Category.SPEECH)

func _play_hint(opens_pair: bool) -> void:
	var resume_state = play_state
	_lock(PlayState.TALKING)
	start_line(Rr1Assets.MATCH_LEVEL_HINTS[rules.level - 1])
	head.resume()
	if not await sequence.until_sound_idle():
		return
	if not opens_pair:
		_accept(resume_state)
		return
	if resume_state == PlayState.ACCEPT_FIRST:
		var first_slot = rules.hint_first_slot()
		if not rules.open(first_slot):
			_accept(resume_state)
			return
		play_state = PlayState.OPENING_FIRST
		if not await _reveal(first_slot, 0):
			return
	var partner_slot = rules.hint_partner_slot()
	if not rules.open(partner_slot):
		_accept(PlayState.ACCEPT_SECOND)
		return
	play_state = PlayState.OPENING_SECOND
	if await _reveal(partner_slot, 1):
		await _resolve()

func _change_word_group() -> void:
	mat.show_still(Rr1Assets.SheetTrack.FIRST)
	_deal(chosen_group)
	_accept(PlayState.ACCEPT_FIRST)

func _change_level() -> void:
	_lock(PlayState.TALKING)
	mat.show_still(Rr1Assets.SheetTrack.FIRST)
	_deal(chosen_group if word_group_changed() else Rr1Words.NO_GROUP)
	start_line(Rr1Assets.MATCH_LEVEL_INSTRUCTIONS[rules.level - 1])
	head.resume()
	if not await sequence.until_sound_idle():
		return
	_accept(PlayState.ACCEPT_FIRST)
