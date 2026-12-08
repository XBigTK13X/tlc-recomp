class_name Rr2WordMineHeadList
extends RefCounted

signal track_started(track: int)

var screen: Rr2WordMineScreen
var running: bool = false
var _values: Array = []
var _next_index: int = 0

static func create(list_screen: Rr2WordMineScreen) -> Rr2WordMineHeadList:
	var head_list = Rr2WordMineHeadList.new()
	head_list.screen = list_screen
	return head_list

func start(values: Array) -> void:
	stop()
	var channel: TlcSoundChannel = screen.sound_channel()
	if values.is_empty() or channel.is_category_muted(TlcSoundChannel.Category.SPEECH):
		return
	_values = values
	running = true
	_advance()

func stop() -> void:
	running = false
	_values = []
	_next_index = 0

func tick() -> void:
	if not running:
		return
	var head = screen.board.head
	if head.is_active() and head.state != TlcActor.ActorState.HELD:
		return
	if _next_index >= _values.size():
		running = false
		return
	_advance()

func _advance() -> void:
	var value: int = _values[_next_index]
	_next_index += 1
	if value == Rr2WordMineScripts.BODY_CUE:
		screen.board.set_body(Rr2WordMineScripts.CUE_BODY_TRACK)
		value = _values[_next_index]
		_next_index += 1
	var track = maxi(value, Rr2Assets.SheetTrack.FIRST)
	screen.board.set_head(track)
	track_started.emit(track)
