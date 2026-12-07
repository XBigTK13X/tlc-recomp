extends Rr2IntroScreen

const PALETTE_ENTRIES = 256
const PALETTE_CHANNELS = 3

var rabbit_leaves_door: TlcActor = null
var rabbit_turns: TlcActor = null
var rabbit_points: TlcActor = null
var rabbit_runs_off: TlcActor = null
var steam_logo: TlcActor = null
var train_arrives: TlcActor = null
var train_face_turns: TlcActor = null
var train_face_talks: TlcActor = null
var train_drives_off: TlcActor = null
var train_face_holds: TlcActor = null
var copyright_labels: Array[TlcTextLabel] = []

func enter() -> void:
	super()
	show_scene(Rr2Assets.TITLE_PRESENTS_PALETTE, Rr2Assets.TITLE_PRESENTS_BACKGROUND)
	stage.set_actor_step_ticks(Rr2Assets.TITLE_STEP_TICKS)
	_draw_copyright()
	rabbit_leaves_door = create_placed_actor(Rr2Assets.TITLE_RABBIT_LEAVES_DOOR, Rr2Assets.TITLE_RABBIT_LAYER, Rr2Assets.TITLE_RABBIT_LEAVES_DOOR_POSITION)
	rabbit_turns = _scripted_actor(Rr2Assets.TITLE_RABBIT_TURNS, Rr2Assets.TITLE_RABBIT_TURNS_POSITION)
	rabbit_points = _scripted_actor(Rr2Assets.TITLE_RABBIT_POINTS, Rr2Assets.TITLE_RABBIT_POINTS_POSITION)
	rabbit_runs_off = _scripted_actor(Rr2Assets.TITLE_RABBIT_RUNS_OFF, Rr2Assets.TITLE_RABBIT_RUNS_OFF_POSITION)
	steam_logo = create_placed_actor(Rr2Assets.TITLE_STEAM_LOGO, Rr2Assets.TITLE_STEAM_LOGO_LAYER, Rr2Assets.TITLE_STEAM_LOGO_POSITION)
	train_arrives = create_placed_actor(Rr2Assets.TITLE_TRAIN_ARRIVES, Rr2Assets.TITLE_TRAIN_LAYER, Rr2Assets.TITLE_TRAIN_ARRIVES_POSITION)
	train_face_turns = _scripted_actor(Rr2Assets.TITLE_TRAIN_FACE_TURNS, Rr2Assets.TITLE_TRAIN_FACE_TURNS_POSITION)
	train_face_talks = _scripted_actor(Rr2Assets.TITLE_TRAIN_FACE_TALKS, Rr2Assets.TITLE_TRAIN_FACE_TALKS_POSITION)
	train_drives_off = _scripted_actor(Rr2Assets.TITLE_TRAIN_DRIVES_OFF, Rr2Assets.TITLE_TRAIN_DRIVES_OFF_POSITION)
	train_face_holds = _scripted_actor(Rr2Assets.TITLE_TRAIN_FACE_HOLDS, Rr2Assets.TITLE_TRAIN_FACE_HOLDS_POSITION)
	for actor in [rabbit_leaves_door, steam_logo, train_arrives]:
		actor.play(Rr2Assets.SheetTrack.FIRST)
	start_script(_run_script)

func advance() -> void:
	module.show_title_station()

func darkest_ink() -> int:
	var colors = stage.pack.palette_bytes(Rr2Assets.TITLE_PRESENTS_PALETTE)
	var darkest_index = 0
	var darkest_sum = PALETTE_ENTRIES * PALETTE_CHANNELS
	for ii in colors.size() / PALETTE_CHANNELS:
		var offset = ii * PALETTE_CHANNELS
		var channel_sum = colors[offset] + colors[offset + 1] + colors[offset + 2]
		if channel_sum < darkest_sum:
			darkest_sum = channel_sum
			darkest_index = ii
	return darkest_index

func _draw_copyright() -> void:
	var font = stage.pack.font(Rr2Assets.TITLE_COPYRIGHT_FONT)
	var ink = darkest_ink()
	var point = Rr2Assets.TITLE_COPYRIGHT_POSITION
	for line in module.copyright_lines():
		copyright_labels.append(add_background_label(TlcTextLabel.create(font, line, ink, point)))
		point.y += font.line_height()

func _scripted_actor(sheet_key: String, base_position: Vector2i) -> TlcActor:
	return create_placed_actor(sheet_key, Rr2Assets.TITLE_SCRIPTED_LAYER, base_position)

func _swap(leaving: TlcActor, arriving: TlcActor) -> void:
	leaving.hide_actor()
	arriving.play(Rr2Assets.SheetTrack.FIRST)

func _run_script() -> void:
	var lines = Rr2Assets.TITLE_PRESENTS_SPEECH
	if not await say_and_wait(Rr2Assets.TITLE_OPENING_MUSIC, TlcSoundChannel.Category.EFFECT):
		return
	if not await say_and_wait(lines[0]):
		return
	if not await wait_held(train_arrives):
		return
	if not await wait_held(rabbit_leaves_door):
		return
	_swap(train_arrives, train_face_turns)
	play_sound(lines[1], TlcSoundChannel.Category.SPEECH)
	_swap(rabbit_leaves_door, rabbit_turns)
	if not await wait_sound_end():
		return
	if not await wait_held(rabbit_turns):
		return
	if not await wait_held(train_face_turns):
		return
	_swap(rabbit_turns, rabbit_points)
	if not await say_and_wait(lines[2]):
		return
	if not await say_and_wait(lines[3]):
		return
	if not await wait_held(rabbit_points):
		return
	_swap(train_face_turns, train_face_talks)
	for line in [lines[4], lines[5], lines[6]]:
		if not await say_and_wait(line):
			return
	_swap(train_face_talks, train_face_holds)
	_swap(rabbit_points, rabbit_runs_off)
	if not await say_and_wait(lines[7]):
		return
	_swap(train_face_holds, train_drives_off)
	play_sound(Rr2Assets.TITLE_CLOSING_SOUND, TlcSoundChannel.Category.EFFECT)
	if not await wait_held(rabbit_runs_off):
		return
	if not await wait_held(train_drives_off):
		return
	if not await wait_sound_end():
		return
	advance()
