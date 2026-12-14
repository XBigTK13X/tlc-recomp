class_name Rr3SneakPeekHosts
extends RefCounted

var screen: Rr3SneakPeekScreen = null
var left: Rr3CelSprite = null
var right: Rr3CelSprite = null
var left_standing = false
var right_standing = false
var _talker: Rr3CelSprite = null
var _talk_frames: Array = []
var _talk_index = 0

static func create(host_screen: Rr3SneakPeekScreen) -> Rr3SneakPeekHosts:
	var hosts = Rr3SneakPeekHosts.new()
	hosts.screen = host_screen
	var sheet = host_screen.stage.pack.sheet(Rr3Assets.SNEAK_PEEK_PLATES)
	hosts.left = Rr3CelSprite.create(sheet, 0, Vector2i.ZERO)
	hosts.right = Rr3CelSprite.create(sheet, 0, Vector2i.ZERO)
	_pose(hosts.left, Rr3Assets.SNEAK_PEEK_LEFT_REST)
	_pose(hosts.right, Rr3Assets.SNEAK_PEEK_RIGHT_REST)
	host_screen.board.host_holder.add_child(hosts.left)
	host_screen.board.host_holder.add_child(hosts.right)
	return hosts

func tick() -> void:
	if _talker == null:
		return
	_pose(_talker, _talk_frames[_talk_index % _talk_frames.size()])
	_talk_index += 1

func ask(entries: Array) -> bool:
	if not await _play(left, Rr3Assets.SNEAK_PEEK_LEFT_APPEAR):
		return false
	if not await _talk(left, Rr3Assets.SNEAK_PEEK_LEFT_TALK, entries, true):
		return false
	left_standing = not screen.was_cut()
	_pose(left, Rr3Assets.SNEAK_PEEK_LEFT_APPEAR.back() if left_standing else Rr3Assets.SNEAK_PEEK_LEFT_REST)
	return true

func leave_left() -> bool:
	left_standing = false
	return await _play(left, Rr3Assets.SNEAK_PEEK_LEFT_LEAVE)

func appear_right() -> bool:
	right_standing = true
	return await _play(right, Rr3Assets.SNEAK_PEEK_RIGHT_APPEAR)

func answer(entries: Array) -> bool:
	if not await _talk(right, Rr3Assets.SNEAK_PEEK_RIGHT_TALK, entries, false):
		return false
	_pose(right, Rr3Assets.SNEAK_PEEK_RIGHT_STANDING)
	return true

func leave_right() -> bool:
	right_standing = false
	return await _play(right, Rr3Assets.SNEAK_PEEK_RIGHT_LEAVE)

func _talk(host: Rr3CelSprite, frames: Array, entries: Array, click_cuts: bool) -> bool:
	_talker = host
	_talk_frames = frames
	_talk_index = 0
	tick()
	var finished = await screen.play_lines(entries, Rr3SneakPeekScreen.Phase.LINE, click_cuts)
	_talker = null
	return finished

func _play(host: Rr3CelSprite, frames: Array) -> bool:
	screen.phase = Rr3SneakPeekScreen.Phase.BUSY
	for frame in frames:
		_pose(host, frame)
		if not await screen.sequence.wait_ticks(1):
			return false
	return true

static func _pose(host: Rr3CelSprite, frame: Vector3i) -> void:
	host.show_cel(frame.x)
	host.position = Vector2(frame.y, frame.z)
