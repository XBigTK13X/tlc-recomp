class_name Rr3ClueHoundsHosts
extends RefCounted

const HOST_SOUND_BASE = 0

var screen: Rr3ClueHoundsScreen = null
var left: Rr3CelSprite = null
var right: Rr3CelSprite = null
var _skipped = false

static func create(host_screen: Rr3ClueHoundsScreen) -> Rr3ClueHoundsHosts:
	var hosts = Rr3ClueHoundsHosts.new()
	hosts.screen = host_screen
	var sheet = host_screen.stage.pack.sheet(Rr3Assets.CLUE_HOUNDS_HOSTS)
	hosts.left = Rr3CelSprite.create(sheet, Rr3Assets.CLUE_HOUNDS_LEFT_CEL, Rr3Assets.CLUE_HOUNDS_LEFT_HIDDEN_POSITION)
	hosts.right = Rr3CelSprite.create(sheet, Rr3Assets.CLUE_HOUNDS_RIGHT_CEL, Rr3Assets.CLUE_HOUNDS_RIGHT_HIDDEN_POSITION)
	host_screen.board.host_holder.add_child(hosts.left)
	host_screen.board.host_holder.add_child(hosts.right)
	return hosts

func skip() -> void:
	_skipped = true
	screen.stop_sound()

func ask(clip: String, sign_text: String, is_question: bool = false) -> bool:
	if not await _move(left, Rr3Assets.CLUE_HOUNDS_LEFT_APPEAR_TRACK, Rr3Assets.CLUE_HOUNDS_LEFT_POSITION):
		return false
	if is_question:
		screen.board.show_question(sign_text)
	else:
		screen.board.show_sign(sign_text)
	var talk = screen.board.play_sheet(Rr3Assets.CLUE_HOUNDS_LEFT_TALK, Rr3Assets.SheetTrack.FIRST, HOST_SOUND_BASE)
	left.visible = false
	if not await say(clip, talk):
		return false
	screen.release_actor(talk)
	left.visible = true
	return await _move(left, Rr3Assets.CLUE_HOUNDS_LEFT_LEAVE_TRACK, Rr3Assets.CLUE_HOUNDS_LEFT_HIDDEN_POSITION)

func say(clip: String, talk: Rr3SequenceActor = null) -> bool:
	_skipped = false
	screen.stop_sound()
	if screen.module.session.voice_enabled():
		screen.start_line(clip)
	else:
		screen.play_effect(Rr3Assets.CLUE_HOUNDS_HOST_EFFECT)
		clip = ""
	screen.phase = Rr3ClueHoundsScreen.Phase.LINE
	var finished = func():
		if _skipped:
			return true
		if clip == "":
			return talk == null or talk.is_finished()
		if not screen.sound_channel().is_playing_key(clip):
			return true
		if talk != null and talk.is_finished():
			talk.start()
		return false
	if not await screen.sequence.until(finished):
		return false
	screen.phase = Rr3ClueHoundsScreen.Phase.BUSY
	return true

func answer(runs: Array[TlcTextBlock.Run], clips: Array[String], praise_cel: int = -1) -> bool:
	if not await _move(right, Rr3Assets.CLUE_HOUNDS_RIGHT_APPEAR_TRACK, Rr3Assets.CLUE_HOUNDS_RIGHT_POSITION):
		return false
	screen.stop_sound()
	var effect = Rr3Assets.CLUE_HOUNDS_BUBBLE_EFFECT
	if praise_cel < 0:
		screen.board.show_feedback(runs)
	else:
		screen.board.show_praise(praise_cel)
		effect = Rr3Assets.CLUE_HOUNDS_SOLVED_EFFECT
	var voiced = screen.module.session.voice_enabled()
	if not voiced:
		screen.play_effect(Rr3Assets.CLUE_HOUNDS_HOST_EFFECT)
	if not await screen.sequence.wait_ms(Rr3Assets.ACTIVITY_POINT_MILLISECONDS):
		return false
	if not voiced:
		screen.play_effect(effect)
	var talk = screen.board.play_sheet(Rr3Assets.CLUE_HOUNDS_RIGHT_TALK, Rr3Assets.SheetTrack.FIRST, HOST_SOUND_BASE)
	right.visible = false
	var entries: Array = []
	for clip in clips:
		entries.append_array([0, clip])
	if not await screen.voices.talk(talk, entries):
		return false
	screen.release_actor(talk)
	right.visible = true
	return true

func dismiss() -> bool:
	screen.board.clear_feedback()
	return await _move(right, Rr3Assets.CLUE_HOUNDS_RIGHT_LEAVE_TRACK, Rr3Assets.CLUE_HOUNDS_RIGHT_HIDDEN_POSITION)

func _move(host: Rr3CelSprite, track: int, destination: Vector2i) -> bool:
	var actor = screen.board.play_sheet(Rr3Assets.CLUE_HOUNDS_HOSTS, track, HOST_SOUND_BASE)
	host.visible = false
	if not await screen.sequence.until_finished(actor):
		return false
	screen.release_actor(actor)
	host.position = Vector2(destination)
	host.visible = true
	return true
