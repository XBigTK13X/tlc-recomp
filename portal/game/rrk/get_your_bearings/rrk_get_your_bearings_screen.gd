class_name RrkGetYourBearingsScreen
extends RrkCampScreen

const Outcome = RrkGetYourBearingsAnswer.Outcome

const BACK_SPOT = "back"
const GIGGLE_SPOT = "giggle"
const BABY_SPOT = "baby"
const MATTIE_SPOT = "mattie"
const LIST_SPOT = "list"
const SUPPLY_LIST_SCREEN = "supplies_list"
const LEVEL_SET_SCREEN = "level_set"
const PRACTICE_SCREEN = "practice"
const REST = "Idle"
const NEUTRAL_TALK = "PointNoneTalk"
const MATTIE_START = "StartTalk"
const MATTIE_TALK = "Talk"
const TAIL_WAG = "TailWag"
const SNORE = "Snore"
const YAWN = "Yawn2"
const AWAKE = "Sit"
const PAPA_TALK = "Talk"
const CLOCK_RING = "Default"
const CLOCK_STILL = "Stop"
const IDLE_CHOICES = 4

var path = 4
var rules: RrkGetYourBearingsRules = null
var current_round: RrkGetYourBearingsRound = null
var board: RrkGetYourBearingsBoard = null
var talker: RrkGetYourBearingsTalker = null
var reward: RrkGetYourBearingsReward = null
var demo: RrkGetYourBearingsDemo = null
var baby: RrkAnimationPlayer = null
var mattie: RrkAnimationPlayer = null
var papa: RrkAnimationPlayer = null
var list_sign: RrkAnimationPlayer = null
var special_item: RrkAnimationPlayer = null
var locked = false
var leaving = false
var found = false
var complete = false
var clue_offered = false
var rng = RandomNumberGenerator.new()
var giggle_handle = TlcSoundPool.NO_HANDLE
var idle_elapsed = 0
var last_idle = 0
var _frozen = false

func enter() -> void:
	allows_pop = true
	pool = module.host.use_sound_pool()
	pool.finished.connect(_on_sound_finished)
	rng.randomize()
	rules = RrkGetYourBearingsRules.new(rng, words().table(RrkAssets.TABLE_GET_YOUR_BEARINGS))
	complete = session().counter(path) >= RrkGetYourBearingsRules.FULL_COUNTER
	show_scene(RrkAssets.GET_YOUR_BEARINGS_BACKGROUND, RrkAssets.GET_YOUR_BEARINGS_BACKGROUND)
	hotspots.add_rect(BACK_SPOT, RrkAssets.GET_YOUR_BEARINGS_BACK_REGION)
	spot_cursors[BACK_SPOT] = RrkAssets.CURSOR_ARROW_WEST
	hotspots.add_rect(GIGGLE_SPOT, RrkAssets.GET_YOUR_BEARINGS_GIGGLE_REGION)
	hotspots.bind_key(KEY_ESCAPE, BACK_SPOT)
	_build_scene()
	refresh_music()
	_start_visit()

func exit() -> void:
	if pool != null and pool.finished.is_connected(_on_sound_finished):
		pool.finished.disconnect(_on_sound_finished)
	if talker != null:
		talker.stop()
	if reward != null:
		reward.clear()
	if pool != null:
		pool.stop_all()
	var music = module.host.music_player
	if music != null:
		music.stop()
	free_players()
	board = null
	talker = null
	reward = null
	demo = null
	baby = null
	mattie = null
	papa = null
	list_sign = null
	special_item = null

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
	talker.on_tick()
	if session().practice and not locked and current_round.level != session().level(path):
		new_round()
	if locked or reward.offering:
		idle_elapsed = 0
		return
	idle_elapsed += TlcSequence.MILLISECONDS_PER_TICK
	if idle_elapsed >= RrkAssets.GET_YOUR_BEARINGS_IDLE_MILLISECONDS:
		idle(_draw_idle())

func on_hotspot(spot_name: String) -> void:
	if leaving or board == null:
		return
	if reward.offering:
		if spot_name == RrkGetYourBearingsReward.OWL_SPOT:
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
	idle_elapsed = 0
	match spot_name:
		BACK_SPOT:
			_leave()
		BABY_SPOT:
			click_baby()
		MATTIE_SPOT:
			click_mattie()
		LIST_SPOT:
			open_list()
		_:
			if spot_name.begins_with(RrkGetYourBearingsBoard.CELL_PREFIX):
				choose(RrkGetYourBearingsBoard.spot_cell(spot_name))

