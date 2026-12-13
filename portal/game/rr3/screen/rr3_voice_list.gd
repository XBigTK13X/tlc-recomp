class_name Rr3VoiceList
extends RefCounted

var screen: Rr3Screen = null
var speaking = false

static func create(list_screen: Rr3Screen) -> Rr3VoiceList:
	var voices = Rr3VoiceList.new()
	voices.screen = list_screen
	return voices

func run(actor: TlcActor, entries: Array) -> bool:
	var played = entries if screen.module.session.voice_enabled() else []
	for ii in range(0, played.size(), 2):
		if not await screen.sequence.wait_ticks(played[ii]):
			return false
		speaking = true
		var heard = await screen.say_line(played[ii + 1])
		speaking = false
		if not heard:
			return false
	return await screen.sequence.until_finished(actor)
