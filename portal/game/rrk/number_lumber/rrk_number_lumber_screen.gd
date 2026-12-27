class_name RrkNumberLumberScreen
extends RrkCampScreen

enum Phase { ARRIVING, RESTING, NUMBER, MOVING, CROSSING, REWARD }

const BACK_SPOT = "back"
const GIGGLE_SPOT = "giggle"
const MATTIE_SPOT = "mattie"
const LIST_SPOT = "list"
const SUPPLY_LIST_SCREEN = "supplies_list"
const LEVEL_SET_SCREEN = "level_set"
const PRACTICE_SCREEN = "practice"
const VISIT_INDEX = 8
const BABS_POINT = "Bvr1Point"
const BABS_EXPLAIN = "Bvr2Talk"
const MATTIE_REST = "Default"
const MATTIE_START = "StartTalk"
const MATTIE_TALK = "Talk"
const BABS_REST = "Rest"
const WADE_IN = "WadeIn"
const WADE_TALK = "WadeTalk"
const FAR_SHORE = "FarShore"
const BASKET_SEQUENCE = "Position"
const CROSSING_PARTS = 3

var path = 3
var rules: RrkNumberLumberRules = null
var board: RrkNumberLumberBoard = null
var river: RrkNumberLumberRiver = null
var babs: RrkNumberLumberBabs = null
var reward: RrkNumberLumberReward = null
var mattie: RrkNumberLumberTalker = null
var talking_babs: RrkNumberLumberTalker = null
var phase = Phase.ARRIVING
var locked = false
var leaving = false
var rng = RandomNumberGenerator.new()
var giggle_handle = TlcSoundPool.NO_HANDLE
var dealt_level = 0
var _crossing_waits = 0
var _frozen = false

func enter() -> void:
	allows_pop = true
	pool = module.host.use_sound_pool()
	pool.finished.connect(_on_sound_finished)
	rng.randomize()
	rules = RrkNumberLumberRules.new(rng, words().table(RrkAssets.TABLE_NUMBER_LUMBER))
	show_scene(RrkAssets.NUMBER_LUMBER_BACKGROUND, RrkAssets.NUMBER_LUMBER_BACKGROUND)
	hotspots.add_rect(BACK_SPOT, RrkAssets.NUMBER_LUMBER_BACK_REGION)
	spot_cursors[BACK_SPOT] = RrkAssets.CURSOR_ARROW_SOUTHWEST
	hotspots.add_rect(GIGGLE_SPOT, RrkAssets.NUMBER_LUMBER_GIGGLE_REGION)
	hotspots.bind_key(KEY_ESCAPE, BACK_SPOT)
	_build_scene()
	refresh_music()
	_enter_board()

func exit() -> void:
	if pool != null and pool.finished.is_connected(_on_sound_finished):
		pool.finished.disconnect(_on_sound_finished)
	if mattie != null:
		mattie.stop()
		talking_babs.stop()
	if pool != null:
		pool.stop_all()
	var music = module.host.music_player
	if music != null:
		music.stop()
	if reward != null:
		reward.clear()
	free_players()
	board = null
	reward = null
	river = null
	babs = null
	mattie = null
	talking_babs = null

func set_frozen(frozen: bool) -> void:
	super(frozen)
	if _frozen and not frozen:
		refresh_music()
	_frozen = frozen

func handle_back() -> void:
	_leave()

func open_pop() -> void:
	if not RrkPopRules.can_open(module.session, "campsite"):
		return
	var music = module.host.music_player
	if music != null:
		music.stop()
	super()

func on_tick() -> void:
	if leaving or board == null or flow.top_screen() != self:
		return
	mattie.on_tick()
	talking_babs.on_tick()
	babs.on_tick()
	if session().practice and not locked and dealt_level != session().level(path):
		deal_board()

