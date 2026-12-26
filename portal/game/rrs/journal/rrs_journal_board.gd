class_name RrsJournalBoard
extends RefCounted

signal button_rested(button: String)

const DONE = "done"
const PRINT = "print"
const HELPER = "helper"
const BUTTONS = {DONE: RrsAssets.JOURNAL_DONE, PRINT: RrsAssets.JOURNAL_PRINT, HELPER: RrsAssets.JOURNAL_HELPER}
const BUTTON_REST = 1
const MARKER_SHOWN = 1
const CARET_TRACK = 0
const LINE_HEIGHT = 25
const REGION_KIND = "region"
const REGION_COUNT = 6
const NO_REGION = 0
const TYPING_COMMAND = "typing_area"

var composition: RrsComposition = null
var passage: TlcActor = null
var caret: TlcActor = null
var story: RrsStoryView = null
var beginning = ""
var marker: TlcActor = null
var _screen: RrsScreen = null
var _markers: Array = []
var _buttons: Dictionary = {}

static func create(screen: RrsScreen, level_row: Dictionary, marker_keys: Array) -> RrsJournalBoard:
	var board = RrsJournalBoard.new()
	board._screen = screen
	board._build(level_row, marker_keys)
	return board

func button_actor(button: String) -> TlcActor:
	return _buttons[button]

func press(button: String) -> void:
	var actor = button_actor(button)
	actor.show_event(BUTTON_REST)
	actor.resume()

func button_rect(button: String) -> Rect2i:
	return composition.row_rect(composition.find_row(BUTTONS[button]))

func button_at(location: Vector2i) -> String:
	for button: String in BUTTONS:
		if button_rect(button).has_point(location):
			return button
	return ""

func region_at(location: Vector2i) -> int:
	var found = NO_REGION
	for row_index in composition.rows.size():
		var row: Dictionary = composition.rows[row_index]
		var number = absi(int(row.lookup_number))
		if row.kind == REGION_KIND and number <= REGION_COUNT and composition.row_rect(row_index).has_point(location):
			found = number
	return found

func marker_actor(region: int) -> TlcActor:
	var key = str(_markers[region - 1])
	return composition.actor(int(key.get_slice(":", 1)))

func show_marker(region: int) -> void:
	hide_marker()
	marker = marker_actor(region)
	marker.show_event(MARKER_SHOWN)

func hide_marker() -> void:
	if marker != null:
		marker.hide_actor()
	marker = null

func release() -> void:
	if story == null:
		return
	story.close_keyboard()
	story.get_parent().remove_child(story)
	story.free()
	story = null

func _build(level_row: Dictionary, marker_keys: Array) -> void:
	_markers = marker_keys
	composition = _screen.composition(str(level_row.composition))
	var caret_key = str(composition.rows[composition.find_row(RrsAssets.JOURNAL_CARET)].key)
	composition.rows = composition.rows.filter(_is_built)
	composition.build(_screen)
	for button: String in BUTTONS:
		_buttons[button] = composition.actor(BUTTONS[button])
		_buttons[button].show_event(BUTTON_REST)
		_buttons[button].held.connect(_on_button_held.bind(button))
	var layout = _screen.module.text_layout(str(level_row.text))
	var section = int(level_row.section)
	_build_passage(layout, section)
	_build_story(layout, section)
	caret = _screen.create_actor(caret_key, RrsAssets.JOURNAL_CARET_LAYER)
	story.caret_changed.connect(_on_caret_changed)

func _is_built(row: Dictionary) -> bool:
	var number = int(row.lookup_number)
	return number != RrsAssets.JOURNAL_CARET and number != RrsAssets.JOURNAL_RECORDER_REGION and number not in RrsAssets.JOURNAL_RECORDER

func _build_passage(layout: Dictionary, section: int) -> void:
	var font = _screen.stage.pack.font(RrsAssets.JOURNAL_TEXT_FONT)
	var drawn = RrsTextLayout.create(font, layout, section, 0, RrsAssets.JOURNAL_TEXT_INK, RrsAssets.JOURNAL_TEXT_INK)
	passage = _screen.add_actor(TlcActor.new(), RrsAssets.JOURNAL_TEXT_LAYER)
	passage.load_sheet(drawn.create_sheet())
	passage.set_base_position(drawn.origin)
	passage.show_event(0)

func _build_story(layout: Dictionary, section: int) -> void:
	for command in RrsTextLayout.find_section(layout, section).commands:
		if command.command != TYPING_COMMAND:
			continue
		var edges: Array = command.rectangle
		var corner = Vector2i(int(edges[0]), int(edges[1]))
		var box = Rect2i(corner, Vector2i(int(edges[2]), int(edges[3])) - corner)
		story = RrsStoryView.create(_screen.stage.pack.font(RrsAssets.JOURNAL_TEXT_FONT), box, LINE_HEIGHT)
		for line in command.lines:
			beginning += str(line) + "\n"
	_screen.stage.actor_layer.add_child(story)
	_screen.stage.actor_layer.move_child(story, 0)

func place_caret() -> void:
	_on_caret_changed(story.caret_point(), story.caret_shown())

func _on_caret_changed(point: Vector2i, shown: bool) -> void:
	if not shown:
		caret.hide_actor()
		return
	if not caret.is_active():
		caret.play(CARET_TRACK)
	caret.place_corner(point)

func _on_button_held(button: String) -> void:
	button_actor(button).show_event(BUTTON_REST)
	button_rested.emit(button)
