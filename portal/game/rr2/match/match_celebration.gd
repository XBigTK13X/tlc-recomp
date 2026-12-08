class_name Rr2MatchCelebration
extends RefCounted

enum Step { RISING, FIRST_PRAISE, AWAITING_PRAISE, PRAISING, SINKING, TEN_SNAILS, LAST_SNAIL_LINE, SNAILS, CRAWLING, TUNNELLING, LOADING, LEVEL_LINES, SETTLING }

var screen: Rr2MatchScreen = null
var step = Step.RISING
var heads: Array[TlcActor] = []
var crawler: TlcActor = null
var _after_demo = false
var _level_lines: Array = []

static func create(owner_screen: Rr2MatchScreen, after_demo: bool) -> Rr2MatchCelebration:
	var celebration = Rr2MatchCelebration.new()
	celebration.screen = owner_screen
	celebration._after_demo = after_demo
	celebration._raise_heads()
	return celebration

func tick() -> bool:
	var silent = not screen.sound_channel().is_playing()
	match step:
		Step.RISING:
			if _heads_held():
				_cheer()
		Step.FIRST_PRAISE, Step.AWAITING_PRAISE, Step.PRAISING:
			_praise(silent)
		Step.SINKING:
			if _heads_held():
				_show_snails()
		Step.TEN_SNAILS:
			if silent:
				if screen.rules.gem_count < Rr2MatchRules.GEMS_PER_LEVEL:
					_announce(Rr2Assets.MATCH_TEN_SNAILS_SPEECH[1])
				step = Step.LAST_SNAIL_LINE
		Step.LAST_SNAIL_LINE:
			if silent:
				screen.rabbit.rest()
				step = Step.SNAILS
		Step.SNAILS:
			if screen.board.snails[0].state == TlcActor.ActorState.HELD:
				_start_crawl()
		Step.CRAWLING:
			if crawler.state == TlcActor.ActorState.HELD:
				crawler.load_sheet(screen.stage.pack.sheet(Rr2Assets.MATCH_CRAWL[1]))
				crawler.play(Rr2Assets.SheetTrack.FIRST)
				step = Step.TUNNELLING
		Step.TUNNELLING:
			if crawler.state == TlcActor.ActorState.HELD:
				_load_wheelbarrow()
			elif silent:
				screen.play_effect(Rr2Assets.MATCH_CRAWL_LOOP_EFFECT)
		Step.LOADING:
			if screen.board.wheelbarrow.state == TlcActor.ActorState.HELD:
				_finish_level()
		Step.LEVEL_LINES:
			if silent:
				_say_level_line()
		Step.SETTLING:
			return silent
	return false

func finish() -> void:
	screen.set_frozen(false)
	_release_heads()
	_release_crawler()

func _raise_heads() -> void:
	var rules = screen.rules
	var card_indices: Array = Rr2Assets.MATCH_HEAD_CARDS
	if rules.gem_count == Rr2MatchRules.GEMS_PER_LEVEL:
		card_indices = range(Rr2MatchRules.CARD_COUNT)
	for card_index in card_indices:
		var row_shift = Rr2Assets.MATCH_FIRST_SHEET_ROW_SHIFT if rules.cards[card_index].sheet_row == 0 else Vector2i.ZERO
		var head_position = Rr2Assets.MATCH_MOLE_HEAD_ORIGIN + Rr2Assets.match_card_offset(card_index) + Rr2Assets.MATCH_LEVEL_OFFSETS[rules.level] + row_shift
		var head = screen.create_placed_actor(Rr2Assets.MATCH_MOLE_HEAD, card_index / Rr2MatchRules.COLUMNS + Rr2Assets.MATCH_HEAD_ROW_LAYER, head_position)
		head.play(Rr2Assets.MATCH_HEAD_RISE)
		heads.append(head)

func _heads_held() -> bool:
	return heads[0].state == TlcActor.ActorState.HELD

func _play_heads(track: int) -> void:
	for head in heads:
		head.play(track)

func _cheer() -> void:
	_play_heads(Rr2Assets.MATCH_HEAD_CHEER)
	if _after_demo:
		screen.play_speech(Rr2Assets.MATCH_AFTER_DEMO_PRAISE_SPEECH[0])
		step = Step.FIRST_PRAISE
	else:
		step = Step.AWAITING_PRAISE

func _praise(silent: bool) -> void:
	if _heads_held():
		_play_heads(Rr2Assets.MATCH_HEAD_CHEER)
	if not silent:
		return
	if step == Step.PRAISING:
		_play_heads(Rr2Assets.MATCH_HEAD_SINK)
		step = Step.SINKING
		return
	var praise: Array = Rr2Assets.MATCH_PRAISE_SPEECH
	if step == Step.FIRST_PRAISE:
		screen.play_speech(Rr2Assets.MATCH_AFTER_DEMO_PRAISE_SPEECH[1])
	else:
		screen.play_speech(praise[screen.stage.random.randi() % praise.size()])
	step = Step.PRAISING

func _show_snails() -> void:
	_release_heads()
	screen.board.animate_snails(screen.rules.item_count)
	screen.play_effect(Rr2Assets.MATCH_SNAILS_EFFECT)
	if screen.rules.item_count == Rr2MatchRules.ITEMS_PER_GEM:
		_announce(Rr2Assets.MATCH_TEN_SNAILS_SPEECH[0])
		step = Step.TEN_SNAILS
	else:
		step = Step.SNAILS

func _announce(key: String) -> void:
	screen.play_speech(key)
	screen.rabbit.talk(Rr2Assets.MATCH_RABBIT_WORD_TRACK, key)

func _start_crawl() -> void:
	if screen.rules.item_count < Rr2MatchRules.ITEMS_PER_GEM:
		step = Step.SETTLING
		return
	screen.board.hide_snails()
	crawler = screen.create_placed_actor(Rr2Assets.MATCH_CRAWL[0], Rr2Assets.MATCH_CRAWL_LAYER, Rr2Assets.MATCH_CRAWL_POSITION)
	crawler.screen_callback.connect(_on_crawl_callback)
	crawler.play(Rr2Assets.SheetTrack.FIRST)
	step = Step.CRAWLING

func _on_crawl_callback(code: int, event: TlcAnimationEvent) -> void:
	if code == Rr2Assets.MATCH_SOUND_CALLBACK:
		screen.play_effect(Rr2Assets.match_effect(event.offset_x))

func _load_wheelbarrow() -> void:
	screen.stop_sound()
	_release_crawler()
	screen.board.wheelbarrow.play(screen.rules.gem_count - 1)
	screen.play_effect(Rr2Assets.MATCH_GEM_EFFECTS[screen.rules.gem_count - 1])
	step = Step.LOADING

func _finish_level() -> void:
	if screen.rules.gem_count < Rr2MatchRules.GEMS_PER_LEVEL:
		step = Step.SETTLING
		return
	screen.set_frozen(true)
	_level_lines = Rr2Assets.MATCH_LEVEL_FINISHED_SPEECH[screen.rules.level].duplicate()
	step = Step.LEVEL_LINES
	_say_level_line()

func _say_level_line() -> void:
	if _level_lines.is_empty():
		step = Step.SETTLING
		return
	screen.play_speech(_level_lines.pop_front())

func _release_heads() -> void:
	for head in heads:
		screen.release_actor(head)
	heads.clear()

func _release_crawler() -> void:
	if crawler != null:
		screen.release_actor(crawler)
		crawler = null
