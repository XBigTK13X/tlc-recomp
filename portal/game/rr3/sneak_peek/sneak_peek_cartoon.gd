class_name Rr3SneakPeekCartoon
extends RefCounted

enum CartoonButton { CARTOON, DONE, SPEAKER }

const SPOT_PREFIX = "button"
const NO_FOCUS = -1
const EFFECT_PRIORITY = 4
const BUTTON_LAYER_COUNT = 3

var screen: Rr3SneakPeekScreen = null
var buttons: Array[Rr3CelSprite] = []
var focus = 0
var actor: TlcActor = null
var sheet_key = ""
var bank_key = ""
var _effect = ""

static func create(cartoon_screen: Rr3SneakPeekScreen) -> Rr3SneakPeekCartoon:
	var cartoon = Rr3SneakPeekCartoon.new()
	cartoon.screen = cartoon_screen
	var sheet = cartoon_screen.stage.pack.sheet(Rr3Assets.SNEAK_PEEK_BUTTONS)
	for ii in BUTTON_LAYER_COUNT:
		var sprite = Rr3CelSprite.create(sheet, 0, Rr3Assets.SNEAK_PEEK_BUTTON_RECTS[ii].position)
		sprite.visible = false
		cartoon_screen.board.add_child(sprite)
		cartoon.buttons.append(sprite)
	return cartoon

func run() -> bool:
	screen.phase = Rr3SneakPeekScreen.Phase.BUSY
	screen.board.show_story_page(screen.rules.story.story_text)
	screen.frame.show_prompt(Rr3Assets.SNEAK_PEEK_PROMPT_CARTOON)
	var shown: Array = [CartoonButton.CARTOON, CartoonButton.DONE]
	if screen.module.session.voice_enabled():
		shown.append(CartoonButton.SPEAKER)
	if not await _animate(shown, Rr3Assets.SNEAK_PEEK_BUTTON_APPEAR):
		return false
	for button in shown:
		_add_spot(button)
	focus = CartoonButton.CARTOON
	_show_focus()
	while true:
		if not await screen.await_request(Rr3SneakPeekScreen.Phase.MENU):
			return false
		match screen.request():
			Rr3SneakPeekScreen.Request.DONE:
				return await _leave()
			Rr3SneakPeekScreen.Request.CARTOON:
				if not await _watch():
					return false
			Rr3SneakPeekScreen.Request.REPLAY:
				if not await _read_story():
					return false
	return false

func press(button: int) -> void:
	screen.play_effect(Rr3Assets.SNEAK_PEEK_EFFECT_BUTTON)
	buttons[button].show_cel(Rr3Assets.SNEAK_PEEK_BUTTON_PRESSED_CELS[button])
	var requests = [Rr3SneakPeekScreen.Request.CARTOON, Rr3SneakPeekScreen.Request.DONE, Rr3SneakPeekScreen.Request.REPLAY]
	screen.ask_for(requests[button])

func on_key(keycode: Key) -> void:
	if keycode == KEY_ENTER or keycode == KEY_KP_ENTER:
		press(CartoonButton.CARTOON if focus == CartoonButton.CARTOON else CartoonButton.DONE)
	elif [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT].has(keycode):
		focus = 1 - focus
		if focus > CartoonButton.SPEAKER:
			focus = NO_FOCUS
		_show_focus()

func sync_speaker() -> void:
	var wanted = screen.module.session.voice_enabled()
	var sprite = buttons[CartoonButton.SPEAKER]
	if wanted == sprite.visible:
		return
	sprite.visible = wanted
	sprite.show_cel(Rr3Assets.SNEAK_PEEK_BUTTON_UP_CELS[CartoonButton.SPEAKER])
	if wanted:
		_add_spot(CartoonButton.SPEAKER)
		return
	screen.hotspots.remove(SPOT_PREFIX + str(CartoonButton.SPEAKER))
	if focus == CartoonButton.SPEAKER:
		focus = CartoonButton.CARTOON
		_show_focus()

func _add_spot(button: int) -> void:
	screen.hotspots.add_rect(SPOT_PREFIX + str(button), Rr3Assets.SNEAK_PEEK_BUTTON_RECTS[button])

func _show_focus() -> void:
	for ii in buttons.size():
		var cels = Rr3Assets.SNEAK_PEEK_BUTTON_PRESSED_CELS if ii == focus else Rr3Assets.SNEAK_PEEK_BUTTON_UP_CELS
		buttons[ii].show_cel(cels[ii])