func new_round(opening: Array = [], with_demo: bool = false) -> void:
	found = false
	current_round = rules.deal(session().level(path))
	board.lay(current_round.level)
	var lines = opening.duplicate()
	demo.active = false
	if with_demo:
		demo.begin()
		lines.append_array(demo.clips().map(_baby_line))
	else:
		board.highlight(rules.current_clue(current_round).kind)
	talker.say(lines, speak_clue)

func speak_clue() -> void:
	var clue = rules.current_clue(current_round)
	if demo.active:
		board.clear_demo()
	board.highlight(clue.kind)
	var pose = "Point" + RrkGetYourBearingsRules.pose_for(current_round.level, clue.letter)
	var clip = RrkAssets.GET_YOUR_BEARINGS_CLUE_SOUND_PREFIX + str(RrkAssets.GET_YOUR_BEARINGS_CLUE_SOUND_BASE + clue.sound)
	talker.say([RrkGetYourBearingsTalker.line(baby, pose + "Talk", clip, REST, pose)])

func choose(cell: Vector2i) -> void:
	if found:
		return
	var answer = rules.click(current_round, cell)
	if answer.outcome == Outcome.IGNORED:
		return
	board.clear_hint()
	match answer.outcome:
		Outcome.FOUND:
			_find(cell)
		Outcome.LANDMARK:
			board.hint(answer.cells)
			talker.say([_baby_line(RrkAssets.GET_YOUR_BEARINGS_BABY_SOUNDS[answer.sound_suffix])])
		Outcome.NEXT_CLUE:
			board.hide_container(cell)
			speak_clue()
		Outcome.NARROW:
			board.hide_container(cell)
			board.hint(answer.cells)
			talker.say([RrkGetYourBearingsTalker.line(null, "", RrkAssets.GET_YOUR_BEARINGS_HIGHLIGHT_SOUND)])

func click_baby() -> void:
	if complete:
		talker.say([_baby_line(RrkAssets.GET_YOUR_BEARINGS_BABY_SOUNDS["55"])])
		return
	clue_offered = not clue_offered
	if clue_offered:
		talker.say([_baby_line(RrkAssets.GET_YOUR_BEARINGS_BABY_SOUNDS["09"])])
	else:
		speak_clue()

func click_mattie() -> void:
	var clip = RrkAssets.GET_YOUR_BEARINGS_MATTIE_COMPLETE_SOUND if complete else RrkAssets.GET_YOUR_BEARINGS_MATTIE_SOUNDS["01"]
	talker.say([RrkGetYourBearingsTalker.line(mattie, MATTIE_TALK, clip, REST, MATTIE_START)])

func open_list() -> void:
	if session().practice:
		module.show_screen(LEVEL_SET_SCREEN, path)
	else:
		module.show_screen(SUPPLY_LIST_SCREEN)

func idle(choice: int) -> void:
	idle_elapsed = 0
	last_idle = choice
	if choice == 2:
		mattie.play_sequence(TAIL_WAG)
	elif choice == 3 and not session().practice:
		click_mattie()
	elif choice == 4 and not session().practice:
		click_baby()
	elif not complete:
		papa.play_sequence(SNORE)

func leave_to(screen_name: String, screen_path: int = 0) -> void:
	leaving = true
	set_locked(true)
	talker.stop()
	pool.stop_all()
	module.replace_screen(screen_name, screen_path)

func set_locked(value: bool) -> void:
	locked = value
	hotspots.input_locked = value

func refresh_music() -> void:
	var music = module.host.use_music_player()
	if not session().music_enabled():
		music.stop()
	elif music.current_key() != RrkAssets.GET_YOUR_BEARINGS_MUSIC or music.is_idle():
		music.play(RrkAssets.GET_YOUR_BEARINGS_MUSIC, true)

