extends Rr1Screen

const SignInRosterView = preload("res://game/rr1/screen/sign_in_roster_view.gd")

enum Command { CHARACTER, DELETE_LETTER, DELETE_LETTER_BUTTON, DELETE_NAME_BUTTON, DELETE_NAME_CONFIRMED, PLAY, SCROLL_UP, SCROLL_DOWN, ROW }
enum SignInButton { DELETE_LETTER, DELETE_NAME, PLAY, EXIT }

const KEY_LAYER = 10
const BUTTON_LAYER = 10
const LETTER_LABEL_Z_INDEX = 1
const MAX_QUEUED_COMMANDS = 99
const LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const KEY_SPOT_PREFIX = "key_"
const ROW_SPOT_PREFIX = "row_"
const BUTTON_SPOTS = ["delete_letter", "delete_name", "play", "exit"]
const SCROLL_UP_SPOT = "scroll_up"
const SCROLL_DOWN_SPOT = "scroll_down"

var roster: Rr1SignInRoster = null
var roster_view = null
var keys: Array[TlcActor] = []
var key_letters: Array = []
var buttons: Array[TlcActor] = []
var play_inactive = false
var _commands: Array = []
var _busy = false
var _exit_running = false
var _greeting_over = false

func enter() -> void:
	show_scene(Rr1Assets.SIGN_IN_PALETTE, Rr1Assets.SIGN_IN_BACKGROUND)
	var letter_font = stage.pack.font(Rr1Assets.SIGN_IN_KEY_LETTER_FONT)
	for ii in Rr1Assets.SIGN_IN_KEY_COUNT:
		var key = create_placed_actor(Rr1Assets.SIGN_IN_KEY, KEY_LAYER, Rr1Assets.sign_in_key_position(ii))
		key.resume()
		add_hotspot_for_actor_cel(KEY_SPOT_PREFIX + str(ii), key)
		keys.append(key)
		key_letters.append(_create_key_letter(key, ii, letter_font))
	for ii in Rr1Assets.SIGN_IN_BUTTONS.size():
		var button = create_placed_actor(Rr1Assets.SIGN_IN_BUTTONS[ii], BUTTON_LAYER, Rr1Assets.sign_in_button_position(ii))
		button.resume()
		add_hotspot_for_actor_cel(BUTTON_SPOTS[ii], button)
		buttons.append(button)
	for row in Rr1SignInRoster.VISIBLE_ROWS:
		var row_rect = Rr1Assets.SIGN_IN_ROSTER_HOTSPOT
		hotspots.add_rect(ROW_SPOT_PREFIX + str(row), Rect2i(row_rect.position + Vector2i(0, row * Rr1Assets.SIGN_IN_ROSTER_HOTSPOT_STRIDE), row_rect.size))
	hotspots.add_rect(SCROLL_UP_SPOT, Rr1Assets.SIGN_IN_SCROLL_UP_HOTSPOT)
	hotspots.add_rect(SCROLL_DOWN_SPOT, Rr1Assets.SIGN_IN_SCROLL_DOWN_HOTSPOT)
	roster = Rr1SignInRoster.create(module.session.profile_names())
	roster_view = SignInRosterView.create(stage.pack.font(Rr1Assets.SIGN_IN_NAME_FONT))
	stage.actor_layer.add_child(roster_view)
	stage.actor_layer.move_child(roster_view, 0)
	_after_roster_change()
	_greet()

func exit() -> void:
	stop_sound()
	if roster_view != null:
		stage.actor_layer.remove_child(roster_view)
		roster_view.free()
		roster_view = null

func on_tick() -> void:
	_update_key_letters()
	if _busy or _exit_running or _commands.is_empty():
		return
	_run(_commands.pop_front())

