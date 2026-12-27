class_name RrkCanoeMatchScreen
extends RrkCampScreen

const Outcome = RrkCanoeMatchPick.Outcome
const Category = RrkCanoeMatchRules.Category

const BACK_SPOT = "back"
const GIGGLE_SPOT = "giggle"
const MATTIE_SPOT = "mattie"
const READER_SPOT = "reader"
const LIST_SPOT = "list"
const SUPPLY_LIST_SCREEN = "supplies_list"
const LEVEL_SET_SCREEN = "level_set"
const START_EXCITED_SEQUENCE = "StartExcited"
const TALK_EXCITED_SEQUENCE = "TalkExcited"
const START_UNHAPPY_SEQUENCE = "StartUnhappy"
const TALK_UNHAPPY_SEQUENCE = "TalkUnhappy"
const WAG_SEQUENCE = "TailWag"
const ITEM_PREFIX = "Item"
const SUPPLIES_PER_PICTURE_SET = 3
const IDLE_DRAWS = 4
const PATH_SCREEN = "entrance"
const PRACTICE_SCREEN = "practice"

var path = 1
var rules: RrkCanoeMatchRules = null
var cards: RrkCanoeMatchCards = null
var reward: RrkCanoeMatchReward = null
var mattie: RrkCanoeMatchTalker = null
var reader: RrkCanoeMatchTalker = null
var supplies: RrkAnimationPlayer = null
var poem: RrkAnimationPlayer = null
var rng = RandomNumberGenerator.new()
var locked = false
var leaving = false
var board_done = false
var effect_handle = TlcSoundPool.NO_HANDLE
var correct_handle = TlcSoundPool.NO_HANDLE
var giggle_handle = TlcSoundPool.NO_HANDLE
var idle_elapsed = 0
var _correct_cells: Array[int] = []
var _frozen = false

func enter() -> void:
	allows_pop = true
	pool = module.host.use_sound_pool()
	pool.finished.connect(_on_sound_finished)
	rng.randomize()
	rules = RrkCanoeMatchRules.new(rng, _table())
	show_scene(RrkAssets.CANOE_MATCH_BACKGROUND, RrkAssets.CANOE_MATCH_BACKGROUND)
	_build_props()
	mattie = _build_talker(RrkAssets.CANOE_MATCH_MATTIE, RrkAssets.CANOE_MATCH_MATTIE_LAYER)
	reader = _build_talker(RrkAssets.CANOE_MATCH_READER, RrkAssets.CANOE_MATCH_READER_LAYER)
	_add_character_spot(READER_SPOT, reader.player)
	_add_character_spot(MATTIE_SPOT, mattie.player)
	cards = RrkCanoeMatchCards.new(self)
	reward = RrkCanoeMatchReward.new(self)
	hotspots.add_rect(BACK_SPOT, RrkAssets.CANOE_MATCH_BACK_REGION)
	spot_cursors[BACK_SPOT] = RrkAssets.CURSOR_ARROW_SOUTHWEST
	hotspots.add_rect(GIGGLE_SPOT, RrkAssets.CANOE_MATCH_GIGGLE_REGION)
	hotspots.bind_key(KEY_ESCAPE, BACK_SPOT)
	refresh_music()
	if session().practice or session().intro_played(path):
		new_round()
	else:
		_introduce()

func exit() -> void:
	if pool != null and pool.finished.is_connected(_on_sound_finished):
		pool.finished.disconnect(_on_sound_finished)
	if mattie != null:
		mattie.stop()
		reader.stop()
	if pool != null:
		pool.stop_all()
	var music = module.host.music_player
	if music != null:
		music.stop()
	free_players()
	cards = null
	reward = null
	mattie = null
	reader = null
	supplies = null
	poem = null

func set_frozen(frozen: bool) -> void:
	super(frozen)
	if _frozen and not frozen:
		refresh_music()
	_frozen = frozen

func handle_back() -> void:
	_leave()

func on_tick() -> void:
	if leaving or mattie == null:
		return
	if flow.top_screen() != self:
		return
	_apply_practice_level()
	reward.on_tick()
	if leaving:
		return
	idle_elapsed += TlcSequence.MILLISECONDS_PER_TICK
	if idle_elapsed < RrkAssets.CANOE_MATCH_IDLE_MILLISECONDS:
		return
	idle_elapsed = 0
	if not mattie.active and not reader.active:
		idle(rng.randi_range(0, IDLE_DRAWS - 1))

