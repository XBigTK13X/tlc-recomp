class_name RrkCountingLakeSpike
extends RefCounted

const ARCADE_SEQUENCE = "Arcade"
const DUMP_SEQUENCE = "Dump"
const GO_BACK_PREFIX = "GoBack"
const FIRST_COVER = "Crop1"
const SECOND_COVER = "Crop2"
const COVER_SWAP_FRAME = 92
const VOLUME_STEP_FRAMES = 4
const VOLUME_FLOOR_DB = -20.0
const VOLUME_FULL_FRAME = 100
const VOLUME_DB_PER_FRAME = 0.2
const SLOW_LOOP = "ARCADESLOW"
const FAST_LOOP = "ARCADEFAST"
const SLOW_SPEED = 1

var screen: RrkCampScreen = null
var spike: RrkAnimationPlayer = null
var first_cover: RrkAnimationPlayer = null
var second_cover: RrkAnimationPlayer = null
var racing = false
var held = false
var frame_reached = 0
var frame_time = 0
var loop_handle = TlcSoundPool.NO_HANDLE
var on_win: Callable = Callable()

func _init(owner_screen: RrkCampScreen) -> void:
	screen = owner_screen

func build(sprite_layer: int, cover_layer: int) -> void:
	spike = screen.load_sheet(RrkAssets.COUNTING_LAKE_SPIKE, sprite_layer)
	first_cover = screen.load_sheet(RrkAssets.COUNTING_LAKE_SPIKE, cover_layer)
	second_cover = screen.load_sheet(RrkAssets.COUNTING_LAKE_SPIKE, cover_layer)
	place_cover(first_cover, FIRST_COVER)
	place_cover(second_cover, SECOND_COVER)
	spike.placement_entered.connect(_on_placement)
	spike.sequence_finished.connect(_on_finished)
	hide_all()

func place_cover(player: RrkAnimationPlayer, sequence_name: String) -> void:
	var placement: Dictionary = player.sequences[sequence_name].placements[0]
	player.set_placed_position(Vector2i(int(placement.x), int(placement.y)))
	player.show_cel(int(placement.frame))

func hide_all() -> void:
	for player in [spike, first_cover, second_cover]:
		if player != null:
			player.visible = false

func is_shown() -> bool:
	return spike != null and spike.visible

func start(speed: int, level: int, stage: int) -> void:
	if speed <= 0 or spike == null:
		return
	if racing:
		release()
		return
	racing = true
	held = false
	frame_reached = 0
	frame_time = RrkCountingLakeRules.race_frame_ms(level, stage, speed)
	spike.frame_time_milliseconds = frame_time
	spike.paused = false
	spike.visible = true
	first_cover.visible = true
	second_cover.visible = false
	spike.play_sequence(ARCADE_SEQUENCE)
	frame_reached = spike.placement_index
	var key = RrkAssets.counting_lake_sound(SLOW_LOOP if speed == SLOW_SPEED else FAST_LOOP)
	screen.played_clips.append(key)
	loop_handle = screen.pool.play(key, TlcSoundChannel.Category.EFFECT, VOLUME_FLOOR_DB, true)

func hold() -> void:
	if racing:
		held = true
		sync_pause(false)

func release() -> void:
	held = false
	sync_pause(false)

func sync_pause(frozen: bool) -> void:
	if spike != null:
		spike.paused = frozen or held

func stop_race() -> void:
	racing = false
	held = false
	if loop_handle != TlcSoundPool.NO_HANDLE:
		screen.pool.stop(loop_handle)
		loop_handle = TlcSoundPool.NO_HANDLE
	spike.paused = false
	spike.frame_time_milliseconds = RrkAssets.COUNTING_LAKE_SPIKE_REST_MILLISECONDS

func reset() -> void:
	stop_race()
	spike.stop()
	hide_all()

func rows_back_steps() -> Array:
	if not is_shown():
		return []
	var back_name = GO_BACK_PREFIX + str(RrkCountingLakeRules.go_back_number(frame_reached))
	return [
		RrkCountingLakeTalker.call_step(_begin_rows_back),
		RrkCountingLakeTalker.play_step(spike, back_name),
		RrkCountingLakeTalker.call_step(reset),
	]

func dump_steps() -> Array:
	return [
		RrkCountingLakeTalker.call_step(_begin_dump),
		RrkCountingLakeTalker.play_step(spike, DUMP_SEQUENCE),
	]

func _begin_rows_back() -> void:
	stop_race()

func _begin_dump() -> void:
	stop_race()

func _on_placement(sequence_name: String, index: int) -> void:
	if sequence_name != ARCADE_SEQUENCE:
		return
	frame_reached = index
	if index == COVER_SWAP_FRAME:
		first_cover.visible = false
		second_cover.visible = true
	if index % VOLUME_STEP_FRAMES == 0 and loop_handle != TlcSoundPool.NO_HANDLE:
		var volume = minf(0.0, (index - VOLUME_FULL_FRAME) * VOLUME_DB_PER_FRAME)
		screen.pool.set_volume_db(loop_handle, volume)

func _on_finished(sequence_name: String) -> void:
	if sequence_name == ARCADE_SEQUENCE and racing and on_win.is_valid():
		stop_race()
		on_win.call()