func on_hotspot(spot_name: String) -> void:
	if spot_name.begins_with(KEY_SPOT_PREFIX):
		var key_index = int(spot_name.trim_prefix(KEY_SPOT_PREFIX))
		_enqueue(Command.CHARACTER, Rr1SignInRoster.SPACE if key_index == Rr1Assets.SIGN_IN_SPACE_KEY_INDEX else LETTERS[key_index])
	elif spot_name.begins_with(ROW_SPOT_PREFIX):
		_enqueue(Command.ROW, int(spot_name.trim_prefix(ROW_SPOT_PREFIX)))
	elif spot_name == SCROLL_UP_SPOT:
		_enqueue(Command.SCROLL_UP)
	elif spot_name == SCROLL_DOWN_SPOT:
		_enqueue(Command.SCROLL_DOWN)
	elif spot_name == BUTTON_SPOTS[SignInButton.DELETE_LETTER]:
		_enqueue(Command.DELETE_LETTER_BUTTON)
	elif spot_name == BUTTON_SPOTS[SignInButton.DELETE_NAME]:
		_enqueue(Command.DELETE_NAME_BUTTON)
	elif spot_name == BUTTON_SPOTS[SignInButton.PLAY]:
		_enqueue(Command.PLAY)
	elif spot_name == BUTTON_SPOTS[SignInButton.EXIT]:
		_start_exit()

func on_key(keycode: Key) -> void:
	if keycode >= KEY_A and keycode <= KEY_Z:
		_enqueue(Command.CHARACTER, LETTERS[keycode - KEY_A])
	elif keycode == KEY_SPACE:
		_enqueue(Command.CHARACTER, Rr1SignInRoster.SPACE)
	elif keycode == KEY_BACKSPACE:
		_enqueue(Command.DELETE_LETTER)
	elif keycode == KEY_ENTER or keycode == KEY_KP_ENTER:
		_enqueue(Command.PLAY)
	elif keycode == KEY_UP:
		_enqueue(Command.SCROLL_UP)
	elif keycode == KEY_DOWN:
		_enqueue(Command.SCROLL_DOWN)
	elif keycode == KEY_ESCAPE:
		_start_exit()

func is_idle() -> bool:
	return not _busy and not _exit_running and _commands.is_empty()

func _enqueue(command: Command, value: Variant = null) -> void:
	if not _greeting_over:
		_greeting_over = true
		stop_sound()
	if _commands.size() < MAX_QUEUED_COMMANDS:
		_commands.append([command, value])

func _run(entry: Array) -> void:
	match entry[0]:
		Command.CHARACTER:
			_type(entry[1])
		Command.DELETE_LETTER:
			roster.delete_letter()
			_after_roster_change()
		Command.DELETE_LETTER_BUTTON:
			_press_delete_letter()
		Command.DELETE_NAME_BUTTON:
			_press_delete_name()
		Command.DELETE_NAME_CONFIRMED:
			_delete_selected_name()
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
	if not await say_line(Rr1Assets.SIGN_IN_TYPE_NAME_PROMPT) or _greeting_over:
		return
	await say_line(Rr1Assets.SIGN_IN_FOLLOW_UP)
	_greeting_over = true

func _type(character: String) -> void:
	var result = roster.type_character(character)
	if result == Rr1SignInRoster.TypeResult.ROSTER_FULL:
		_busy = true
		module.open_message_dialog(Rr1Assets.DIALOG_ROSTER_FULL, false, _on_dialog_answered)
		return
	if result != Rr1SignInRoster.TypeResult.ACCEPTED:
		return
	_after_roster_change()
	if character == Rr1SignInRoster.SPACE:
		start_line(Rr1Assets.SIGN_IN_SPACE_KEY_SOUND)
		_animate_key(keys[Rr1Assets.SIGN_IN_SPACE_KEY_INDEX])
		return
	var variant = stage.random.randi_range(0, Rr1Assets.LETTER_SOUND_VARIANTS - 1)
	start_line(Rr1Assets.letter_sound(character, variant))
	_animate_key(keys[LETTERS.find(character.to_upper())])

