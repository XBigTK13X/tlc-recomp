extends RefCounted

const CEL_SIZE = 4

func run(runner: Node) -> void:
	_test_timing(runner)
	_test_zero_frame_time(runner)
	_test_extra_delay(runner)
	_test_flip(runner)
	_test_placement_modes(runner)
	_test_anchor(runner)
	_test_end_behaviors(runner)
	_test_out_of_range_frame(runner)
	_test_events(runner)
	_test_finished_once(runner)
	_test_pause(runner)
	_test_pixel(runner)

func _image() -> Image:
	var image = Image.create(CEL_SIZE * 4, CEL_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color(1, 1, 1, 0))
	for cel_index in 4:
		image.set_pixel(cel_index * CEL_SIZE, 0, Color(1, 1, 1, 1))
	return image

func _placement(frame: int, point_x: int = 0, point_y: int = 0, extra: int = 0, flip: bool = false) -> Dictionary:
	return {"frame": frame, "x": point_x, "y": point_y, "extra": extra, "flip": flip}

func _player(sequence: Dictionary, frame_time: int = 125, loops: bool = false, rewinds: bool = false, anchor: int = 0) -> RrkAnimationPlayer:
	var player = RrkAnimationPlayer.new()
	var cels: Array = []
	for cel_index in 4:
		cels.append({"atlas_x": cel_index * CEL_SIZE, "atlas_y": 0, "width": CEL_SIZE, "height": CEL_SIZE})
	player.load_sheet({
		"frame_time": frame_time, "loops": loops, "rewinds": rewinds, "anchor": anchor,
		"cels": cels, "sequences": {"main": sequence, "other": {"placements": [_placement(2)]}},
	}, _image())
	return player

func _sequence(placements: Array, mode: int = 0, events: Array = []) -> Dictionary:
	return {"mode": mode, "placements": placements, "events": events}

func _test_timing(runner: Node) -> void:
	for frame_time in [125, 100]:
		var player = _player(_sequence([_placement(0), _placement(1), _placement(2)]), frame_time)
		player.play_sequence("main")
		runner.assert_true(player.current_cel == 0, "play_sequence shows the first placement at once")
		player.advance(frame_time - 1)
		runner.assert_true(player.current_cel == 0, "no step before the frame time at " + str(frame_time))
		player.advance(1)
		runner.assert_true(player.current_cel == 1, "one step at the frame time " + str(frame_time))
		player.advance(frame_time * 2)
		runner.assert_true(player.current_cel == 2 and not player.playing, "carry over steps further and the last frame holds at " + str(frame_time))
		player.free()

func _test_zero_frame_time(runner: Node) -> void:
	var player = _player(_sequence([_placement(0), _placement(1)]), 0)
	player.play_sequence("main")
	player.advance(100000)
	runner.assert_true(player.current_cel == 0 and player.playing, "frame time 0 never advances")
	player.free()

func _test_extra_delay(runner: Node) -> void:
	var player = _player(_sequence([_placement(0), _placement(1, 0, 0, 2), _placement(2)]))
	player.play_sequence("main")
	player.advance(125)
	player.advance(125 * 2)
	runner.assert_true(player.current_cel == 1, "extra delay 2 holds the placement for three frame times")
	player.advance(125)
	runner.assert_true(player.current_cel == 2, "placement with extra delay ends after frame time times three")
	player.free()

func _test_flip(runner: Node) -> void:
	var player = _player(_sequence([_placement(0, 0, 0, 0, true), _placement(1, 0, 0, 0, true), _placement(2)]))
	player.play_sequence("main")
	runner.assert_true(player.mirrored, "flip toggles the mirror on")
	player.advance(125)
	runner.assert_true(not player.mirrored, "second flip toggles the mirror off")
	player.free()

func _test_placement_modes(runner: Node) -> void:
	var placements = [_placement(0, 10, 20), _placement(1, 5, 5), _placement(2, 1, 1)]
	var absolute = _player(_sequence(placements, 0))
	absolute.play_sequence("main")
	absolute.advance(125)
	runner.assert_true(absolute.placed_position() == Vector2i(5, 5), "mode 0 places absolutely")
	var relative = _player(_sequence(placements, 1))
	relative.set_placed_position(Vector2i(100, 100))
	relative.play_sequence("main")
	relative.advance(125)
	runner.assert_true(relative.placed_position() == Vector2i(115, 125), "mode 1 accumulates onto the current position")
	var origin = _player(_sequence(placements, 4))
	origin.set_placed_position(Vector2i(100, 100))
	origin.play_sequence("main")
	origin.advance(125)
	runner.assert_true(origin.placed_position() == Vector2i(105, 105), "mode 4 offsets from the stored origin, not the current position")
	for player in [absolute, relative, origin]:
		player.free()

