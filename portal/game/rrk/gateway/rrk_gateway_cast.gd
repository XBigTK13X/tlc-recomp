class_name RrkGatewayCast
extends RefCounted

const MATTIE = "mattie"
const CROW = "crow"
const PLAY = "play"
const CALL = "call"
const LENNY_SEQUENCES = {"start": "Blink", "talk": "Talk", "rest": "Blink"}

var pool: TlcSoundPool = null
var mattie: RrkAnimationPlayer = null
var crow: RrkAnimationPlayer = null
var lenny: RrkAnimationPlayer = null
var props: Dictionary = {}
var played_clips: Array = []
var current: Dictionary = {}
var queue: Array = []
var handle = TlcSoundPool.NO_HANDLE
var lenny_handle = TlcSoundPool.NO_HANDLE
var lenny_starting = ""
var crow_gone = false
var paused = false
var _config: Dictionary = {}
var _lenny_sequences: Dictionary = LENNY_SEQUENCES
var _watched: Array = []

func build(config: Dictionary, add_player: Callable, sound_pool: TlcSoundPool, clip_log: Array) -> void:
	pool = sound_pool
	played_clips = clip_log
	_config = config
	_lenny_sequences = config.get("lenny_sequences", LENNY_SEQUENCES)
	for prop in config.props:
		_add_prop(prop, add_player)
	lenny = add_player.call(config.lenny_sheet, config.lenny_layer)
	lenny.set_placed_position(config.lenny_position)
	lenny.sequence_finished.connect(_on_lenny_finished)
	crow = add_player.call(config.crow_sheet, config.crow_layer)
	_watch(crow)
	mattie = add_player.call(config.mattie_sheet, config.mattie_layer)
	_watch(mattie)
	mattie.set_placed_position(config.mattie_position)
	rest_crow()

func prop_rect(prop_name: String) -> Rect2i:
	var prop: Dictionary = props[prop_name]
	if prop.region.has_area():
		return prop.region
	var player: RrkAnimationPlayer = prop.still if prop.still != null else prop.player
	return Rect2i(player.placed_position(), player.cel_regions[player.current_cel].size)

func dismiss_crow() -> void:
	crow_gone = true
	crow.visible = false

func is_busy() -> bool:
	return not current.is_empty() or mattie.playing

func is_lenny_busy() -> bool:
	return lenny_handle != TlcSoundPool.NO_HANDLE or not lenny_starting.is_empty()

func is_anyone_playing() -> bool:
	return is_busy() or crow.playing or is_lenny_busy()

func say_mattie(clip: String) -> void:
	_add({"actor": MATTIE, "clip": clip})

func say_crow(clip: String) -> void:
	_add({"actor": CROW, "clip": clip, "sequence": _config.crow_sequences.talk})

func cheer_crow(clip: String) -> void:
	_add({"actor": CROW, "clip": clip, "sequence": _config.crow_sequences.cheer})

func scold_crow(clip: String) -> void:
	_add({"actor": CROW, "clip": clip, "sequence": _config.crow_sequences.scold})

func look_crow() -> void:
	animate(crow, _config.crow_sequences.look)

func enter_mattie() -> void:
	animate(mattie, _config.mattie_sequences.enter)

func wag_tail() -> void:
	animate(mattie, _config.mattie_sequences.idle)

func walk_mattie(direction: String) -> void:
	animate(mattie, _config.mattie_sequences[direction])

func animate(player: RrkAnimationPlayer, sequence_name: String) -> void:
	_watch(player)
	_add({"actor": PLAY, "player": player, "sequence": sequence_name})

func then(callback: Callable) -> void:
	_add({"actor": CALL, "callback": callback})

func add_lines(lines: Array) -> void:
	for line in lines:
		if line.actor == MATTIE:
			say_mattie(line.clip)
		else:
			say_crow(line.clip)

func fly_crow() -> void:
	crow_gone = true
	crow.play_sequence(_config.crow_sequences.leave)

func rest_mattie() -> void:
	mattie.play_sequence(_config.mattie_sequences.rest)

func rest_crow() -> void:
	if crow_gone:
		crow.visible = false
	else:
		crow.play_sequence(_config.crow_sequences.rest)

func press_prop(prop_name: String) -> void:
	var prop: Dictionary = props[prop_name]
	var count: int = prop.sequences.size()
	if prop.once and prop.player.playing:
		return
	if prop.still != null:
		prop.still.visible = false
	prop.player.visible = true
	prop.player.play_sequence(prop.sequences[prop.next])
	prop.next = (prop.next + 1) % count if prop.alternates else mini(prop.next + 1, count - 1)

func talk_lenny(clip: String) -> void:
	stop_lenny()
	lenny_starting = clip
	lenny.play_sequence(_lenny_sequences.start)

