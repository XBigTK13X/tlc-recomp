class_name RrkDinerLineupScreen
extends RrkCampScreen

const Kind = RrkDinerLineupRules.Kind
const Verdict = RrkDinerLineupRules.Verdict

const BACK_SPOT = "back"
const GIGGLE_SPOT = "giggle"
const LIST_SPOT = "list"
const MATTIE_SPOT = "mattie"
const PIERRE_SPOT = "pierre"
const SUPPLY_LIST_SCREEN = "supplies_list"
const LEVEL_SET_SCREEN = "level_set"
const PATH_SCREEN = "entrance"
const PRACTICE_SCREEN = "practice"
const LEFT_SIDE = "left"
const RIGHT_SIDE = "right"
const ZIP_ON = "ZipOn"
const ZIP_OFF = "ZipOff"
const POINT_SEQUENCES = {"left": "PPointLeft", "right": "PPointRight"}
const POINT_TALK_SEQUENCES = {"left": "PTalkLeft", "right": "PTalkRight"}
const PIERRE_IDLE = "PIdle"
const MATTIE_IDLE = "MIdle"
const FRUIT_LINE_WIDTH = 6
const IDLE_DRAWS = 4
const LOW_COUNTER = 3
const VISIT_INDEX = 5

var path = 2
var rules: RrkDinerLineupRules = null
var board: RrkDinerLineupBoard = null
var mattie: RrkDinerLineupTalker = null
var pierre: RrkDinerLineupTalker = null
var level_list: RrkAnimationPlayer = null
var supplies: RrkAnimationPlayer = null
var banjo: RrkAnimationPlayer = null
var rng = RandomNumberGenerator.new()
var locked = false
var leaving = false
var wrong_count = 0
var giggle_handle = TlcSoundPool.NO_HANDLE
var idle_elapsed = 0
var queue = RrkDinerLineupQueue.new()
var reward: RrkDinerLineupReward = null
var upcoming: RrkDinerLineupRound = null
var delivery_handle = TlcSoundPool.NO_HANDLE
var started_low = false
var _pointer = Vector2i.ZERO
var _pressed_at = Vector2i.ZERO
var _frozen = false
var _interrupted = false

func enter() -> void:
	allows_pop = true
	pool = module.host.use_sound_pool()
	pool.finished.connect(_on_sound_finished)
	rng.randomize()
	var table: Dictionary = words().table(RrkAssets.TABLE_DINER_LINEUP)
	rules = RrkDinerLineupRules.new(rng, table)
	show_scene(RrkAssets.DINER_LINEUP_BACKGROUND, RrkAssets.DINER_LINEUP_BACKGROUND)
	hotspots.add_rect(BACK_SPOT, RrkAssets.DINER_LINEUP_BACK_REGION)
	spot_cursors[BACK_SPOT] = RrkAssets.CURSOR_ARROW_WEST
	hotspots.add_rect(GIGGLE_SPOT, RrkAssets.DINER_LINEUP_GIGGLE_REGION)
	hotspots.bind_key(KEY_ESCAPE, BACK_SPOT)
	_build_props()
	board = RrkDinerLineupBoard.new(self, rules, table)
	pierre = _build_talker(PIERRE_SPOT, "P", RrkAssets.DINER_LINEUP_PIERRE_LAYER)
	pierre.player.visible = false
	mattie = _build_talker(MATTIE_SPOT, "M", RrkAssets.DINER_LINEUP_MATTIE_LAYER)
	board.add_spots()
	reward = RrkDinerLineupReward.new(self)
	started_low = session().counter(path) < LOW_COUNTER
	refresh_music()
	deal_round()
	_introduce()

func exit() -> void:
	if pool != null and pool.finished.is_connected(_on_sound_finished):
		pool.finished.disconnect(_on_sound_finished)
	if board != null:
		session().mark_visited(VISIT_INDEX)
	queue.clear()
	upcoming = null
	reward = null
	if mattie != null:
		mattie.stop()
		pierre.stop()
	if pool != null:
		pool.stop_all()
	var music = module.host.music_player
	if music != null:
		music.stop()
	free_players()
	board = null
	mattie = null
	pierre = null
	level_list = null
	supplies = null
	banjo = null

func set_frozen(frozen: bool) -> void:
	super(frozen)
	if _frozen and not frozen:
		refresh_music()
	_frozen = frozen
	_interrupted = _interrupted or frozen

