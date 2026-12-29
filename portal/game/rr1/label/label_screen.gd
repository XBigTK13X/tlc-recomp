extends Rr1Screen

enum PlayState { STARTING, INTRODUCING_WORDS, ACCEPTING, FETCHING, PAINTING, CHECKING, FINISHING_WORD, CELEBRATING, TALKING }

const MAT_LAYER = 5
const MARKER_LAYER = 5
const CELEBRATION_LAYER = 25
const RETRY_HIGHLIGHT_LAYER = 10
const ENTRY_MARKER_PRIORITY = 10
const ROUND_MARKER_PRIORITY = 5
const HIGHLIGHT_SOUND_PRIORITY = 5
const PICKUP_SOUND_PRIORITY = 10
const CELEBRATION_SOUND_PRIORITY = 10
const WRONG_LETTER_TICKS = 10
const LAST_CRATE = 2
const NONE = LabelRules.NONE
const MONITOR_SPOT_PREFIX = "monitor_"
const SLOT_SPOT_PREFIX = "slot_"
const CAN_SPOT_PREFIX = "can_"
const DOG_SPOT = "dog"
const MAT_SPOT = "mat"
const SKIP_SPOT = "skip"

var entered_from_hub = true
var entered_from_demo = false
var group_index = Rr1Words.NO_GROUP
var rules: LabelRules = null
var board: LabelBoard = null
var rabbit: LabelRabbit = null
var introduction: LabelWordIntroduction = null
var mat: TlcActor = null
var marker: TlcActor = null
var celebration: TlcActor = null
var play_state = PlayState.STARTING
var round_count = 0
var focused_word = NONE
var focused_letter = NONE
var held_can = NONE
var held_letter = ""
var previous_wrong_word = NONE
var help_used = false
var _help_requested = false

static func slot_spot(word_index: int, letter_index: int) -> String:
	return SLOT_SPOT_PREFIX + str(word_index) + "_" + str(letter_index)

static func can_spot(can_index: int) -> String:
	return CAN_SPOT_PREFIX + str(can_index)

static func monitor_spot(word_index: int) -> String:
	return MONITOR_SPOT_PREFIX + str(word_index)

func enter() -> void:
	show_scene(Rr1Assets.LABEL_PALETTE, Rr1Assets.LABEL_BACKGROUND)
	board = LabelBoard.create(self)
	rabbit = LabelRabbit.create(self)
	rabbit.can_taken.connect(_on_can_taken)
	rabbit.letter_painted.connect(_on_letter_painted)
	introduction = LabelWordIntroduction.create(self, board, rabbit)
	mat = create_actor(Rr1Assets.LABEL_MAT, MAT_LAYER)
	mat.show_still(Rr1Assets.SheetTrack.FIRST)
	for word_index in LabelRules.WORD_COUNT:
		hotspots.add_rect(monitor_spot(word_index), LabelBoard.monitor_rect(word_index))
		for letter_index in LabelRules.LETTER_COUNT:
			hotspots.add_rect(slot_spot(word_index, letter_index), LabelBoard.slot_rect(word_index, letter_index))
	for can_index in LabelRules.LARGE_CAN_COUNT:
		hotspots.add_rect(can_spot(can_index), LabelBoard.can_rect(can_index))
	hotspots.add_rect(DOG_SPOT, Rr1Assets.LABEL_DOG_HOTSPOT)
	hotspots.add_rect(MAT_SPOT, Rr1Assets.LABEL_MAT_HOTSPOT)
	hotspots.add_rect(SKIP_SPOT, FULL_SCREEN)
	hotspots.set_enabled(SKIP_SPOT, false)
	_lock(PlayState.STARTING)
	start_script(_run_entry)

func exit() -> void:
	stop_sound()

func control_panel_context() -> String:
	return Rr1Module.LABEL_ACTIVITY

func play_help() -> void:
	_help_requested = true

func is_accepting() -> bool:
	return play_state == PlayState.ACCEPTING

func on_tick() -> void:
	if not is_top_screen() or not is_accepting():
		return
	if module.label_level() != rules.level:
		_new_round(chosen_group if word_group_changed() else group_index, true, ROUND_MARKER_PRIORITY)
	elif word_group_changed():
		_new_round(chosen_group, false, ROUND_MARKER_PRIORITY)
	elif _help_requested:
		_help_requested = false
		_help()

