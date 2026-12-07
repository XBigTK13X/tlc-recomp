extends Rr2Screen

enum Command { CHARACTER, DELETE_LETTER, DELETE_LETTER_BUTTON, PLAY, SCROLL_UP, SCROLL_DOWN, ROW }
enum SignInButton { DELETE_LETTER, DELETE_NAME, PLAY, EXIT }

const MAX_QUEUED_COMMANDS = 99
const LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const KEY_SPOT_PREFIX = "key_"
const ROW_SPOT_PREFIX = "row_"
const BUTTON_SPOTS = ["delete_letter", "delete_name", "play", "exit"]
const BUTTON_SHEETS = [Rr2Assets.SIGN_IN_DELETE_LETTER_BUTTON, Rr2Assets.SIGN_IN_DELETE_NAME_BUTTON, Rr2Assets.SIGN_IN_PLAY_BUTTON, Rr2Assets.SIGN_IN_EXIT_BUTTON]
const GREYABLE_BUTTONS = [SignInButton.DELETE_LETTER, SignInButton.DELETE_NAME, SignInButton.PLAY]
const SCROLL_UP_SPOT = "scroll_up"
const SCROLL_DOWN_SPOT = "scroll_down"

var roster: TlcSignInRoster = null
var roster_view: TlcRosterView = null
var keys: Array[TlcActor] = []
var key_letters: TlcKeyLetters = null
var buttons: Array[TlcActor] = []
var greyed = false
var _commands: Array = []
var _key_running = false
var _button_running = false
var _greeting_over = false

func enter() -> void:
	show_scene(Rr2Assets.SIGN_IN_PALETTE, Rr2Assets.SIGN_IN_BACKGROUND)
	stage.set_actor_step_ticks(Rr2Assets.SIGN_IN_STEP_TICKS)
	_create_keys()
	_create_buttons()
	for row in TlcSignInRoster.VISIBLE_ROWS:
		var row_rect = Rr2Assets.SIGN_IN_ROW_RECT
		hotspots.add_rect(ROW_SPOT_PREFIX + str(row), Rect2i(row_rect.position + Vector2i(0, row * Rr2Assets.SIGN_IN_ROW_HOTSPOT_PITCH), row_rect.size))
	hotspots.add_rect(SCROLL_UP_SPOT, Rr2Assets.SIGN_IN_SCROLL_UP_RECT)
	hotspots.add_rect(SCROLL_DOWN_SPOT, Rr2Assets.SIGN_IN_SCROLL_DOWN_RECT)
	roster = TlcSignInRoster.create(module.session.profile_names())
	roster_view = TlcRosterView.create(stage.pack.font(Rr2Assets.SIGN_IN_FONTS[2]), _roster_style())
	stage.actor_layer.add_child(roster_view)
	stage.actor_layer.move_child(roster_view, 0)
	_after_roster_change()
	_greet()

func exit() -> void:
	stop_sound()
	stage.set_actor_step_ticks(1)
	if roster_view != null:
		stage.actor_layer.remove_child(roster_view)
		roster_view.free()
		roster_view = null

func on_tick() -> void:
	key_letters.update()
	if _key_running or _button_running or _commands.is_empty():
		return
	_run(_commands.pop_front())

func on_hotspot(spot_name: String) -> void:
	if spot_name.begins_with(KEY_SPOT_PREFIX):
		var key_index = int(spot_name.trim_prefix(KEY_SPOT_PREFIX))
		_enqueue(Command.CHARACTER, TlcSignInRoster.SPACE if key_index == Rr2Assets.SIGN_IN_SPACE_KEY_INDEX else LETTERS[key_index])
	elif spot_name.begins_with(ROW_SPOT_PREFIX):
		_enqueue(Command.ROW, int(spot_name.trim_prefix(ROW_SPOT_PREFIX)))
	elif spot_name == SCROLL_UP_SPOT:
		_enqueue(Command.SCROLL_UP)
	elif spot_name == SCROLL_DOWN_SPOT:
		_enqueue(Command.SCROLL_DOWN)
	elif spot_name == BUTTON_SPOTS[SignInButton.DELETE_LETTER]:
		_enqueue(Command.DELETE_LETTER_BUTTON)
	elif spot_name == BUTTON_SPOTS[SignInButton.DELETE_NAME]:
		_press_delete_name()
	elif spot_name == BUTTON_SPOTS[SignInButton.PLAY]:
		_press_play()
	elif spot_name == BUTTON_SPOTS[SignInButton.EXIT]:
		_press_exit()