func handle_back() -> void:
	if board != null and board.held != RrkDinerLineupBoard.EMPTY:
		board.put_back()
		return
	_leave()

func open_pop() -> void:
	if not RrkPopRules.can_open(module.session, "campsite"):
		return
	board.put_back()
	finish_speaking()
	var music = module.host.music_player
	if music != null:
		music.stop()
	super()

func on_tick() -> void:
	if leaving or mattie == null:
		return
	if flow.top_screen() != self:
		_interrupted = true
		return
	if _interrupted:
		_interrupted = false
		if session().practice:
			new_round()
	reward.on_tick()
	if leaving:
		return
	idle_elapsed += TlcSequence.MILLISECONDS_PER_TICK
	if idle_elapsed < RrkAssets.DINER_LINEUP_IDLE_MILLISECONDS:
		return
	idle_elapsed = 0
	if not locked and not mattie.active and not pierre.active:
		idle(rng.randi_range(0, IDLE_DRAWS - 1))

func on_pointer(event: InputEventMouse) -> bool:
	if board == null or leaving:
		return false
	_pointer = Vector2i(event.position.floor())
	var button = event as InputEventMouseButton
	if button != null and button.button_index != MOUSE_BUTTON_LEFT and button.button_index != MOUSE_BUTTON_RIGHT:
		return false
	if board.held == RrkDinerLineupBoard.EMPTY:
		return false
	idle_elapsed = 0
	if button == null:
		board.move_held(_pointer)
		return false
	if button.pressed or _dragged_by_touch(button):
		_drop()
	return true

func on_hotspot(spot_name: String) -> void:
	if leaving or board == null:
		return
	idle_elapsed = 0
	if reward.offering:
		if spot_name == RrkDinerLineupReward.OWL_SPOT:
			reward.accept()
		else:
			reward.decline()
		return
	if board.held != RrkDinerLineupBoard.EMPTY:
		if spot_name == BACK_SPOT:
			board.put_back()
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
				played_clips.append(RrkAssets.DINER_LINEUP_GIGGLE_SOUND)
				giggle_handle = pool.play(RrkAssets.DINER_LINEUP_GIGGLE_SOUND)
		MATTIE_SPOT:
			click_mattie()
		PIERRE_SPOT:
			click_pierre()
		_:
			if spot_name.begins_with(RrkDinerLineupBoard.SPOT_PREFIX):
				_pressed_at = _pointer
				board.pick_up(int(spot_name.trim_prefix(RrkDinerLineupBoard.SPOT_PREFIX)), _pointer)

func click_mattie() -> void:
	if mattie.active:
		return
	pierre.stop()
	mattie.say([RrkAssets.DINER_LINEUP_MATTIE_CLICK_SOUND])

func click_pierre() -> void:
	if pierre.active:
		return
	mattie.stop()
	if rng.randi_range(0, 1) == 0:
		pierre.perform(pierre.line_steps([RrkAssets.DINER_LINEUP_PIERRE_ASK_SOUND]) + ask_steps())
	else:
		pierre.say([RrkAssets.DINER_LINEUP_PIERRE_CLICK_SOUND])

func idle(draw: int) -> void:
	match draw:
		0:
			click_mattie()
		1:
			click_pierre()
		2:
			pierre.gesture(PIERRE_IDLE)
		3:
			mattie.gesture(MATTIE_IDLE)

func deal_round() -> void:
	_cancel_round()
	board.lay(rules.deal(session().level(path)))
	_refresh_supplies()
	set_locked(false)

func new_round() -> void:
	_cancel_round()
	set_locked(true)
	upcoming = rules.deal(session().level(path))
	level_list.show_cel(upcoming.level - 1)
	delivery_handle = pool.play(RrkAssets.DINER_LINEUP_DELIVERY_SOUNDS[upcoming.voice])
	played_clips.append(RrkAssets.DINER_LINEUP_DELIVERY_SOUNDS[upcoming.voice])
	if not pool.is_active(delivery_handle):
		_deliver()

func finish_speaking() -> void:
	if upcoming != null:
		var stopped = delivery_handle
		delivery_handle = TlcSoundPool.NO_HANDLE
		pool.stop(stopped)
		_lay_upcoming()
		set_locked(false)
		return
	if queue.is_pending():
		queue.skip()
		return
	mattie.stop()
	pierre.stop()