func stop_lenny() -> void:
	lenny_starting = ""
	var stopped = lenny_handle
	lenny_handle = TlcSoundPool.NO_HANDLE
	if stopped != TlcSoundPool.NO_HANDLE:
		pool.stop(stopped)
		lenny.play_sequence(_lenny_sequences.rest)

func stop_all() -> void:
	queue.clear()
	current = {}
	_stop_voice()
	rest_mattie()
	rest_crow()

func pause() -> void:
	paused = true
	stop_lenny()
	if current.get("actor", "") != PLAY and current.get("phase", "") != "end":
		_stop_voice()
		rest_mattie()
		rest_crow()

func resume() -> void:
	paused = false
	if current.get("actor", "") in [MATTIE, CROW] and current.get("phase", "") != "end":
		_start_current()

func on_sound_finished(finished_handle: int) -> void:
	if finished_handle == lenny_handle:
		lenny_handle = TlcSoundPool.NO_HANDLE
		lenny.play_sequence(_lenny_sequences.rest)
	if finished_handle != handle:
		return
	handle = TlcSoundPool.NO_HANDLE
	_end_line()

func _add_prop(prop: Dictionary, add_player: Callable) -> void:
	var player: RrkAnimationPlayer = add_player.call(prop.sheet, prop.layer)
	player.set_placed_position(prop.position)
	player.show_cel(int(player.sequences[prop.sequences[0]].placements[0].frame))
	var still: RrkAnimationPlayer = null
	if prop.has("still_sheet"):
		still = add_player.call(prop.still_sheet, prop.layer)
		still.set_placed_position(prop.position)
		player.visible = false
	if prop.get("hides", false):
		player.visible = false
		player.sequence_finished.connect(func(_name): player.visible = false)
	props[prop.name] = {"player": player, "still": still, "sequences": prop.sequences, "alternates": prop.alternates, "once": prop.get("once", false), "region": prop.get("region", Rect2i()), "follows": prop.get("follows", false), "next": 0}

func _watch(player: RrkAnimationPlayer) -> void:
	if not _watched.has(player):
		_watched.append(player)
		player.sequence_finished.connect(_on_actor_finished.bind(player))

func _add(step: Dictionary) -> void:
	queue.append(step)
	if current.is_empty():
		_next()

func _next() -> void:
	current = queue.pop_front() if not queue.is_empty() else {}
	if not current.is_empty() and not paused:
		_start_current()

func _start_current() -> void:
	match current.actor:
		CALL:
			current.callback.call()
			_next()
		PLAY:
			current.player.visible = true
			if not current.player.play_sequence(current.sequence):
				_next()
		MATTIE:
			current.phase = "start"
			if not mattie.play_sequence(_config.mattie_sequences.start_talk):
				_speak()
		CROW:
			_speak()

func _speak() -> void:
	current.phase = "talk"
	played_clips.append(current.clip)
	var started = pool.play(current.clip, TlcSoundChannel.Category.SPEECH)
	handle = started
	_play_talk()
	if not pool.is_active(started):
		on_sound_finished(started)

func _play_talk() -> void:
	if current.actor == MATTIE:
		mattie.play_sequence(_config.mattie_sequences.talk)
	else:
		crow.play_sequence(current.sequence)

func _end_line() -> void:
	if current.get("actor", "") == MATTIE:
		current.phase = "end"
		if not mattie.play_sequence(_config.mattie_sequences.end_talk):
			_next()
	elif current.get("actor", "") == CROW:
		rest_crow()
		_next()

func _stop_voice() -> void:
	var stopped = handle
	handle = TlcSoundPool.NO_HANDLE
	if stopped != TlcSoundPool.NO_HANDLE:
		pool.stop(stopped)

func _on_actor_finished(sequence_name: String, player: RrkAnimationPlayer) -> void:
	if player == crow and crow_gone and sequence_name == _config.crow_sequences.leave:
		crow.visible = false
		return
	if current.is_empty():
		return
	match current.actor:
		PLAY:
			if current.player == player and current.sequence == sequence_name:
				_next()
		MATTIE:
			if player != mattie:
				return
			if current.phase == "start":
				_speak()
			elif current.phase == "talk" and handle != TlcSoundPool.NO_HANDLE:
				_play_talk()
			elif current.phase == "end":
				_next()
		CROW:
			if player == crow and current.get("phase", "") == "talk" and handle != TlcSoundPool.NO_HANDLE:
				_play_talk()

func _on_lenny_finished(sequence_name: String) -> void:
	if sequence_name == _lenny_sequences.start and not lenny_starting.is_empty():
		var clip = lenny_starting
		lenny_starting = ""
		played_clips.append(clip)
		lenny_handle = pool.play(clip, TlcSoundChannel.Category.SPEECH)
		lenny.play_sequence(_lenny_sequences.talk)
	elif sequence_name == _lenny_sequences.talk and lenny_handle != TlcSoundPool.NO_HANDLE:
		lenny.play_sequence(_lenny_sequences.talk)