func on_hotspot(spot_name: String) -> void:
	if leaving or mattie == null:
		return
	if reward.offering:
		if spot_name == RrkCanoeMatchReward.OWL_SPOT:
			reward.accept()
		else:
			reward.decline()
		return
	if locked:
		return
	match spot_name:
		BACK_SPOT:
			_leave()
		LIST_SPOT:
			if session().practice:
				module.show_screen(LEVEL_SET_SCREEN, path)
			else:
				module.show_screen(SUPPLY_LIST_SCREEN)
		GIGGLE_SPOT:
			if not pool.is_active(giggle_handle):
				giggle_handle = play_effect(_any(RrkAssets.CAMP_COMMON_GIGGLE_SOUNDS))
		MATTIE_SPOT:
			if not mattie.active:
				mattie.say([_any(RrkAssets.CANOE_MATCH_MATTIE_CLICK_SOUNDS)])
		READER_SPOT:
			if not reader.active:
				reader.say([RrkAssets.CANOE_MATCH_READER_CLICK_SOUND], Callable(), "", RrkCanoeMatchTalker.TALK, "")
		_:
			if spot_name.begins_with(RrkCanoeMatchCards.SPOT_PREFIX):
				_pick(int(spot_name.trim_prefix(RrkCanoeMatchCards.SPOT_PREFIX)))

func idle(draw: int) -> void:
	if draw == 1:
		mattie.player.play_sequence(WAG_SEQUENCE)
	elif (draw == 0 or draw == 3) and not board_done:
		var clip = RrkAssets.CANOE_MATCH_MATTIE_CLICK_SOUNDS[0 if draw == 0 else 1]
		mattie.say([clip], Callable(), "", WAG_SEQUENCE, "")

func new_round() -> void:
	_deal()
	effect_handle = play_effect(RrkAssets.CANOE_MATCH_EFFECT_SOUND)
	if not pool.is_active(effect_handle):
		_announce_round()

func set_locked(value: bool) -> void:
	_set_locked(value)

func leave_to(screen_name: String, screen_path: int = 0) -> void:
	_stop_for_leaving()
	module.replace_screen(screen_name, screen_path)

func speak_lines(clips: Array, done: Callable, reader_turn: bool = true) -> void:
	if clips.is_empty():
		done.call()
		return
	var rest = clips.slice(1)
	var next = speak_lines.bind(rest, done, not reader_turn)
	if reader_turn:
		reader.say([clips[0]], next, "", RrkCanoeMatchTalker.TALK, "")
	else:
		mattie.say([clips[0]], next)

func show_supply(sequence_name: String) -> void:
	var placement: Dictionary = supplies.sequences[sequence_name].placements[0]
	supplies.visible = true
	supplies.set_placed_position(Vector2i(int(placement.x), int(placement.y)))
	supplies.show_cel(int(placement.frame))

func refresh_music() -> void:
	var music = module.host.use_music_player()
	if not session().music_enabled():
		music.stop()
	elif music.current_key() != RrkAssets.CANOE_MATCH_MUSIC or music.is_idle():
		music.play(RrkAssets.CANOE_MATCH_MUSIC, true)

func play_effect(key: String) -> int:
	played_clips.append(key)
	return pool.play(key)

func _deal() -> void:
	_set_locked(false)
	board_done = false
	correct_handle = TlcSoundPool.NO_HANDLE
	cards.deal(_table(), rules.deal(session().level(path)))
	_refresh_supplies()

func _introduce() -> void:
	_deal()
	_set_locked(true)
	session().mark_intro_played(path)
	var reader_clips = RrkAssets.CANOE_MATCH_INTRO_READER_SOUNDS
	speak_lines([reader_clips[0], RrkAssets.CANOE_MATCH_INTRO_MATTIE_SOUND, reader_clips[1]], set_locked.bind(false))

func _apply_practice_level() -> void:
	if leaving or locked or mattie == null or not session().practice or cards.card_round.level == session().level(path):
		return
	mattie.stop()
	reader.stop()
	pool.stop_all()
	new_round()

func _table() -> Dictionary:
	return words().table(RrkAssets.TABLE_CANOE_MATCH)

func _any(keys: Array) -> String:
	return keys[rng.randi_range(0, keys.size() - 1)]