func options_spot() -> String:
	return MAT_SPOT

func can_toggle_options() -> bool:
	return super() and is_accepting()

func on_hotspot(spot_name: String) -> void:
	if play_state == PlayState.INTRODUCING_WORDS:
		if spot_name == SKIP_SPOT:
			introduction.skip_requested = true
		return
	if not is_accepting():
		return
	if spot_name.begins_with(SLOT_SPOT_PREFIX):
		var parts = spot_name.trim_prefix(SLOT_SPOT_PREFIX).split("_")
		_focus_slot(int(parts[0]), int(parts[1]))
	elif spot_name.begins_with(CAN_SPOT_PREFIX):
		_take_can(int(spot_name.trim_prefix(CAN_SPOT_PREFIX)))
	elif spot_name.begins_with(MONITOR_SPOT_PREFIX):
		_say_monitor_word(int(spot_name.trim_prefix(MONITOR_SPOT_PREFIX)))
	elif spot_name == DOG_SPOT:
		_say_hints_and_resume()
	elif spot_name == MAT_SPOT:
		module.open_control_panel(Rr1Module.LABEL_ACTIVITY)

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		module.show_station_hub()
	elif keycode == KEY_F1 and is_accepting():
		play_help()

func _run_entry() -> void:
	if entered_from_hub:
		if not await say_line(Rr1Assets.LABEL_ENTRY_LINES[stage.random.randi_range(0, Rr1Assets.LABEL_ENTRY_LINES.size() - 1)]):
			return
		if not await say_line(Rr1Assets.LABEL_ENTRY_FOLLOW_UP_LINE):
			return
	_new_round(group_index, not entered_from_demo, ENTRY_MARKER_PRIORITY)

func _lock(state: PlayState) -> void:
	play_state = state
	hotspots.input_locked = true

func _accept() -> void:
	play_state = PlayState.ACCEPTING
	rabbit.hide_dog()
	hotspots.set_enabled(SKIP_SPOT, false)
	hotspots.input_locked = false

func _clear_selection() -> void:
	focused_word = NONE
	focused_letter = NONE
	held_can = NONE
	held_letter = ""

func _effect(key: String, priority: int) -> void:
	var channel = sound_channel()
	if channel != null:
		channel.play(key, priority, TlcSoundChannel.Category.EFFECT)

func _dog_say(key: String) -> bool:
	start_line(key)
	rabbit.talk()
	return await sequence.until_sound_idle()

func _new_round(requested_group: int, with_instructions: bool, marker_priority: int) -> void:
	group_index = requested_group
	_lock(PlayState.STARTING)
	stop_sound()
	_clear_selection()
	previous_wrong_word = NONE
	help_used = false
	release_actor(celebration)
	celebration = null
	var words = module.words()
	dealt_group = requested_group if requested_group >= 0 and requested_group < words.group_count() else words.random_group(stage.random)
	chosen_group = dealt_group
	rules = LabelRules.deal(module.label_level(), words.group(dealt_group), stage.random)
	round_count += 1
	rabbit.set_paint_color(rules.paint_color)
	rabbit.reset_round()
	board.deal(rules, true)
	hotspots.set_rect(DOG_SPOT, rabbit.dog_hotspot)
	for can_index in LabelRules.LARGE_CAN_COUNT:
		hotspots.set_enabled(can_spot(can_index), can_index < rules.can_count())
	release_actor(marker)
	marker = create_actor(Rr1Assets.LABEL_ROUND_MARKER, MARKER_LAYER)
	marker.play(Rr1Assets.SheetTrack.FIRST)
	_effect(Rr1Assets.LABEL_ROUND_MARKER_SOUND, marker_priority)
	if not await sequence.until_held(board.crate(LAST_CRATE)):
		return
	release_actor(marker)
	marker = null
	stop_sound()
	board.show_pictures()
	board.set_crate_letters_visible(true)
	if with_instructions:
		if not await _dog_say(Rr1Assets.LABEL_LEVEL_INSTRUCTIONS[rules.level - 1]):
			return
		if not await _say_hints():
			return
	if not await _introduce_words():
		return
	_accept()

