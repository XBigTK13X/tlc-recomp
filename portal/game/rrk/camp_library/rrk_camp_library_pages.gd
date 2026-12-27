class_name RrkCampLibraryPages
extends RefCounted

const SPOT_CHARACTER = "character_"
const SPOT_OPTION = "option_"
const SPOT_LEFT = "left"
const SPOT_RIGHT = "right"
const SPOT_SENTENCE = "sentence"
const SPOT_NORTH = "north"
const CHARACTER_COUNT = 4
const FRAME_COUNT = 4

var screen: RrkCampScreen = null
var rules: RrkCampLibraryRules = null
var face: RrkTextFace = null
var characters: Array = []
var frames: Array = []
var icons: Array = []
var pictures: Array = [null, null, null, null]
var turn: RrkAnimationPlayer = null
var left_arrow: RrkAnimationPlayer = null
var right_arrow: RrkAnimationPlayer = null
var right_disabled: RrkAnimationPlayer = null
var sentence: RrkTextBlock = null
var turning = false
var _turn_done: Callable = Callable()

func _init(owner_screen: RrkCampScreen, story_rules: RrkCampLibraryRules, text_face: RrkTextFace) -> void:
	screen = owner_screen
	rules = story_rules
	face = text_face
	for ii in CHARACTER_COUNT:
		characters.append(_hidden(RrkAssets.LIBRARY_SELECT_CHARACTER, RrkAssets.LIBRARY_LAYER_CHOICE))
		place(characters[ii], RrkAssets.LIBRARY_PICTURE_SEQUENCE, ii)
	for ii in FRAME_COUNT:
		frames.append(_hidden(RrkAssets.LIBRARY_FRAME, RrkAssets.LIBRARY_LAYER_FRAME))
	turn = _hidden(RrkAssets.LIBRARY_PAGE_TURN, RrkAssets.LIBRARY_LAYER_TURN)
	turn.sequence_finished.connect(_on_turn_finished)
	left_arrow = _arrow(RrkAssets.LIBRARY_LEFT_ENABLED)
	right_arrow = _arrow(RrkAssets.LIBRARY_RIGHT_ENABLED)
	right_disabled = _arrow(RrkAssets.LIBRARY_RIGHT_DISABLED)

func show_characters() -> void:
	clear_page()
	for player in characters:
		player.visible = true
	_hide_arrows()

func hide_characters() -> void:
	for player in characters:
		player.visible = false

func open_page() -> void:
	clear_page()
	hide_characters()
	_build_icons()
	_build_pictures(rules.page)
	_show_chosen_frame()
	_show_sentence(rules.page)
	refresh_arrows()

func clear_page() -> void:
	for box in frames:
		box.visible = false
	for icon in icons:
		screen.free_player(icon)
	icons.clear()
	for ii in pictures.size():
		screen.free_player(pictures[ii])
		pictures[ii] = null
	if sentence != null:
		screen.release_widget(sentence)
		sentence = null

func show_reading(page_index: int) -> void:
	_build_pictures(page_index)
	_show_sentence(page_index)

func hide_all() -> void:
	clear_page()
	hide_characters()
	_hide_arrows()
	turn.visible = false

func choose(option: int) -> bool:
	if not rules.choose(option):
		return false
	_build_pictures(rules.page)
	_show_chosen_frame()
	_show_sentence(rules.page)
	refresh_arrows()
	return true

func refresh_arrows() -> void:
	left_arrow.visible = rules.page > 0
	var ready = rules.can_go_forward()
	right_arrow.visible = ready
	right_disabled.visible = not ready

func show_box(option: int, shown: bool) -> void:
	if option < 0 or option >= rules.option_count(rules.page):
		return
	if not shown and option == rules.chosen(rules.page):
		return
	var box: RrkAnimationPlayer = frames[option]
	box.visible = shown
	if shown:
		var sequences = RrkAssets.LIBRARY_FRAME_FIRST_SEQUENCE if rules.page == 0 else RrkAssets.LIBRARY_FRAME_THREE_SEQUENCE
		place(box, sequences[option], 0)

func play_turn(forward: bool, done: Callable) -> void:
	turning = true
	_turn_done = done
	clear_page()
	_hide_arrows()
	turn.visible = true
	turn.play_sequence(RrkAssets.LIBRARY_PAGE_TURN_FORWARD if forward else RrkAssets.LIBRARY_PAGE_TURN_BACKWARD)

func highlight(word_count: int) -> void:
	if sentence != null:
		sentence.set_highlight(word_count, RrkAssets.LIBRARY_INK_HIGHLIGHT)

func add_spots() -> void:
	var hotspots = screen.hotspots
	hotspots.add_rect(SPOT_SENTENCE, RrkAssets.LIBRARY_SENTENCE_CLICK_RECT)
	hotspots.add_rect(SPOT_NORTH, RrkAssets.LIBRARY_NORTH_RECT)
	screen.spot_cursors[SPOT_NORTH] = RrkAssets.CURSOR_ARROW_NORTH
	hotspots.add_rect(SPOT_LEFT, _rect_of(left_arrow))
	hotspots.add_rect(SPOT_RIGHT, _rect_of(right_arrow))
	for ii in icons.size():
		hotspots.add_rect(SPOT_OPTION + str(ii), _rect_of(icons[ii]))