func _raise(button: int) -> void:
	buttons[button].show_cel(Rr3Assets.SNEAK_PEEK_BUTTON_UP_CELS[button])

func _animate(shown: Array, frame_lists: Array) -> bool:
	screen.play_effect(Rr3Assets.SNEAK_PEEK_EFFECT_BUTTON_MOVE)
	var longest = 0
	for button in shown:
		longest = maxi(longest, frame_lists[button].size())
	for ii in longest:
		for button in shown:
			var frames: Array = frame_lists[button]
			buttons[button].visible = true
			buttons[button].show_cel(frames[mini(ii, frames.size() - 1)])
		if not await screen.sequence.wait_ticks(1):
			return false
	return true

func _leave() -> bool:
	if not await screen.sequence.wait_ticks(Rr3Assets.SNEAK_PEEK_CHOICE_DELAY_TICKS):
		return false
	var shown: Array = []
	for ii in buttons.size():
		screen.hotspots.remove(SPOT_PREFIX + str(ii))
		if buttons[ii].visible:
			shown.append(ii)
	if not await _animate(shown, Rr3Assets.SNEAK_PEEK_BUTTON_LEAVE):
		return false
	for sprite in buttons:
		sprite.visible = false
	screen.board.clear_story()
	return true

func _read_story() -> bool:
	if not await screen.sequence.wait_ticks(Rr3Assets.SNEAK_PEEK_CHOICE_DELAY_TICKS):
		return false
	var entries: Array = []
	for ii in Rr3SneakPeekRules.QUESTION_COUNT:
		entries.append_array([0, Rr3Assets.peek_sentence_voice(screen.rules.level, screen.rules.story_index, ii)])
	if not await screen.play_lines(entries, Rr3SneakPeekScreen.Phase.READING, true):
		return false
	_raise(CartoonButton.SPEAKER)
	focus = CartoonButton.SPEAKER
	return true

func _watch() -> bool:
	if not await screen.sequence.wait_ticks(Rr3Assets.SNEAK_PEEK_CHOICE_DELAY_TICKS):
		return false
	screen.phase = Rr3SneakPeekScreen.Phase.CARTOON
	screen.stop_sound()
	var cartoon_set: Dictionary = Rr3Assets.SNEAK_PEEK_CARTOON_SETS[screen.rules.story.set]
	var sheets: Array = cartoon_set.sheets[screen.rules.story.cartoon - 1]
	bank_key = cartoon_set.bank
	screen.stage.set_palette(cartoon_set.palette)
	for ii in sheets.size():
		if sheets[ii] != "" and not await _play(sheets[ii], cartoon_set.backgrounds[ii], cartoon_set.offset):
			return false
	screen.board.clear_cartoon()
	screen.stage.set_palette(Rr3Assets.SNEAK_PEEK_PALETTE)
	screen.board.show_story_page(screen.rules.story.story_text)
	screen.frame.show_prompt(Rr3Assets.SNEAK_PEEK_PROMPT_DONE)
	_raise(CartoonButton.CARTOON)
	return true

func _play(cartoon_key: String, background_key: String, offset: Vector2i) -> bool:
	screen.board.show_cartoon(background_key)
	sheet_key = cartoon_key
	actor = TlcActor.new()
	actor.load_sheet(Rr3SheetPoses.layered(screen.stage.pack.sheet(cartoon_key)))
	screen.add_actor(actor, 0)
	actor.position = Vector2(offset)
	actor.screen_callback.connect(_on_sheet_sound)
	actor.play(Rr3Assets.SheetTrack.FIRST)
	if not await screen.sequence.until_finished(actor):
		return false
	if not await screen.sequence.until_sound_idle():
		return false
	screen.release_actor(actor)
	actor = null
	return true

func _on_sheet_sound(code: int, event: TlcAnimationEvent) -> void:
	var channel = screen.sound_channel()
	if code == Rr3Assets.EVENT_SOUND_STOP:
		if channel.is_playing_key(_effect):
			channel.stop()
		return
	if code != Rr3Assets.EVENT_SOUND_START:
		return
	_effect = screen.module.bank_sound(bank_key, event.offset_x)
	if _effect != "":
		channel.stop()
		channel.play(_effect, EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)