func _introduce_words() -> bool:
	play_state = PlayState.INTRODUCING_WORDS
	hotspots.set_enabled(SKIP_SPOT, true)
	hotspots.input_locked = false
	if not await introduction.run(rules):
		return false
	hotspots.input_locked = true
	hotspots.set_enabled(SKIP_SPOT, false)
	return true

func _say_hints() -> bool:
	for line in Rr1Assets.LABEL_LEVEL_HINTS[rules.level - 1]:
		if not await _dog_say(line):
			return false
	rabbit.hide_dog()
	return true

func _say_hints_and_resume() -> void:
	_lock(PlayState.TALKING)
	if not await _say_hints():
		return
	await _resume_selection()

func _resume_selection() -> void:
	if held_can != NONE and focused_word != NONE:
		await _paint()
		return
	_accept()

func _say_monitor_word(word_index: int) -> void:
	_lock(PlayState.TALKING)
	if not await say_line(Rr1Words.spoken_word(rules.records[word_index])):
		return
	_accept()

func _focus_slot(word_index: int, letter_index: int) -> void:
	if not rules.is_open_slot(word_index, letter_index) or (word_index == focused_word and letter_index == focused_letter):
		return
	_select_slot(word_index, letter_index, held_can == NONE)
	if held_can != NONE:
		await _paint()

func _select_slot(word_index: int, letter_index: int, shows_cursor: bool) -> void:
	if shows_cursor:
		board.show_cursor(word_index, letter_index)
	if word_index != focused_word:
		board.show_crate_highlight(word_index)
		_effect(Rr1Assets.LABEL_HIGHLIGHT_SOUND, HIGHLIGHT_SOUND_PRIORITY)
	focused_word = word_index
	focused_letter = letter_index

func _take_can(can_index: int) -> void:
	if board.can_text(can_index) == LabelRules.EMPTY_CAN:
		return
	_clear_help()
	_lock(PlayState.FETCHING)
	if held_can == NONE:
		held_can = can_index
		held_letter = board.can_text(can_index)
		var walker = rabbit.walk_to_can(can_index)
		if can_index < Rr1Assets.LABEL_CANS_WITH_WALK_SOUND:
			_effect(Rr1Assets.LABEL_CAN_PICKUP_SOUND, PICKUP_SOUND_PRIORITY)
		if not await sequence.until_held(walker):
			return
		rabbit.stand_where_carry_ended()
	else:
		board.set_can_text(held_can, held_letter)
		rabbit.move_standing_to_can(can_index)
		held_can = can_index
		held_letter = board.can_text(can_index)
	hotspots.set_rect(DOG_SPOT, rabbit.dog_hotspot)
	if not await say_line(Rr1Assets.letter_name(held_letter)):
		return
	var reacher = rabbit.reach_into_can(can_index)
	if not await sequence.until_held(reacher):
		return
	if focused_word == NONE:
		_accept()
		return
	await _paint()

func _on_can_taken() -> void:
	board.set_can_text(held_can, LabelRules.EMPTY_CAN)

func _on_letter_painted() -> void:
	board.set_slot_text(focused_word, focused_letter, held_letter)

func _paint() -> void:
	_lock(PlayState.PAINTING)
	_clear_help()
	board.hide_cursor()
	var word_index = focused_word
	var letter_index = focused_letter
	var climber = rabbit.climb(held_can, word_index)
	_effect(Rr1Assets.LABEL_CAN_PICKUP_SOUND, PICKUP_SOUND_PRIORITY)
	if not await sequence.until_held(climber):
		return
	stop_sound()
	var arm = rabbit.paint(word_index)
	if not await sequence.until_held(arm):
		return
	rabbit.finish_painting()
	hotspots.set_rect(DOG_SPOT, rabbit.dog_hotspot)
	await _check(word_index, letter_index)