func _build_props() -> void:
	supplies = load_sheet(RrkAssets.CANOE_MATCH_ITEMS, RrkAssets.CANOE_MATCH_PROP_LAYER)
	var list = load_sheet(RrkAssets.CANOE_MATCH_LIST, RrkAssets.CANOE_MATCH_PROP_LAYER)
	list.set_placed_position(RrkAssets.CANOE_MATCH_LIST_POSITION)
	hotspots.add_rect(LIST_SPOT, Rect2i(list.cel_origin, list.cel_regions[list.current_cel].size))
	poem = load_sheet(RrkAssets.CANOE_MATCH_POEM, RrkAssets.CANOE_MATCH_PROP_LAYER)
	poem.set_placed_position(RrkAssets.CANOE_MATCH_POEM_POSITION)

func _build_talker(sheet_key: String, layer: int) -> RrkCanoeMatchTalker:
	var player = load_sheet(sheet_key, layer)
	player.play_sequence(RrkCanoeMatchTalker.REST)
	return RrkCanoeMatchTalker.new(self, player)

func _add_character_spot(spot_name: String, player: RrkAnimationPlayer) -> void:
	hotspots.add_rect(spot_name, Rect2i(player.cel_origin, player.cel_regions[player.current_cel].size))

func _refresh_supplies() -> void:
	var practice = session().practice
	var counter = session().counter(path)
	supplies.visible = not practice and counter % SUPPLIES_PER_PICTURE_SET != 0
	if supplies.visible:
		show_supply(ITEM_PREFIX + str(counter))
	poem.visible = not practice and session().bonus(path) > 0

func _announce_round() -> void:
	effect_handle = TlcSoundPool.NO_HANDLE
	reader.say([_any(RrkAssets.CANOE_MATCH_ROUND_SOUNDS)], Callable(), START_UNHAPPY_SEQUENCE, TALK_UNHAPPY_SEQUENCE, "")

func _pick(cell: int) -> void:
	var picked = rules.pick(cell)
	if picked.outcome == Outcome.IGNORED:
		return
	mattie.stop()
	_settle_correct()
	cards.open(cell)
	play_effect(RrkAssets.CANOE_MATCH_TARP_SOUND)
	_set_locked(true)
	mattie.say(RrkCanoeMatchCards.name_sounds(cards.card_round, cell), _judge.bind(picked))

func _judge(picked: RrkCanoeMatchPick) -> void:
	if picked.outcome == Outcome.LAST_MATCH:
		board_done = true
		reader.say([_any(RrkAssets.CANOE_MATCH_EXCITED_SOUNDS)], _finish_board, START_EXCITED_SEQUENCE, TALK_EXCITED_SEQUENCE, "")
		return
	_set_locked(false)
	if picked.outcome == Outcome.MATCH:
		_correct_cells = picked.cells
		correct_handle = play_effect(_any(RrkAssets.CANOE_MATCH_CORRECT_SOUNDS))
		if not pool.is_active(correct_handle):
			_settle_correct()
	elif picked.outcome == Outcome.MISMATCH or picked.outcome == Outcome.SWAPPED_HINT:
		for cell in picked.cells:
			cards.close(cell)
		if picked.outcome == Outcome.SWAPPED_HINT:
			var shapes = cards.card_round.category == Category.SHAPES
			var hint = RrkAssets.CANOE_MATCH_SHAPE_HINT_SOUND if shapes else RrkAssets.CANOE_MATCH_OBJECT_HINT_SOUND
			reader.say([hint], Callable(), "", RrkCanoeMatchTalker.TALK, "")

func _settle_correct() -> void:
	if correct_handle == TlcSoundPool.NO_HANDLE:
		return
	var stopped = correct_handle
	correct_handle = TlcSoundPool.NO_HANDLE
	cards.hide_pictures(_correct_cells)
	pool.stop(stopped)

func _finish_board() -> void:
	if session().practice:
		new_round()
	else:
		reward.begin()

func _leave() -> void:
	if locked or leaving or mattie == null:
		return
	_stop_for_leaving()
	if session().practice:
		module.replace_screen(PRACTICE_SCREEN)
	elif not module.return_from_site():
		module.replace_screen(PATH_SCREEN, path)

func _stop_for_leaving() -> void:
	leaving = true
	_set_locked(true)
	mattie.stop()
	reader.stop()
	pool.stop_all()

func _set_locked(value: bool) -> void:
	locked = value
	hotspots.input_locked = value

func _on_sound_finished(finished_handle: int, _key: String) -> void:
	if mattie == null or leaving:
		return
	if finished_handle == effect_handle:
		_announce_round()
	elif finished_handle == correct_handle:
		_settle_correct()
	else:
		reward.on_sound_finished(finished_handle)
		mattie.on_sound_finished(finished_handle)
		reader.on_sound_finished(finished_handle)