func leave_to(screen_name: String, screen_path: int = 0) -> void:
	_stop_for_leaving()
	module.replace_screen(screen_name, screen_path)

func show_supply(cel: int) -> void:
	RrkDinerLineupBoard.place(supplies, RrkAssets.DINER_LINEUP_ITEMS_SEQUENCE, cel)

func set_locked(value: bool) -> void:
	locked = value
	hotspots.input_locked = value

func refresh_music() -> void:
	var music = module.host.use_music_player()
	if not session().music_enabled():
		music.stop()
	elif music.current_key() != RrkAssets.DINER_LINEUP_MUSIC or music.is_idle():
		music.play(RrkAssets.DINER_LINEUP_MUSIC, true)

func ask_steps() -> Array:
	return _sign_steps("ask", [LEFT_SIDE, RIGHT_SIDE])

func line_clip(purpose: String, side: String) -> String:
	var dealt = board.dealt
	var index = dealt.left_sign if side == LEFT_SIDE else dealt.right_sign
	var prefix = ""
	if dealt.kind == Kind.VOLUME:
		prefix = "volume_"
	elif dealt.kind == Kind.COUNT and dealt.level > RrkDinerLineupRules.LATE_LEVEL:
		prefix = "fruit_"
		index += dealt.fruit_list * FRUIT_LINE_WIDTH
	var number = int(board.table["lines"][prefix + purpose + "_" + side][index])
	return "" if number == 0 else RrkAssets.key(RrkAssets.DINER_LINEUP_LIBRARY, number)

func _sign_steps(purpose: String, sides: Array) -> Array:
	var steps: Array = [RrkDinerLineupTalker.step(ZIP_ON)]
	for side in sides:
		steps.append(RrkDinerLineupTalker.step(POINT_SEQUENCES[side]))
		steps.append(RrkDinerLineupTalker.step(POINT_TALK_SEQUENCES[side], line_clip(purpose, side)))
	steps.append(RrkDinerLineupTalker.step(ZIP_OFF))
	return steps

func _drop() -> void:
	board.drop_held(_pointer)
	if board.shelf_full():
		_judge()

func _dragged_by_touch(button: InputEventMouseButton) -> bool:
	if button.pressed or button.device != InputEvent.DEVICE_ID_EMULATION:
		return false
	return Vector2(_pointer - _pressed_at).length() > RrkAssets.DINER_LINEUP_DRAG_DISTANCE

func _judge() -> void:
	var placed = board.placed()
	var verdict = rules.judge(placed, board.dealt.answer, board.dealt.level)
	mattie.stop()
	pierre.stop()
	set_locked(true)
	if verdict == Verdict.RIGHT:
		_speak(pierre, pierre.line_steps([RrkAssets.DINER_LINEUP_PRAISE_SOUNDS[board.dealt.voice]]), reward.begin)
		return
	board.return_wrong(rules.wrong_slots(placed, board.dealt.answer))
	wrong_count += 1
	var unlock = set_locked.bind(false)
	if wrong_count > 1:
		_speak(mattie, mattie.line_steps([RrkAssets.DINER_LINEUP_MATTIE_HINT_SOUNDS[rules.hint_number(board.dealt)]]), unlock)
	elif verdict == Verdict.TWO_WRONG:
		_speak(pierre, pierre.line_steps([RrkAssets.DINER_LINEUP_PIERRE_WRONG_SOUND]), unlock)
	else:
		var sides = [LEFT_SIDE, RIGHT_SIDE]
		if verdict == Verdict.RIGHT_HINT:
			sides = [RIGHT_SIDE]
		elif verdict == Verdict.LEFT_HINT:
			sides = [LEFT_SIDE]
		_speak(pierre, pierre.line_steps([RrkAssets.DINER_LINEUP_PIERRE_HINT_SOUND]) + _sign_steps("hint", sides), unlock)

func _build_props() -> void:
	level_list = load_sheet(RrkAssets.DINER_LINEUP_LIST, RrkAssets.DINER_LINEUP_PROP_LAYER)
	RrkDinerLineupBoard.place(level_list, RrkAssets.DINER_LINEUP_LIST_SEQUENCE, 0)
	hotspots.add_rect(LIST_SPOT, Rect2i(level_list.cel_origin, level_list.cel_regions[level_list.current_cel].size))
	supplies = load_sheet(RrkAssets.DINER_LINEUP_ITEMS, RrkAssets.DINER_LINEUP_PROP_LAYER)
	banjo = load_sheet(RrkAssets.DINER_LINEUP_BANJO, RrkAssets.DINER_LINEUP_PROP_LAYER)
	RrkDinerLineupBoard.place(banjo, RrkAssets.DINER_LINEUP_ITEMS_SEQUENCE, 0)
	banjo.visible = not session().practice and session().bonus(path) > 0

