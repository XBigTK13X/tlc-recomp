class_name Rr2VowelPondLessons
extends RefCounted

const BLINK_HALF_PERIOD_MS = 130
const FACE_BLINK_MINIMUM_MS = 2300
const FACE_BLINK_SPREAD_MS = 4000

var screen: Rr2VowelPondScreen = null
var blink_sequence: TlcSequence = null
var blinking_sides = 0
var lesson_running = false
var round_replaced = false
var face_blink_ms_left = FACE_BLINK_MINIMUM_MS

static func create(owner_screen: Rr2VowelPondScreen) -> Rr2VowelPondLessons:
	var lessons = Rr2VowelPondLessons.new()
	lessons.screen = owner_screen
	lessons._schedule_face_blink()
	return lessons

func run_lesson() -> void:
	lesson_running = true
	round_replaced = false
	_begin_teaching()
	if not await screen.lay_out_round(screen.rules.lesson_round, false):
		return
	var level = screen.rules.level
	if await _run(Rr2VowelPondScripts.LESSONS[level], Rr2Assets.VOWEL_POND_LESSON_SPEECH[level]):
		_finish()

func repeat_instructions() -> void:
	var level = screen.rules.level
	_run_help(Rr2VowelPondScripts.REPEAT_HELP[level], Rr2Assets.VOWEL_POND_REPEAT_HELP_SPEECH[level])

func panel_help() -> void:
	if screen.rules.level == Rr2VowelPondRules.PAIR_LEVEL:
		_run_help(Rr2VowelPondScripts.PAIR_HELP, Rr2Assets.VOWEL_POND_PAIR_HELP_SPEECH)
	elif screen.rules.is_long():
		_run_help(Rr2VowelPondScripts.LONG_HELP, Rr2Assets.VOWEL_POND_LONG_HELP_SPEECH)
	else:
		_run_help(Rr2VowelPondScripts.SHORT_HELP, Rr2Assets.VOWEL_POND_SHORT_HELP_SPEECH)

func explain_fish_click() -> void:
	_run_help(Rr2VowelPondScripts.FISH_CLICK_HELP, [Rr2Assets.VOWEL_POND_FISH_CLICK_SPEECH])

func say_reward_line(steps: Array, key: String) -> bool:
	if not screen.speaks():
		return true
	if not await _run(steps, [key]):
		return false
	screen.board.rest_face()
	return true

func skip() -> void:
	screen.reset_sequence()
	screen.raccoon.rest()
	screen.stop_sound()
	_finish()

func release() -> void:
	stop_blink()

func stop_blink() -> void:
	if blink_sequence != null:
		blink_sequence.cancel()
		blink_sequence = null
	if blinking_sides > 0:
		screen.board.show_label_blink(blinking_sides, false)
		blinking_sides = 0

func tick() -> void:
	face_blink_ms_left = maxi(0, face_blink_ms_left - TlcSequence.MILLISECONDS_PER_TICK)
	var face = screen.board.shown_face()
	if face_blink_ms_left > 0 or face == null or face.state == TlcActor.ActorState.PLAYING:
		return
	var announcing = screen.phase == Rr2VowelPondScreen.Phase.ANNOUNCING and face == screen.board.face(Rr2VowelPondBoard.Face.BLINK)
	if screen.phase == Rr2VowelPondScreen.Phase.IDLE or announcing:
		_schedule_face_blink()
		screen.board.play_face(Rr2VowelPondBoard.Face.BLINK, Rr2Assets.SheetTrack.FIRST)

func _schedule_face_blink() -> void:
	var spread = screen.stage.random.randi() % FACE_BLINK_SPREAD_MS
	face_blink_ms_left = FACE_BLINK_MINIMUM_MS + spread

func _begin_teaching() -> void:
	screen.phase = Rr2VowelPondScreen.Phase.TEACHING
	screen.hotspots.add_rect(Rr2VowelPondScreen.SKIP_SPOT, TlcShellScreen.FULL_SCREEN)

func _run_help(steps: Array, lines: Array) -> void:
	if not screen.speaks():
		return
	lesson_running = false
	screen.raccoon.rest()
	_begin_teaching()
	if await _run(steps, lines):
		_finish()

func _finish() -> void:
	stop_blink()
	screen.hotspots.remove(Rr2VowelPondScreen.SKIP_SPOT)
	screen.board.net.show_still(Rr2VowelPondBoard.NET_SCOOP_TRACK)
	screen.board.toss.hide_actor()
	screen.board.rest_face()
	if not lesson_running:
		screen.swimmers.ensure_fish()
		screen.phase = Rr2VowelPondScreen.Phase.IDLE
		return
	lesson_running = false
	if not round_replaced:
		screen.start_round(true)
		return
	screen.swimmers.clear()
	screen.board.show_all()
	screen.begin_round()

func _run(steps: Array, lines: Array) -> bool:
	var sequence = screen.sequence
	for step in steps:
		if not await sequence.until(func(): return not screen.raccoon.is_running()):
			return false
		if step is int:
			screen.play_speech(lines[step])
		elif step is Array:
			for track in step:
				var face = screen.board.play_face(Rr2VowelPondBoard.Face.TALK, track)
				if not await sequence.until_held(face):
					return false
		elif not await _act(step):
			return false
	return true

func _act(action: String) -> bool:
	match action:
		Rr2VowelPondScripts.BLINK_LEFT:
			_start_blink(1)
		Rr2VowelPondScripts.BLINK_BOTH:
			_start_blink(2)
		Rr2VowelPondScripts.BLINK_OFF:
			stop_blink()
		Rr2VowelPondScripts.ANNOUNCE:
			screen.raccoon.run(Rr2VowelPondScripts.ANNOUNCEMENT, screen.sound_lines(1))
		Rr2VowelPondScripts.FISH_WORD:
			_say_word(screen.swimmers.fish)
		Rr2VowelPondScripts.MATCHING_WORD:
			_say_word(screen.rules.first_match_from_current())
		Rr2VowelPondScripts.DEMO_CATCH:
			if not await screen.sequence.until(screen.swimmers.is_waiting):
				return false
			return await screen.resolution.catch_motion(1, true)
		Rr2VowelPondScripts.NEW_ROUND:
			round_replaced = true
			return await screen.lay_out_round(screen.rules.new_round.bind(true))
	return true

func _say_word(fish: Rr2VowelPondFish) -> void:
	if fish != null:
		screen.play_speech(Rr2Assets.vowel_pond_sound(fish.sound_id))

func _start_blink(side_count: int) -> void:
	stop_blink()
	blinking_sides = side_count
	blink_sequence = TlcSequence.create(screen.flow.clock, screen.stage.sound_channel)
	var running = blink_sequence
	var lit = true
	while true:
		screen.board.show_label_blink(side_count, lit)
		if not await running.wait_ms(BLINK_HALF_PERIOD_MS):
			return
		lit = not lit