func _test_anchor(runner: Node) -> void:
	var expectations = [Vector2i(50, 60), Vector2i(46, 60), Vector2i(50, 56), Vector2i(46, 56)]
	for anchor in 4:
		var player = _player(_sequence([_placement(0, 50, 60)]), 125, false, false, anchor)
		player.play_sequence("main")
		runner.assert_true(player.cel_origin == expectations[anchor], "anchor " + str(anchor) + " draws the cel from the right corner")
		player.free()

func _test_end_behaviors(runner: Node) -> void:
	var placements = [_placement(0), _placement(1), _placement(2)]
	var looping = _player(_sequence(placements), 125, true)
	var finished = [0]
	looping.sequence_finished.connect(func(_name): finished[0] += 1)
	looping.play_sequence("main")
	looping.advance(125 * 3)
	runner.assert_true(looping.current_cel == 0 and looping.playing and finished[0] == 0, "loop wraps to the first placement and never finishes")
	looping.advance(125 * 30)
	runner.assert_true(looping.playing and finished[0] == 0, "loop keeps playing")
	var rewinding = _player(_sequence(placements), 125, false, true)
	var rewound = [0]
	rewinding.sequence_finished.connect(func(_name): rewound[0] += 1)
	rewinding.play_sequence("main")
	rewinding.advance(125 * 3)
	runner.assert_true(rewinding.current_cel == 0 and not rewinding.playing and rewound[0] == 1, "rewind returns to the first placement and finishes")
	var holding = _player(_sequence(placements))
	holding.play_sequence("main")
	holding.advance(125 * 10)
	runner.assert_true(holding.current_cel == 2 and not holding.playing, "hold keeps the last placement")
	for player in [looping, rewinding, holding]:
		player.free()

func _test_out_of_range_frame(runner: Node) -> void:
	var player = _player(_sequence([_placement(1), _placement(99), _placement(-1), _placement(3)]))
	player.play_sequence("main")
	player.advance(125)
	runner.assert_true(player.current_cel == 1, "a frame past the sheet is ignored and the cel stays")
	player.advance(125)
	runner.assert_true(player.current_cel == 1, "a negative frame is ignored")
	player.advance(125)
	runner.assert_true(player.current_cel == 3, "later valid frames show again")
	player.free()

func _test_events(runner: Node) -> void:
	var pool = TlcSoundPool.new()
	var stream = AudioStreamWAV.new()
	stream.data = PackedByteArray([0, 0, 0, 0])
	pool.register_stream("TEST:beep", stream)
	var events = [
		{"frame": 0, "type": 0, "sound": "TEST:beep"},
		{"frame": 1, "type": 1, "value": 7},
		{"frame": 1, "type": 2, "value": 250},
	]
	var player = _player(_sequence([_placement(0), _placement(1), _placement(2)], 0, events))
	player.sound_pool = pool
	var values: Array = []
	player.screen_event.connect(func(value): values.append(value))
	player.play_sequence("main")
	runner.assert_true(pool.playing_handles().size() == 1, "type 0 plays its sound through the pool")
	player.advance(125)
	runner.assert_true(values == [7], "type 1 emits the screen event value once")
	player.advance(125 + 249)
	runner.assert_true(player.current_cel == 1, "type 2 delays the next frame by its value")
	player.advance(1)
	runner.assert_true(player.current_cel == 2 and values == [7], "the delayed frame arrives and events do not repeat")
	player.free()
	pool.free()

func _test_finished_once(runner: Node) -> void:
	var player = _player(_sequence([_placement(0), _placement(1)]))
	var names: Array = []
	player.sequence_finished.connect(func(finished_name): names.append(finished_name))
	player.play_sequence("main")
	player.advance(125 * 20)
	player.advance(125 * 20)
	runner.assert_true(names == ["main"], "sequence_finished fires once with the sequence name")
	runner.assert_true(player.play_sequence("other") and player.current_cel == 2, "another sequence can start by name")
	runner.assert_true(not player.play_sequence("missing"), "an unknown sequence is refused")
	player.free()

func _test_pause(runner: Node) -> void:
	var player = _player(_sequence([_placement(0), _placement(1)]))
	player.play_sequence("main")
	player.pause()
	player.advance(1000)
	runner.assert_true(player.current_cel == 0, "paused player does not advance")
	player.resume()
	player.advance(125)
	runner.assert_true(player.current_cel == 1, "resumed player advances")
	player.free()

func _test_pixel(runner: Node) -> void:
	var player = _player(_sequence([_placement(0, 10, 10, 0, true)]))
	player.play_sequence("main")
	runner.assert_true(player.mirrored, "pixel test uses a mirrored cel")
	runner.assert_true(player.current_cel_pixel(Vector2(10 + CEL_SIZE - 1, 10)), "mirrored opaque pixel sits on the right")
	runner.assert_true(not player.current_cel_pixel(Vector2(10, 10)), "transparent pixel misses")
	runner.assert_true(not player.current_cel_pixel(Vector2(9, 10)) and not player.current_cel_pixel(Vector2(10, 14)), "outside the cel misses")
	player.free()
