class_name RrfSignInButtons
extends RefCounted

const PREVIOUS = "previous"
const NEXT = "next"
const ERASE = "erase"
const NEW = "new"
const ENTER = "enter"
const QUIT = "quit"
const LETTER_PREFIX = "letter_"
const LETTER_COUNT = 27
const SPACE_INDEX = 26
const PRESSED_OFFSET = 1
const PRESS_TICKS = 2

var _actors: Dictionary = {}
var _rest_frames: Dictionary = {}
var _pressed_name = ""
var _held = false
var _ticks_left = 0

static func letter_name(index: int) -> String:
	return LETTER_PREFIX + str(index)

static func letter_character(index: int) -> String:
	return " " if index == SPACE_INDEX else char("A".unicode_at(0) + index)

static func names() -> Array:
	var all_names: Array = [PREVIOUS, NEXT, ERASE, NEW, ENTER, QUIT]
	for ii in LETTER_COUNT:
		all_names.append(letter_name(ii))
	return all_names

func build(screen: TlcShellScreen) -> void:
	_add(screen, PREVIOUS, RrfAssets.SIGN_IN_PREVIOUS_SHEET, 0)
	_add(screen, NEXT, RrfAssets.SIGN_IN_NEXT_SHEET, 0)
	_add(screen, ERASE, RrfAssets.SIGN_IN_BUTTON_SHEET, RrfAssets.SignInButtonFrame.ERASE)
	_add(screen, NEW, RrfAssets.SIGN_IN_BUTTON_SHEET, RrfAssets.SignInButtonFrame.NEW)
	_add(screen, ENTER, RrfAssets.SIGN_IN_BUTTON_SHEET, RrfAssets.SignInButtonFrame.ENTER)
	_add(screen, QUIT, RrfAssets.SIGN_IN_BUTTON_SHEET, RrfAssets.SignInButtonFrame.QUIT)
	for ii in LETTER_COUNT:
		_add(screen, letter_name(ii), RrfAssets.SIGN_IN_LETTER_SHEET, ii * 2)

func press(button_name: String, held: bool = false) -> void:
	release()
	_pressed_name = button_name
	_held = held
	_ticks_left = PRESS_TICKS
	_show(button_name, PRESSED_OFFSET)

func release() -> void:
	if _pressed_name != "":
		_show(_pressed_name, 0)
	_pressed_name = ""
	_held = false

func on_tick() -> void:
	if _held:
		return
	_ticks_left -= 1
	if _ticks_left <= 0:
		release()

func pressed_name() -> String:
	return _pressed_name

func _add(screen: TlcShellScreen, button_name: String, sheet_key: String, rest_frame: int) -> void:
	var actor = screen.create_placed_actor(sheet_key, 0, Vector2i.ZERO)
	_actors[button_name] = actor
	_rest_frames[button_name] = rest_frame
	_show(button_name, 0)
	screen.add_hotspot_for_actor_frame(button_name, actor, 0, rest_frame)

func _show(button_name: String, offset: int) -> void:
	_actors[button_name].show_frame(0, _rest_frames[button_name] + offset)