func _check(word_index: int, letter_index: int) -> void:
	_lock(PlayState.CHECKING)
	var result = rules.place(held_can, word_index, letter_index)
	if result == LabelRules.PlacementResult.CORRECT:
		previous_wrong_word = NONE
		board.refresh_slot(word_index, letter_index)
		if rules.is_word_complete(word_index):
			if not await _finish_word(word_index):
				return
			if rules.is_round_complete():
				await _celebrate()
				return
		_clear_selection()
		_accept()
		return
	if result == LabelRules.PlacementResult.WRONG:
		start_line(Rr1Assets.LABEL_WRONG_LETTER_LINES[stage.random.randi_range(0, Rr1Assets.LABEL_WRONG_LETTER_LINES.size() - 1)])
		if not await sequence.wait_ticks(WRONG_LETTER_TICKS):
			return
		stop_sound()
		board.set_can_text(held_can, held_letter)
	board.refresh_slot(word_index, letter_index)
	board.hide_crate_highlight()
	var same_crate = previous_wrong_word == word_index
	previous_wrong_word = word_index
	_clear_selection()
	if same_crate:
		board.show_monitor_highlight(word_index, RETRY_HIGHLIGHT_LAYER)
		if not await _dog_say(Rr1Assets.LABEL_SAME_CRATE_LINE):
			return
		board.hide_monitor_highlight()
	_accept()

func _finish_word(word_index: int) -> bool:
	play_state = PlayState.FINISHING_WORD
	board.hide_crate_highlight()
	if not await say_line(Rr1Words.spoken_word(rules.records[word_index])):
		return false
	var picture = board.animate_picture(word_index)
	if picture != null and not await sequence.until_held(picture):
		return false
	stop_sound()
	return true

func _celebrate() -> void:
	_lock(PlayState.CELEBRATING)
	if not await _dog_say(Rr1Assets.LABEL_ROUND_PRAISE[stage.random.randi_range(0, Rr1Assets.LABEL_ROUND_PRAISE.size() - 1)]):
		return
	rabbit.hide_dog()
	board.release_cans()
	var is_long = rules.level == LabelRules.ALL_BLANKS_LEVEL
	var can_index = Rr1Assets.LABEL_LONG_CELEBRATION_CAN if is_long else Rr1Assets.LABEL_SHORT_CELEBRATION_CAN
	var sound = Rr1Assets.LABEL_CELEBRATION_LONG_SOUND if is_long else Rr1Assets.LABEL_CELEBRATION_SHORT_SOUND
	celebration = create_placed_actor(Rr1Assets.label_celebration(rules.paint_color, is_long), CELEBRATION_LAYER, LabelBoard.can_position(can_index))
	if celebration != null:
		celebration.play(Rr1Assets.SheetTrack.FIRST)
	var channel = sound_channel()
	if not await sequence.until(func(): return _keep_celebration_sound(channel, sound)):
		return
	stop_sound()
	release_actor(celebration)
	celebration = null
	_new_round(Rr1Words.NO_GROUP, false, ROUND_MARKER_PRIORITY)

func _keep_celebration_sound(channel, sound: String) -> bool:
	if celebration == null or not is_instance_valid(celebration) or celebration.state == TlcActor.ActorState.HELD:
		return true
	if channel != null and not channel.is_playing():
		channel.play(sound, CELEBRATION_SOUND_PRIORITY, TlcSoundChannel.Category.EFFECT)
	return false

func _clear_help() -> void:
	board.unlight_can()
	help_used = false

func _help() -> void:
	if help_used:
		return
	help_used = true
	_lock(PlayState.TALKING)
	if focused_word != NONE and held_can == NONE:
		_light_can_for(focused_word, focused_letter)
	else:
		var slot = Vector2i(NONE, NONE)
		var lights_can = true
		if held_can != NONE and focused_word == NONE:
			slot = rules.first_open_slot_for(held_letter)
			lights_can = slot.x == NONE
		if slot.x == NONE:
			slot = rules.first_open_slot()
		if slot.x != NONE:
			_select_slot(slot.x, slot.y, true)
			if lights_can:
				_light_can_for(slot.x, slot.y)
	if not await _say_hints():
		return
	await _resume_selection()

func _light_can_for(word_index: int, letter_index: int) -> void:
	var can_index = rules.hint_can_for_slot(word_index, letter_index)
	if can_index != NONE and board.can_text(can_index) != LabelRules.EMPTY_CAN:
		board.light_can(can_index)