func _build_scene() -> void:
	talker = RrkGetYourBearingsTalker.new(self)
	list_sign = load_sheet(RrkAssets.GET_YOUR_BEARINGS_LIST_SIGN, RrkAssets.GET_YOUR_BEARINGS_SIGN_LAYER)
	list_sign.set_placed_position(RrkAssets.GET_YOUR_BEARINGS_LIST_SIGN_POSITION)
	special_item = load_sheet(RrkAssets.GET_YOUR_BEARINGS_SPECIAL_ITEM, RrkAssets.GET_YOUR_BEARINGS_SPECIAL_ITEM_LAYER)
	special_item.set_placed_position(RrkAssets.GET_YOUR_BEARINGS_SPECIAL_ITEM_POSITION)
	special_item.visible = not session().practice and session().bonus(path) > 0
	papa = load_sheet(RrkAssets.GET_YOUR_BEARINGS_PAPA_BEAR, RrkAssets.GET_YOUR_BEARINGS_PAPA_LAYER)
	papa.set_placed_position(RrkAssets.GET_YOUR_BEARINGS_PAPA_BEAR_POSITION)
	if complete:
		papa.play_sequence(AWAKE)
	baby = load_sheet(RrkAssets.GET_YOUR_BEARINGS_BABY_BEAR, RrkAssets.GET_YOUR_BEARINGS_CHARACTER_LAYER)
	baby.set_placed_position(RrkAssets.GET_YOUR_BEARINGS_BABY_BEAR_POSITION)
	baby.play_sequence(REST)
	mattie = load_sheet(RrkAssets.GET_YOUR_BEARINGS_MOUSE, RrkAssets.GET_YOUR_BEARINGS_CHARACTER_LAYER)
	mattie.play_sequence(REST)
	mattie.sequence_finished.connect(_on_mattie_finished)
	board = RrkGetYourBearingsBoard.new(self)
	board.build_clock()
	demo = RrkGetYourBearingsDemo.new(self)
	talker.line_started.connect(demo.on_line_started)
	reward = RrkGetYourBearingsReward.new(self)
	reward.build()
	for player in [baby, mattie, papa, board.clock]:
		talker.watch(player)
	_add_character_spot(LIST_SPOT, list_sign)
	_add_character_spot(BABY_SPOT, baby)
	_add_character_spot(MATTIE_SPOT, mattie)

func _add_character_spot(spot_name: String, player: RrkAnimationPlayer) -> void:
	hotspots.add_predicate(spot_name, Rect2i(Vector2i.ZERO, RrkAssets.NATIVE_SIZE), func(point): return player.current_cel_pixel(Vector2(point)))

func _baby_line(clip: String) -> Dictionary:
	return RrkGetYourBearingsTalker.line(baby, NEUTRAL_TALK, clip, REST)

func _find(cell: Vector2i) -> void:
	found = true
	board.hide_container(cell)
	board.hint([cell])
	board.show_clock(cell)
	reward.find()

func _start_visit() -> void:
	var saved = session()
	var counter = saved.counter(path)
	var at_level_start = counter % RrkGetYourBearingsRules.COUNTERS_PER_LEVEL == 0
	var first_visit = not saved.practice and not saved.visited(RrkAssets.GET_YOUR_BEARINGS_VISITED_INDEX)
	var demo_due = not saved.practice and at_level_start and not saved.intro_played(path)
	if first_visit:
		saved.mark_visited(RrkAssets.GET_YOUR_BEARINGS_VISITED_INDEX)
	if not saved.practice and not at_level_start:
		saved.clear_intro_played(path)
	var line_ids = ["08"] if demo_due else ["03"]
	if first_visit:
		line_ids = ["55"] if complete else ["02", "03"]
	new_round(line_ids.map(func(line_id): return _baby_line(RrkAssets.GET_YOUR_BEARINGS_BABY_SOUNDS[line_id])), demo_due)

func _draw_idle() -> int:
	if last_idle == 0:
		return rng.randi_range(1, IDLE_CHOICES)
	var choice = rng.randi_range(1, IDLE_CHOICES - 1)
	return choice + 1 if choice >= last_idle else choice

func _leave() -> void:
	if locked or leaving or board == null:
		return
	leaving = true
	set_locked(true)
	if session().practice:
		module.replace_screen(PRACTICE_SCREEN)
	elif not module.return_from_site():
		module.show_entrance(path, RrkEntranceRules.Arrival.SKILL_SITE, RrkEntranceRules.Arrival.SKILL_SITE, true)

func _on_mattie_finished(sequence_name: String) -> void:
	if sequence_name == TAIL_WAG:
		mattie.play_sequence(REST)

func _on_sound_finished(handle: int, _key: String) -> void:
	if talker != null:
		talker.on_sound_finished(handle)