func on_key(keycode: Key) -> void:
	if keycode >= KEY_A and keycode <= KEY_Z:
		_enqueue(Command.CHARACTER, LETTERS[keycode - KEY_A])
	elif keycode == KEY_SPACE:
		keys[Rr2Assets.SIGN_IN_SPACE_KEY_INDEX].resume()
		_enqueue(Command.CHARACTER, TlcSignInRoster.SPACE)
	elif keycode == KEY_BACKSPACE:
		_enqueue(Command.DELETE_LETTER)
	elif keycode == KEY_ENTER or keycode == KEY_KP_ENTER:
		_enqueue(Command.PLAY)
	elif keycode == KEY_UP:
		_enqueue(Command.SCROLL_UP)
	elif keycode == KEY_DOWN:
		_enqueue(Command.SCROLL_DOWN)
	elif keycode == KEY_ESCAPE:
		_press_exit()

func is_idle() -> bool:
	return not _key_running and not _button_running and _commands.is_empty()

func _end_greeting() -> void:
	if _greeting_over:
		return
	_greeting_over = true
	stop_sound()

func _enqueue(command: Command, value: Variant = null) -> void:
	_end_greeting()
	if _commands.size() < MAX_QUEUED_COMMANDS:
		_commands.append([command, value])

func _run(entry: Array) -> void:
	match entry[0]:
		Command.CHARACTER:
			_type(entry[1])
		Command.DELETE_LETTER:
			_delete_letter()
		Command.DELETE_LETTER_BUTTON:
			_press_delete_letter()
		Command.PLAY:
			_press_play()
		Command.SCROLL_UP:
			roster.scroll_up()
			_after_roster_change()
		Command.SCROLL_DOWN:
			roster.scroll_down()
			_after_roster_change()
		Command.ROW:
			roster.select_row(entry[1])
			_after_roster_change()

func _greet() -> void:
	if not await say_line(Rr2Assets.SIGN_IN_ENTRY_SPEECH) or _greeting_over:
		return
	await say_line(Rr2Assets.SIGN_IN_FOLLOW_UP_SPEECH)
	_greeting_over = true

func _type(character: String) -> void:
	var result = roster.type_character(character)
	if result == TlcSignInRoster.TypeResult.ROSTER_FULL:
		_button_running = true
		_commands.clear()
		module.open_message_dialog(Rr2Assets.DIALOG_ROSTER_FULL_MESSAGE, false, _on_roster_full_answered)
		return
	if result != TlcSignInRoster.TypeResult.ACCEPTED:
		return
	_after_roster_change()
	if roster.has_pending():
		module.menu_visited = false
	if character == TlcSignInRoster.SPACE:
		sound_channel().play(Rr2Assets.SIGN_IN_SPACE_KEY_SOUND, Rr2Assets.SIGN_IN_PRIORITY, TlcSoundChannel.Category.EFFECT)
		_animate_key(keys[Rr2Assets.SIGN_IN_SPACE_KEY_INDEX])
		return
	var variant = stage.random.randi_range(0, Rr2Assets.LETTER_SOUND_VARIANTS - 1)
	start_line(Rr2Assets.letter_sound(character, variant))
	_animate_key(keys[LETTERS.find(character.to_upper())])

func _animate_key(key: TlcActor) -> void:
	_key_running = true
	key.resume()
	if not await sequence.until_held(key):
		return
	if not await sequence.until_sound_idle():
		return
	_key_running = false

func _delete_letter() -> void:
	roster.delete_letter()
	_after_roster_change()

func _press_button(button: SignInButton) -> bool:
	_button_running = true
	buttons[button].resume()
	return await sequence.until_held(buttons[button])

func _press_delete_letter() -> void:
	if greyed or not await _press_button(SignInButton.DELETE_LETTER):
		return
	_delete_letter()
	_button_running = false