func add_character_spots() -> void:
	screen.hotspots.add_rect(SPOT_NORTH, RrkAssets.LIBRARY_NORTH_RECT)
	screen.spot_cursors[SPOT_NORTH] = RrkAssets.CURSOR_ARROW_NORTH
	for ii in characters.size():
		screen.hotspots.add_rect(SPOT_CHARACTER + str(ii), _rect_of(characters[ii]))

func character_rect(index: int) -> Rect2i:
	return _rect_of(characters[index])

func _build_icons() -> void:
	var page = rules.page
	var sheet = _icon_sheet()
	for ii in rules.option_count(page):
		var icon = screen.load_sheet(sheet, RrkAssets.LIBRARY_LAYER_ICON)
		place(icon, RrkAssets.LIBRARY_ICON_SEQUENCE, ii)
		icons.append(icon)

func _icon_sheet() -> String:
	match rules.page:
		0:
			return RrkAssets.LIBRARY_PLACE
		1:
			return RrkAssets.library_weather_sheet(rules.place)
		2:
			return RrkAssets.library_animal_sheet(rules.place)
	return RrkAssets.library_action_sheet(rules.character, rules.place)

func _picture_sheet(page_index: int) -> String:
	match page_index:
		0:
			return RrkAssets.LIBRARY_PLACE
		1:
			return RrkAssets.library_weather_sheet(rules.place)
		2:
			return RrkAssets.library_animal_sheet(rules.place)
	return RrkAssets.library_action_sheet(rules.character, rules.place)

func _build_pictures(last_page: int) -> void:
	for ii in pictures.size():
		screen.free_player(pictures[ii])
		pictures[ii] = null
		if ii > last_page or rules.chosen(ii) == RrkCampLibraryRules.NONE:
			continue
		var picture = screen.load_sheet(_picture_sheet(ii), RrkAssets.LIBRARY_LAYER_PICTURE_FIRST + ii)
		if ii == 0:
			place(picture, RrkAssets.LIBRARY_PLACE_SEQUENCES[rules.place], 0)
		else:
			place(picture, RrkAssets.LIBRARY_PICTURE_SEQUENCE, rules.chosen(ii))
		pictures[ii] = picture

func _show_chosen_frame() -> void:
	for ii in frames.size():
		frames[ii].visible = false
	var chosen = rules.chosen(rules.page)
	if chosen != RrkCampLibraryRules.NONE:
		show_box(chosen, true)

func _show_sentence(page_index: int) -> void:
	if sentence != null:
		screen.release_widget(sentence)
	var text = screen.module.host.pack.text(rules.text_key(page_index))
	sentence = RrkTextBlock.make_words(face, text, RrkAssets.LIBRARY_INK_BLACK, RrkAssets.LIBRARY_TEXT_RECT.size.x, RrkAssets.LIBRARY_TEXT_RECT.position)
	sentence.z_index = screen.layer_base + RrkAssets.LIBRARY_LAYER_TEXT
	screen.add_widget(sentence)

func _hide_arrows() -> void:
	left_arrow.visible = false
	right_arrow.visible = false
	right_disabled.visible = false

func _hidden(sheet_key: String, layer: int) -> RrkAnimationPlayer:
	var player = screen.load_sheet(sheet_key, layer)
	player.visible = false
	return player

func _arrow(sheet_key: String) -> RrkAnimationPlayer:
	var player = _hidden(sheet_key, RrkAssets.LIBRARY_LAYER_ARROW)
	var position = RrkAssets.LIBRARY_ARROW_LEFT_POSITION if sheet_key == RrkAssets.LIBRARY_LEFT_ENABLED else RrkAssets.LIBRARY_ARROW_RIGHT_POSITION
	player.set_placed_position(position)
	player.show_cel(0)
	return player

static func place(player: RrkAnimationPlayer, sequence_name: String, index: int) -> void:
	var placement = player.sequences[sequence_name].placements[index]
	player.set_placed_position(Vector2i(int(placement.x), int(placement.y)))
	player.show_cel(int(placement.frame))

func _rect_of(player: RrkAnimationPlayer) -> Rect2i:
	return Rect2i(player.placed_position(), player.cel_regions[player.current_cel].size)

func _on_turn_finished(sequence_name: String) -> void:
	if not turning or (sequence_name != RrkAssets.LIBRARY_PAGE_TURN_FORWARD and sequence_name != RrkAssets.LIBRARY_PAGE_TURN_BACKWARD):
		return
	turning = false
	turn.visible = false
	var done = _turn_done
	_turn_done = Callable()
	if done.is_valid():
		done.call()