func _animate_key(key: TlcActor) -> void:
	_busy = true
	key.resume()
	if not await sequence.until_held(key):
		return
	if not await sequence.until_sound_idle():
		return
	_busy = false

func _press_delete_letter() -> void:
	_busy = true
	buttons[SignInButton.DELETE_LETTER].resume()
	if not await sequence.until_held(buttons[SignInButton.DELETE_LETTER]):
		return
	roster.delete_letter()
	_after_roster_change()
	_busy = false

func _press_delete_name() -> void:
	_busy = true
	buttons[SignInButton.DELETE_NAME].resume()
	if not await sequence.until_held(buttons[SignInButton.DELETE_NAME]):
		return
	module.open_message_dialog(Rr1Assets.DIALOG_DELETE_NAME, true, _on_delete_name_answered)

func _on_delete_name_answered(accepted: bool) -> void:
	if accepted:
		_commands.push_front([Command.DELETE_NAME_CONFIRMED, null])
	_busy = false

func _on_dialog_answered(_accepted: bool) -> void:
	_busy = false

func _delete_selected_name() -> void:
	var removed = roster.delete_selected()
	if module.session.delete_profile(removed):
		module.session.save()
	_after_roster_change()

func _press_play() -> void:
	if roster.is_empty():
		start_line(Rr1Assets.SIGN_IN_TYPE_NAME_PROMPT)
		return
	_busy = true
	buttons[SignInButton.PLAY].resume()
	if not await sequence.until_held(buttons[SignInButton.PLAY]):
		return
	var session = module.session
	if roster.has_pending():
		session.create_profile(roster.pending_name())
	session.set_active_profile(roster.selected_name())
	session.save()
	module.show_station_hub()

func _start_exit() -> void:
	if _exit_running:
		return
	_exit_running = true
	buttons[SignInButton.EXIT].resume()
	if not await sequence.until_held(buttons[SignInButton.EXIT]):
		return
	module.open_quit_dialog()
	_exit_running = false

func _after_roster_change() -> void:
	_set_play_inactive(roster.is_empty())
	roster_view.show_roster(roster)

func _set_play_inactive(inactive: bool) -> void:
	if inactive == play_inactive:
		return
	play_inactive = inactive
	var track = Rr1Assets.SignInPlayButtonTrack.INACTIVE if inactive else Rr1Assets.SignInPlayButtonTrack.ACTIVE
	buttons[SignInButton.PLAY].play(track)

func _create_key_letter(key: TlcActor, key_index: int, letter_font: TlcBitmapFont) -> TlcTextLabel:
	if key_index == Rr1Assets.SIGN_IN_SPACE_KEY_INDEX:
		return null
	var label = TlcTextLabel.create(letter_font, LETTERS[key_index], Rr1Assets.SIGN_IN_KEY_LETTER_INK, key.base_position)
	label.z_index = LETTER_LABEL_Z_INDEX
	key.add_child(label)
	_place_key_letter(key, label, FIRST_CEL)
	return label

func _place_key_letter(key: TlcActor, label: TlcTextLabel, cel: int) -> void:
	var cel_size = key.sheet.cel_size(cel)
	var offset = Rr1Assets.SIGN_IN_KEY_PRESSED_OFFSET if cel == Rr1Assets.SIGN_IN_KEY_PRESSED_CEL else 0
	var point = key.base_position + Vector2i((cel_size.x - label.measure(label.text)) / 2 + offset, cel_size.y + offset - Rr1Assets.SIGN_IN_KEY_LETTER_BASELINE_RISE)
	if point != label.anchor_point:
		label.place(point)

func _update_key_letters() -> void:
	for ii in keys.size():
		var label: TlcTextLabel = key_letters[ii]
		if label == null:
			continue
		var cel = keys[ii].drawn_cels[0].cel if not keys[ii].drawn_cels.is_empty() else FIRST_CEL
		_place_key_letter(keys[ii], label, cel)
