class_name RrkSignInView
extends RefCounted

const UP_ARROW = "arrow_up"
const DOWN_ARROW = "arrow_down"
const PRACTICE_BUTTON = "practice"
const NEW_BUTTON = "new"
const START_BUTTON = "start"
const EXIT_BUTTON = "leave"
const DELETE_BUTTON = "delete"
const SPACE_BUTTON = "space"
const LETTER_PREFIX = "letter_"
const NORMAL_CEL = 0
const PRESSED_CEL = 1
const TEXT_LAYER_OFFSET = 1

var screen: RrkScreen = null
var players: Dictionary = {}
var base_cels: Dictionary = {}
var row_labels: Array = []
var highlight: TlcInkRect = null
var face: RrkTextFace = null
var pressed_name = ""

static func button_names() -> Array:
	return [PRACTICE_BUTTON, NEW_BUTTON, START_BUTTON, EXIT_BUTTON]

static func button_position(button_name: String) -> Vector2i:
	match button_name:
		PRACTICE_BUTTON:
			return RrkAssets.SIGN_IN_PRACTICE_POSITION
		NEW_BUTTON:
			return RrkAssets.SIGN_IN_NEW_POSITION
		START_BUTTON:
			return RrkAssets.SIGN_IN_START_POSITION
		EXIT_BUTTON:
			return RrkAssets.SIGN_IN_EXIT_POSITION
		DELETE_BUTTON:
			return RrkAssets.SIGN_IN_DELETE_POSITION
		SPACE_BUTTON:
			return RrkAssets.SIGN_IN_SPACE_POSITION
		UP_ARROW:
			return RrkAssets.SIGN_IN_ARROW_UP_POSITION
		DOWN_ARROW:
			return RrkAssets.SIGN_IN_ARROW_DOWN_POSITION
	return RrkAssets.sign_in_letter_position(int(button_name.trim_prefix(LETTER_PREFIX)))

static func letter_name(letter_index: int) -> String:
	return LETTER_PREFIX + str(letter_index)

func build(owner_screen: RrkScreen) -> void:
	screen = owner_screen
	var module: RrkModule = screen.module
	var font_file = module.host.pack.font_file(RrkAssets.SIGN_IN_FONT)
	face = RrkTextFace.create(font_file, RrkAssets.SIGN_IN_FONT_SIZE)
	highlight = TlcInkRect.create(Rect2i(), RrkAssets.SIGN_IN_INK_BLUE, true)
	highlight.visible = false
	screen.add_widget(highlight)
	_add_player(UP_ARROW, RrkAssets.SIGN_IN_ARROWS, RrkAssets.SIGN_IN_ARROW_UP_CEL)
	_add_player(DOWN_ARROW, RrkAssets.SIGN_IN_ARROWS, RrkAssets.SIGN_IN_ARROW_DOWN_CEL)
	_add_player(PRACTICE_BUTTON, RrkAssets.SIGN_IN_PRACTICE, 0)
	_add_player(NEW_BUTTON, RrkAssets.SIGN_IN_NEW, 0)
	_add_player(START_BUTTON, RrkAssets.SIGN_IN_START, 0)
	_add_player(EXIT_BUTTON, RrkAssets.SIGN_IN_EXIT, 0)
	for ii in RrkAssets.SIGN_IN_LETTER_COUNT:
		_add_player(letter_name(ii), RrkAssets.SIGN_IN_BUTTONS, ii * 2)
	_add_player(DELETE_BUTTON, RrkAssets.SIGN_IN_BUTTONS, RrkAssets.SIGN_IN_DELETE_CEL)
	_add_player(SPACE_BUTTON, RrkAssets.SIGN_IN_BUTTONS, RrkAssets.SIGN_IN_SPACE_CEL)

func release() -> void:
	for player in players.values():
		player.get_parent().remove_child(player)
		player.free()
	players.clear()
	base_cels.clear()

func button_rect(button_name: String) -> Rect2i:
	var player: RrkAnimationPlayer = players[button_name]
	return Rect2i(button_position(button_name), player.cel_regions[base_cels[button_name]].size)

func press(button_name: String) -> void:
	release_press()
	if not players.has(button_name):
		return
	pressed_name = button_name
	players[button_name].show_cel(base_cels[button_name] + PRESSED_CEL)

func release_press() -> void:
	if pressed_name != "" and players.has(pressed_name):
		players[pressed_name].show_cel(base_cels[pressed_name])
	pressed_name = ""

func show_arrows(up_enabled: bool, down_enabled: bool) -> void:
	_set_arrow(UP_ARROW, up_enabled)
	_set_arrow(DOWN_ARROW, down_enabled)

func arrow_visible(arrow_name: String) -> bool:
	return players[arrow_name].current_cel >= 0

func show_rows(rows: Array, selected_row: int, typed_text: String) -> void:
	for label in row_labels:
		screen.release_text_label(label)
	row_labels.clear()
	highlight.visible = false
	for row in RrkAssets.SIGN_IN_ROW_COUNT:
		var row_text = str(rows[row]) if row < rows.size() else ""
		var chosen = row == selected_row
		if chosen:
			highlight.place(Rect2i(RrkAssets.SIGN_IN_ROW_TEXT_X, RrkAssets.SIGN_IN_ROW_TOPS[row], RrkAssets.SIGN_IN_ROW_WIDTH, RrkAssets.SIGN_IN_ROW_HEIGHT))
			highlight.visible = true
		if row_text == "":
			continue
		var ink = RrkAssets.SIGN_IN_INK_WHITE if chosen else RrkAssets.SIGN_IN_INK_BLUE
		var baseline = Vector2i(RrkAssets.SIGN_IN_ROW_TEXT_X, RrkAssets.SIGN_IN_ROW_TOPS[row] + face.ascent())
		var label = RrkTextLabel.make(face, row_text, ink, baseline)
		screen.add_text_label(label)
		label.z_index = TEXT_LAYER_OFFSET
		row_labels.append(label)

func row_texts() -> Array:
	var texts: Array = []
	for label in row_labels:
		texts.append(label.text)
	return texts

func _set_arrow(arrow_name: String, enabled: bool) -> void:
	var player: RrkAnimationPlayer = players[arrow_name]
	if enabled:
		player.show_cel(base_cels[arrow_name])
	else:
		player.stop()

func _add_player(player_name: String, sheet_key: String, base_cel: int) -> void:
	var player = RrkSheetLoader.player(screen.module.host.pack, sheet_key, null)
	if player == null:
		return
	screen.stage.actor_layer.add_child(player)
	player.z_index = screen.layer_base + RrkAssets.SIGN_IN_BUTTON_LAYER
	player.set_placed_position(button_position(player_name))
	player.show_cel(base_cel)
	players[player_name] = player
	base_cels[player_name] = base_cel