func on_hotspot(spot_name: String) -> void:
	if leaving or board == null:
		return
	if reward.offering:
		if spot_name == RrkNumberLumberReward.OWL_SPOT:
			reward.accept()
		elif spot_name == BACK_SPOT:
			_leave()
		else:
			reward.decline()
		return
	if spot_name == GIGGLE_SPOT:
		if not pool.is_active(giggle_handle):
			giggle_handle = play_clip(RrkAssets.CAMP_COMMON_GIGGLE_SOUNDS[rng.randi_range(0, RrkAssets.CAMP_COMMON_GIGGLE_SOUNDS.size() - 1)])
		return
	if locked:
		return
	if spot_name == BACK_SPOT:
		_leave()
	elif spot_name == MATTIE_SPOT:
		click_mattie()
	elif spot_name == LIST_SPOT:
		open_list()
	elif spot_name.begins_with(RrkNumberLumberRiver.SLICE_PREFIX):
		choose(int(spot_name.trim_prefix(RrkNumberLumberRiver.SLICE_PREFIX)))

func click_mattie() -> void:
	set_locked(true)
	_mattie_says(RrkAssets.NUMBER_LUMBER_MATTIE_CLICK_SOUND, set_locked.bind(false))

func open_list() -> void:
	if session().practice:
		module.show_screen(LEVEL_SET_SCREEN, path)
	else:
		module.show_screen(SUPPLY_LIST_SCREEN)

func choose(count: int) -> void:
	set_locked(true)
	phase = Phase.NUMBER
	_mattie_says(RrkAssets.NUMBER_LUMBER_NUMBER_SOUNDS[count - 1], _start_moving.bind(count))

func deal_board() -> void:
	dealt_level = session().level(path)
	lay(rules.deal(dealt_level))

func lay(next_board: RrkNumberLumberBoard, before: Array = [], after: Array = []) -> void:
	set_locked(true)
	phase = Phase.ARRIVING
	board = next_board
	mattie.stop()
	talking_babs.stop()
	river.lay(board)
	babs.reset()
	reward.refresh()
	var wade = {"talker": talking_babs, "steps": [RrkNumberLumberTalker.step(WADE_IN), RrkNumberLumberTalker.step(WADE_TALK, RrkAssets.NUMBER_LUMBER_BABS_WADE_SOUND)]}
	speak(before + [wade] + after, _arrived)

func speak(segments: Array, done: Callable) -> void:
	if segments.is_empty():
		done.call()
		return
	segments[0].talker.perform(segments[0].steps, speak.bind(segments.slice(1), done))

func babs_segment(sequence_name: String, clip: String) -> Dictionary:
	return {"talker": talking_babs, "steps": [RrkNumberLumberTalker.step(sequence_name, clip)]}

func mattie_segment(clip: String) -> Dictionary:
	return {"talker": mattie, "steps": [RrkNumberLumberTalker.step(MATTIE_START), RrkNumberLumberTalker.step(MATTIE_TALK, clip)]}

func rest() -> void:
	phase = Phase.RESTING
	set_locked(false)

func cross() -> void:
	set_locked(true)
	phase = Phase.CROSSING
	_crossing_waits = CROSSING_PARTS
	river.waiting_jetski.visible = false
	river.riding_jetski.visible = true
	river.riding_jetski.play_sequence(_exit_sequence())

func leave_to(screen_name: String, screen_path: int = 0) -> void:
	leaving = true
	set_locked(true)
	mattie.stop()
	talking_babs.stop()
	pool.stop_all()
	module.replace_screen(screen_name, screen_path)

func set_locked(value: bool) -> void:
	locked = value
	hotspots.input_locked = value

func refresh_music() -> void:
	var music = module.host.use_music_player()
	if not session().music_enabled():
		music.stop()
	elif music.current_key() != RrkAssets.NUMBER_LUMBER_MUSIC or music.is_idle():
		music.play(RrkAssets.NUMBER_LUMBER_MUSIC, true)

