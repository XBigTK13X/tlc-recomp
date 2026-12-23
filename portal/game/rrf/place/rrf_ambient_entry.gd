class_name RrfAmbientEntry
extends RefCounted

enum State { WAITING, PENDING, PLAYING }

var actor: TlcActor = null
var steps: Array = []
var step_index = 0
var state = State.WAITING
var frame = 0
var _screen: RrfScreen = null

static func create(screen: RrfScreen, data: Dictionary) -> RrfAmbientEntry:
	var entry = RrfAmbientEntry.new()
	entry._screen = screen
	entry.steps = data.steps
	entry.actor = screen.create_actor(entry.steps[0].sheet, data.layer)
	entry._install()
	return entry

func step() -> Dictionary:
	return steps[step_index]

func sheet_key() -> String:
	return step().sheet

func frame_count() -> int:
	var count = 0
	while actor.sheet.frame_start(0, count) >= 0:
		count += 1
	return count

func is_waiting() -> bool:
	return state == State.WAITING

func is_playing() -> bool:
	return state != State.WAITING

func runs() -> bool:
	return step().runs

func is_timed() -> bool:
	return pointer_rect().size == Vector2i.ZERO

func pointer_rect() -> Rect2i:
	var pointer = step().pointer
	if pointer is Rect2i:
		return pointer
	if pointer != RrfAssets.AMBIENT_POINTER_FIRST_CEL:
		return Rect2i()
	var event = actor.sheet.frame_front_cel(0, 0)
	if event == null:
		return Rect2i()
	return Rect2i(Vector2i(event.offset_x, event.offset_y), actor.sheet.cel_size(event.code))

func contains(point: Vector2i) -> bool:
	return pointer_rect().has_point(point)

func request() -> void:
	state = State.PENDING

func start() -> void:
	state = State.PLAYING
	frame = 0
	actor.show_frame(0, frame)

func cut() -> void:
	if state == State.PLAYING and runs():
		frame = frame_count() - 1

func advance() -> bool:
	match state:
		State.WAITING:
			if runs():
				start()
				return true
		State.PENDING:
			start()
		State.PLAYING:
			frame += 1
			if frame >= frame_count():
				_finish()
			else:
				actor.show_frame(0, frame)
	return false

func animate() -> void:
	if state != State.PLAYING or frame >= frame_count():
		return
	frame += 1
	actor.show_frame(0, frame % frame_count())

func _finish() -> void:
	var follows_at_once = runs()
	step_index = (step_index + 1) % steps.size()
	_install()
	state = State.PENDING if follows_at_once else State.WAITING

func _install() -> void:
	actor.load_sheet(_screen.stage.pack.sheet(sheet_key()))
	actor.show_frame(0, 0 if step().shown else TlcActor.NO_END_FRAME)
