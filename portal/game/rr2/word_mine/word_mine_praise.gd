class_name Rr2WordMinePraise
extends RefCounted

var screen: Rr2WordMineScreen
var first_after_lesson: bool = false
var _unused: Array = []

static func create(praise_screen: Rr2WordMineScreen) -> Rr2WordMinePraise:
	var praise = Rr2WordMinePraise.new()
	praise.screen = praise_screen
	return praise

func take_index() -> int:
	if _unused.is_empty():
		_unused = range(Rr2WordMineScripts.PRAISES.size())
	return _unused.pop_at(screen.stage.random.randi_range(0, _unused.size() - 1))

func run(tile_index: int) -> bool:
	var script = _begin()
	var step_index = 0
	while step_index < script.size() and script[step_index] != Rr2WordMineScripts.PRAISE_END:
		if script[step_index] == Rr2WordMineScripts.PRAISE_SECOND_HALF:
			script = Rr2WordMineScripts.FIRST_PRAISE_SECOND_HALF
			step_index = 0
			screen.play_speech(Rr2Assets.WORD_MINE_FIRST_PRAISE_SPEECH[1])
			continue
		var actor = screen.board.show_praise(tile_index, script[step_index])
		if not await screen.sequence.until(func(): return actor.state == TlcActor.ActorState.HELD or not actor.is_active()):
			return false
		step_index += 1
	if not await screen.sequence.until_sound_idle():
		return false
	screen.board.hide_creature()
	return true

func _begin() -> Array:
	var channel: TlcSoundChannel = screen.sound_channel()
	if channel.is_category_muted(TlcSoundChannel.Category.SPEECH):
		return Rr2WordMineScripts.SILENT_PRAISE
	if first_after_lesson:
		first_after_lesson = false
		screen.play_speech(Rr2Assets.WORD_MINE_FIRST_PRAISE_SPEECH[0])
		return Rr2WordMineScripts.FIRST_PRAISE
	var praise_index = take_index()
	screen.play_speech(Rr2Assets.WORD_MINE_PRAISE_SPEECH[praise_index])
	return Rr2WordMineScripts.PRAISES[praise_index]