func _build_talker(spot_name: String, prefix: String, layer: int) -> RrkDinerLineupTalker:
	var player = load_sheet(RrkAssets.DINER_LINEUP_MATTIE_PIERRE, layer)
	var talker = RrkDinerLineupTalker.new(self, player, prefix)
	player.play_sequence(talker.rest_sequence)
	hotspots.add_predicate(spot_name, RrkDinerLineupBoard.SCREEN_REGION, func(point): return player.visible and player.current_cel_pixel(Vector2(point)))
	return talker

func _refresh_supplies() -> void:
	level_list.show_cel(board.dealt.level - 1)
	var counter = session().counter(path)
	supplies.visible = not session().practice and counter % RrkDinerLineupRules.SUPPLIES_PER_LEVEL != 0
	if supplies.visible:
		RrkDinerLineupBoard.place(supplies, RrkAssets.DINER_LINEUP_ITEMS_SEQUENCE, counter - 1)

func _speak(talker: RrkDinerLineupTalker, steps: Array, done: Callable) -> void:
	queue.start([RrkDinerLineupQueue.segment(talker, steps)], done)

func _introduce() -> void:
	set_locked(true)
	var unlock = set_locked.bind(false)
	var greeting = RrkAssets.DINER_LINEUP_PIERRE_AGAIN_SOUND
	if not session().visited(VISIT_INDEX):
		greeting = RrkAssets.DINER_LINEUP_PIERRE_INTRO_SOUND
	var steps = pierre.line_steps([greeting, RrkAssets.DINER_LINEUP_PIERRE_ASK_SOUND]) + ask_steps()
	var segments: Array = [RrkDinerLineupQueue.segment(pierre, steps)]
	if not session().visited(VISIT_INDEX):
		segments.append(RrkDinerLineupQueue.segment(mattie, mattie.line_steps([RrkAssets.DINER_LINEUP_MATTIE_INTRO_SOUND])))
		segments.append(RrkDinerLineupQueue.segment(pierre, pierre.line_steps([RrkAssets.DINER_LINEUP_PIERRE_CLICK_SOUND])))
	queue.start(segments, unlock)

func _cancel_round() -> void:
	wrong_count = 0
	queue.clear()
	upcoming = null
	var stopped = delivery_handle
	delivery_handle = TlcSoundPool.NO_HANDLE
	if stopped != TlcSoundPool.NO_HANDLE:
		pool.stop(stopped)
	mattie.stop()
	pierre.stop()
	board.put_back()
	reward.clear()

func _lay_upcoming() -> void:
	board.lay(upcoming)
	upcoming = null
	_refresh_supplies()

func _deliver() -> void:
	delivery_handle = TlcSoundPool.NO_HANDLE
	var after = RrkAssets.DINER_LINEUP_AFTER_DELIVERY_SOUNDS[upcoming.voice]
	_lay_upcoming()
	var steps = pierre.line_steps([after, RrkAssets.DINER_LINEUP_PIERRE_ASK_SOUND]) + ask_steps()
	_speak(pierre, steps, set_locked.bind(false))

func _leave() -> void:
	if locked or leaving or mattie == null:
		return
	_stop_for_leaving()
	if session().practice:
		module.replace_screen(PRACTICE_SCREEN)
	elif not module.return_from_site():
		module.show_entrance(path, RrkEntranceRules.Arrival.SKILL_SITE, RrkEntranceRules.Arrival.SKILL_SITE, true)

func _stop_for_leaving() -> void:
	leaving = true
	set_locked(true)
	queue.clear()
	mattie.stop()
	pierre.stop()
	pool.stop_all()

func _on_sound_finished(finished_handle: int, _key: String) -> void:
	if mattie == null or leaving:
		return
	if finished_handle == delivery_handle and upcoming != null:
		_deliver()
		return
	reward.on_sound_finished(finished_handle)
	mattie.on_sound_finished(finished_handle)
	pierre.on_sound_finished(finished_handle)