func _build_scene() -> void:
	river = RrkNumberLumberRiver.new(self)
	river.build()
	river.riding_jetski.placement_entered.connect(_on_ride_placement)
	river.riding_jetski.sequence_finished.connect(_on_ride_finished)
	var basket = load_sheet(RrkAssets.NUMBER_LUMBER_BASKET, RrkAssets.NUMBER_LUMBER_MATTIE_LAYER)
	basket.play_sequence(BASKET_SEQUENCE)
	var mattie_player = load_sheet(RrkAssets.NUMBER_LUMBER_MATTIE, RrkAssets.NUMBER_LUMBER_MATTIE_LAYER)
	mattie_player.play_sequence(MATTIE_REST)
	mattie = RrkNumberLumberTalker.new(self, mattie_player, MATTIE_REST)
	hotspots.add_predicate(MATTIE_SPOT, Rect2i(Vector2i.ZERO, RrkAssets.NATIVE_SIZE), func(point): return mattie_player.current_cel_pixel(Vector2(point)))
	var babs_player = load_sheet(RrkAssets.NUMBER_LUMBER_BEAVER, RrkAssets.NUMBER_LUMBER_BABS_LAYER)
	babs_player.visible = false
	talking_babs = RrkNumberLumberTalker.new(self, babs_player, BABS_REST)
	babs = RrkNumberLumberBabs.new(self)
	babs.build()
	reward = RrkNumberLumberReward.new(self)
	reward.build()
	var sign_player = river.level_sign
	hotspots.add_predicate(LIST_SPOT, Rect2i(Vector2i.ZERO, RrkAssets.NATIVE_SIZE), func(point): return sign_player.current_cel_pixel(Vector2(point)))

func _enter_board() -> void:
	var before: Array = []
	var after: Array = []
	if not session().practice:
		if not session().visited(VISIT_INDEX):
			var babs_clips = RrkAssets.NUMBER_LUMBER_BABS_FIRST_SOUNDS
			var mattie_clips = RrkAssets.NUMBER_LUMBER_MATTIE_FIRST_SOUNDS
			before = [babs_segment(BABS_POINT, babs_clips[0]), mattie_segment(mattie_clips[0]), babs_segment(BABS_EXPLAIN, babs_clips[1]), mattie_segment(mattie_clips[1])]
			session().mark_visited(VISIT_INDEX)
		var level_line = RrkNumberLumberRules.level_line(session().counter(path))
		if level_line > 0:
			after = [mattie_segment(RrkAssets.NUMBER_LUMBER_MATTIE_LEVEL_SOUNDS[level_line - 1])]
	dealt_level = session().level(path)
	lay(rules.deal(dealt_level), before, after)

func _mattie_says(clip: String, done: Callable) -> void:
	speak([mattie_segment(clip)], done)

func _arrived() -> void:
	talking_babs.player.visible = false
	babs.show_resting_pose()
	rest()

func _start_moving(count: int) -> void:
	phase = Phase.MOVING
	babs.start_turn(count)

func _exit_sequence() -> String:
	return "ExitRow4" if river.is_long() else "ExitRow3"

func _on_ride_placement(_sequence_name: String, _index: int) -> void:
	if RrkAssets.NUMBER_LUMBER_RIDE_HIDE_CELS.has(river.riding_jetski.current_cel):
		babs.jumper.visible = false

func _on_ride_finished(sequence_name: String) -> void:
	if sequence_name != _exit_sequence():
		river.riding_jetski.visible = false
		_finish_crossing_part()
		return
	babs.jumper.visible = false
	river.riding_jetski.play_sequence("EnterLeft" if river.is_long() else "EnterRight")
	talking_babs.perform([RrkNumberLumberTalker.step(FAR_SHORE)], _finish_crossing_part)
	river.sink(_finish_crossing_part)

func _finish_crossing_part() -> void:
	_crossing_waits -= 1
	if _crossing_waits == 0:
		phase = Phase.REWARD
		reward.begin()

func _leave() -> void:
	if locked or leaving or board == null:
		return
	leaving = true
	set_locked(true)
	if session().practice:
		module.replace_screen(PRACTICE_SCREEN)
	elif not module.return_from_site():
		module.show_entrance(path, RrkEntranceRules.Arrival.SKILL_SITE, RrkEntranceRules.Arrival.SKILL_SITE, true)

func _on_sound_finished(handle: int, _key: String) -> void:
	if board == null:
		return
	mattie.on_sound_finished(handle)
	talking_babs.on_sound_finished(handle)
	babs.on_sound_finished(handle)