func _press_delete_name() -> void:
	_end_greeting()
	if greyed or _button_running or not await _press_button(SignInButton.DELETE_NAME):
		return
	_commands.clear()
	module.open_message_dialog(Rr2Assets.DIALOG_DELETE_NAME_MESSAGE, true, _on_delete_name_answered)

func _on_delete_name_answered(accepted: bool) -> void:
	_button_running = false
	if not accepted:
		return
	if module.session.delete_profile(roster.delete_selected()):
		module.session.save()
	_after_roster_change()

func _on_roster_full_answered(_accepted: bool) -> void:
	_button_running = false

func _press_play() -> void:
	_end_greeting()
	if _button_running:
		return
	if roster.is_empty():
		stop_sound()
		start_line(Rr2Assets.SIGN_IN_ENTRY_SPEECH)
		return
	if not await _press_button(SignInButton.PLAY):
		return
	_commands.clear()
	if roster.has_pending():
		module.session.create_profile(roster.pending_name())
	if module.sign_in(roster.selected_name()):
		module.show_main_menu()

func _press_exit() -> void:
	_end_greeting()
	if _button_running or not await _press_button(SignInButton.EXIT):
		return
	_button_running = false
	module.open_quit_dialog(true)

func _after_roster_change() -> void:
	_set_greyed(roster.is_empty())
	roster_view.show_roster(roster)

func _set_greyed(value: bool) -> void:
	if value == greyed:
		return
	greyed = value
	var track = Rr2Assets.SignInButtonTrack.GREYED if greyed else Rr2Assets.SignInButtonTrack.NORMAL
	for button in GREYABLE_BUTTONS:
		_show_held(buttons[button], track)

func _show_held(actor: TlcActor, track: int) -> void:
	actor.play(track)
	actor.step()

func _create_keys() -> void:
	key_letters = TlcKeyLetters.new()
	key_letters.font = stage.pack.font(Rr2Assets.SIGN_IN_FONTS[0])
	key_letters.ink = Rr2Assets.SIGN_IN_KEY_LETTER_INK
	key_letters.baseline_rise = Rr2Assets.SIGN_IN_KEY_LETTER_BASELINE_RISE
	key_letters.pressed_cel = Rr2Assets.SIGN_IN_KEY_PRESSED_CEL
	key_letters.pressed_offset = Rr2Assets.SIGN_IN_KEY_PRESSED_OFFSET
	for ii in Rr2Assets.SIGN_IN_KEY_COUNT:
		var key = create_placed_actor(Rr2Assets.SIGN_IN_KEY, Rr2Assets.SIGN_IN_LAYER, Rr2Assets.sign_in_key_position(ii))
		_show_held(key, Rr2Assets.SheetTrack.FIRST)
		add_hotspot_for_actor_cel(KEY_SPOT_PREFIX + str(ii), key)
		keys.append(key)
		if ii != Rr2Assets.SIGN_IN_SPACE_KEY_INDEX:
			key_letters.add_key(key, LETTERS[ii])

func _create_buttons() -> void:
	for ii in BUTTON_SHEETS.size():
		var button = create_placed_actor(BUTTON_SHEETS[ii], Rr2Assets.SIGN_IN_LAYER, Rr2Assets.sign_in_button_position(ii))
		_show_held(button, Rr2Assets.SheetTrack.FIRST)
		add_hotspot_for_actor_cel(BUTTON_SPOTS[ii], button)
		buttons.append(button)

func _roster_style() -> TlcRosterView.Style:
	var style = TlcRosterView.Style.new()
	style.bar = Rr2Assets.SIGN_IN_ROW_RECT
	style.bar_ink = Rr2Assets.SIGN_IN_ROSTER_BAR_INK
	style.text_origin = Rr2Assets.SIGN_IN_NAME_BASELINE
	style.row_stride = Rr2Assets.SIGN_IN_ROW_DRAW_PITCH
	style.row_ink = Rr2Assets.SIGN_IN_ROSTER_INK
	style.typed_ink = Rr2Assets.SIGN_IN_TYPED_INK
	style.completion_ink = Rr2Assets.SIGN_IN_COMPLETION_INK
	return style
