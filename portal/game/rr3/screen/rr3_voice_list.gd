class_name Rr3VoiceList
extends RefCounted

var screen: Rr3Screen = null
var speaking = false
var _talker: Rr3SequenceActor = null

static func create(list_screen: Rr3Screen) -> Rr3VoiceList:
	var voices = Rr3VoiceList.new()
	voices.screen = list_screen
	return voices

func tick() -> void:
	if _talker != null and _talker.is_finished():
		_talker.start()

func talk(actor: Rr3SequenceActor, entries: Array) -> bool:
	var voiced = not entries.is_empty() and screen.module.session.voice_enabled()
	_talker = actor if voiced else null
	var heard = await _play(entries)
	_talker = null
	if not heard:
		return false
	if voiced:
		actor.rest()
		return true
	return await screen.sequence.until_finished(actor)

func run(actor: Rr3SequenceActor, entries: Array) -> bool:
	if not await _play(entries):
		return false
	return await screen.sequence.until_finished(actor)

func _play(entries: Array) -> bool:
	var played = entries if screen.module.session.voice_enabled() else []
	for ii in range(0, played.size(), 2):
		if not await screen.sequence.wait_ticks(played[ii]):
			return false
		speaking = true
		var heard = await screen.say_line(played[ii + 1])
		speaking = false
		if not heard:
			return false
	return true
