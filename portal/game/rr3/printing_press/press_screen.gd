class_name Rr3PressScreen
extends Rr3Screen

const PRINT_SPOT = "print"
const EXIT_SPOT = "exit"
const PLACEHOLDER = "%s"
const MISSING_ADVANCE = 0xff
const EXPORT_SEPARATOR = "\r\r"
const EXPORT_TITLE_PART = 0
const EXPORT_HEADING_FIRST_PART = 2
const EXPORT_HEADING_STRIDE = 2
const SAVED_MESSAGE = "Saved %s"
const FAILED_MESSAGE = "Could not save %s"
const SAVE_LABEL = "Save"
const CANCEL_LABEL = "Cancel"

var rules: Rr3PressRules = null
var board: Node2D = null
var page_view: Rr3PressPageView = null
var scroll_bar: TlcScrollBar = null
var preview: Node2D = null
var page_image: Image = null
var open_folder: Callable = Rr3PressPrinter.open_folder
var _font: TlcBitmapFont = null
var _picture_entries: Dictionary = {}
var _paper_stories: Dictionary = {}

func enter() -> void:
	stop_sound()
	stage.set_palette(Rr3Assets.PRESS_PALETTE)
	stage.set_background_texture(null)
	var font = stage.pack.font(Rr3Assets.FONT)
	var pictures = _pictures()
	var sizes = {}
	for picture in pictures:
		sizes[picture] = pictures[picture][Rr3PressPageView.SHEET].cel_size(pictures[picture][Rr3PressPageView.CEL])
	rules = Rr3PressRules.create(_advance.bind(font), sizes)
	_font = font
	_picture_entries = pictures
	_paper_stories = _stories()
	rules.build_page(_paper_stories, _byline(), module.ui_text(Rr3Assets.UI_PRESS_COPYRIGHT), _date_line())
	_clear_finished_flags()
	_build_board(font, pictures)
	add_options_button()
	hotspots.add_rect(PRINT_SPOT, Rr3Assets.PRESS_PRINT_RECT)
	hotspots.add_rect(EXIT_SPOT, Rr3Assets.PRESS_EXIT_RECT)

func exit() -> void:
	stop_sound()
	close_preview()
	if board != null:
		scroll_bar.cancel()
		board.get_parent().remove_child(board)
		board.queue_free()
		board = null

func options_screen_name() -> String:
	return Rr3MainMenuRules.PRINTING_PRESS

func options_button_rect() -> Rect2i:
	return Rr3Assets.PRESS_OPTIONS_BUTTON_RECT

func asks_on_back() -> bool:
	return true

func ask_to_leave() -> void:
	if is_previewing():
		close_preview()
		return
	scroll_bar.cancel()
	module.open_question(Rr3Assets.UI_LEAVE_PRESS, module.show_main_menu)

func scroll_to(row: int) -> void:
	if rules.set_top_row(row):
		page_view.refresh()
	scroll_bar.set_value(rules.top_row)

func print_page() -> void:
	scroll_bar.cancel()
	close_preview()
	page_image = Rr3PressPrinter.compose(rules, _font, _picture_entries)
	preview = Rr3PressPrinter.create_preview(page_image, stage.pack, SAVE_LABEL, CANCEL_LABEL)
	stage.stamp_layer.add_child(preview)

func is_previewing() -> bool:
	return preview != null

func close_preview() -> void:
	if preview == null:
		return
	preview.get_parent().remove_child(preview)
	preview.queue_free()
	preview = null
	page_image = null

func save_page() -> void:
	var directory = newspaper_directory()
	var saved = Rr3PressPrinter.write_image(page_image, directory)
	close_preview()
	_report(saved, Rr3PressPrinter.IMAGE_FILE)
	if saved:
		open_folder.call(directory)

func save_newspaper() -> void:
	var parts = module.ui_string_raw(Rr3Assets.UI_PRESS_EXPORT_FORMAT).split(EXPORT_SEPARATOR)
	var headings = {}
	for story in Rr3PressRules.Story.values():
		headings[story] = parts[EXPORT_HEADING_FIRST_PART + story * EXPORT_HEADING_STRIDE]
	var text = rules.export_text(headings, parts[EXPORT_TITLE_PART], _byline(), _paper_stories)
	_report(Rr3PressPrinter.write_text(text, newspaper_directory()), Rr3PressPrinter.TEXT_FILE)

func newspaper_directory() -> String:
	return Rr3PressPrinter.directory_for(module.session.save_path.get_base_dir(), module.session.active_profile)

func on_tick() -> void:
	scroll_bar.tick()

func zone_at(point: Vector2i) -> String:
	if is_previewing():
		if Rr3Assets.PRESS_PREVIEW_SAVE_RECT.has_point(point):
			return "save"
		return "cancel" if Rr3Assets.PRESS_PREVIEW_CANCEL_RECT.has_point(point) else ""
	return "scroll_bar" if scroll_bar.covers(point) else super(point)

func on_pointer(event: InputEventMouse) -> bool:
	if is_previewing():
		_click_preview(event)
		return true
	return scroll_bar.handle_input(event)

func can_toggle_options() -> bool:
	return super() and not is_previewing()

func on_hotspot(spot_name: String) -> void:
	if spot_name == OPTIONS_SPOT:
		scroll_bar.cancel()
		module.open_options()
	elif spot_name == PRINT_SPOT:
		print_page()
	elif spot_name == EXIT_SPOT:
		ask_to_leave()

func on_key(keycode: Key) -> void:
	if is_previewing():
		if keycode == KEY_ESCAPE:
			close_preview()
		elif keycode == KEY_ENTER or keycode == KEY_KP_ENTER:
			save_page()
		return
	match keycode:
		KEY_ESCAPE:
			ask_to_leave()
		KEY_ENTER, KEY_KP_ENTER:
			print_page()
		KEY_UP:
			scroll_to(rules.top_row - 1)
		KEY_DOWN:
			scroll_to(rules.top_row + 1)
		KEY_PAGEUP:
			scroll_to(rules.top_row - Rr3PressRules.VIEW_ROWS)
		KEY_PAGEDOWN:
			scroll_to(rules.top_row + Rr3PressRules.VIEW_ROWS)

func _click_preview(event: InputEventMouse) -> void:
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var point = Vector2i(event.position)
	if Rr3Assets.PRESS_PREVIEW_SAVE_RECT.has_point(point):
		save_page()
	elif Rr3Assets.PRESS_PREVIEW_CANCEL_RECT.has_point(point):
		close_preview()

func _report(saved: bool, file_name: String) -> void:
	module.open_dialog((SAVED_MESSAGE if saved else FAILED_MESSAGE) % file_name, [Rr3QuestionDialog.OK], Rr3QuestionDialog.OK, Callable())

func _advance(code: int, font: TlcBitmapFont) -> int:
	var advance = int(font.glyph_for(code).advance)
	return 0 if advance == MISSING_ADVANCE else advance

func _pictures() -> Dictionary:
	var pack = stage.pack
	var strip_sheet = pack.sheet(Rr3Assets.PRESS_PICTURES)
	var pictures = {
		Rr3PressRules.Picture.LEFT_MASTHEAD: Rr3PressPageView.picture_entry(pack.sheet(Rr3Assets.PRESS_LEFT_MASTHEAD), FIRST_CEL),
		Rr3PressRules.Picture.RIGHT_MASTHEAD: Rr3PressPageView.picture_entry(pack.sheet(Rr3Assets.PRESS_RIGHT_MASTHEAD), FIRST_CEL),
		Rr3PressRules.Picture.END_STRIP: Rr3PressPageView.picture_entry(strip_sheet, Rr3Assets.PRESS_END_STRIP_CEL),
	}
	var headlines = [Rr3PressRules.Picture.SCOOP_HEADLINE, Rr3PressRules.Picture.CLUE_HEADLINE, Rr3PressRules.Picture.PEEK_HEADLINE, Rr3PressRules.Picture.ED_HEADLINE]
	for ii in headlines.size():
		pictures[headlines[ii]] = Rr3PressPageView.picture_entry(strip_sheet, Rr3Assets.PRESS_HEADLINE_CELS[ii])
	return pictures

func _stories() -> Dictionary:
	var profile_name = module.session.active_profile
	var stories = {}
	for story in Rr3PressRules.Story.values():
		var saved = module.session.story(profile_name, Rr3Session.ACTIVITIES[story])
		stories[story] = Rr3PressRules.paper_text(story, _raw_story(saved), profile_name)
	return stories

func _raw_story(saved: Dictionary) -> String:
	if saved.has("text"):
		return saved.text
	if not saved.has("text_id"):
		return ""
	var entry = module.text_by_id(int(saved.text_id))
	if entry.has("text"):
		return entry.text
	var records: Array = entry.get("records", [])
	return records[0].text if not records.is_empty() else ""

func _byline() -> String:
	return module.ui_text(Rr3Assets.UI_PRESS_BYLINE).replace(PLACEHOLDER, module.session.active_profile)

func _date_line() -> String:
	var weekdays = range(Rr3Assets.UI_PRESS_WEEKDAY_COUNT).map(func(ii): return module.ui_text(Rr3Assets.UI_PRESS_WEEKDAY_PREFIX + str(ii)))
	var months = range(Rr3Assets.UI_PRESS_MONTH_COUNT).map(func(ii): return module.ui_text(Rr3Assets.UI_PRESS_MONTH_PREFIX + str(ii)))
	var format = {"format": module.ui_text(Rr3Assets.UI_PRESS_DATE_FORMAT)}
	return Rr3PressRules.date_text(format, weekdays, months, Time.get_date_dict_from_system())

func _clear_finished_flags() -> void:
	var session = module.session
	for activity in Rr3Session.ACTIVITIES:
		session.set_finished(session.active_profile, activity, false)
	session.save()

func _build_board(font: TlcBitmapFont, pictures: Dictionary) -> void:
	board = Node2D.new()
	board.use_parent_material = true
	stage.stamp_layer.add_child(board)
	_fill(Rr3Assets.PRESS_SCREEN_RECT, Rr3Assets.PRESS_SCREEN_INK)
	_outlines(Rr3Assets.PRESS_LEFT_OUTLINE_RECT, Rr3Assets.PRESS_LEFT_OUTLINE_COUNT)
	_fill(Rr3Assets.PRESS_LEFT_FRAME_RECT, Rr3Assets.PRESS_FRAME_INK)
	_outlines(Rr3Assets.PRESS_RIGHT_OUTLINE_RECT, Rr3Assets.PRESS_RIGHT_OUTLINE_COUNT)
	board.add_child(TlcInkRect.create(Rr3Assets.PRESS_PANEL_OUTLINE_RECT, Rr3Assets.PRESS_FRAME_INK, false))
	_fill(Rr3Assets.PRESS_PANEL_RECT, Rr3Assets.PRESS_PANEL_INK)
	_fill(Rr3Assets.PRESS_PAGE_RECT, Rr3Assets.PRESS_PAPER_INK)
	scroll_bar = TlcScrollBar.create(Rr3Assets.PRESS_SCROLL_RECT, Rr3Assets.PRESS_SCROLL_INK, Rr3Assets.PRESS_SCROLL_TRACK_INK, Rr3Assets.PRESS_SCROLL_DISABLED_INK, Rr3Assets.PRESS_SCROLL_PAGE)
	scroll_bar.set_range(Rr3PressRules.LAST_TOP_ROW)
	scroll_bar.value_changed.connect(scroll_to)
	board.add_child(scroll_bar)
	var buttons = stage.pack.sheet(Rr3Assets.PRESS_BUTTONS)
	board.add_child(Rr3CelSprite.create(buttons, Rr3Assets.PRESS_PRINT_CEL, Rr3Assets.PRESS_PRINT_RECT.position))
	board.add_child(Rr3CelSprite.create(buttons, Rr3Assets.PRESS_EXIT_CEL, Rr3Assets.PRESS_EXIT_RECT.position))
	page_view = Rr3PressPageView.create(rules, font, pictures)
	board.add_child(page_view)
	page_view.refresh()

func _fill(rect: Rect2i, ink: int) -> void:
	board.add_child(TlcInkRect.create(rect, ink, true))

func _outlines(rect: Rect2i, count: int) -> void:
	for ii in count:
		var inset = Vector2i(ii, ii)
		board.add_child(TlcInkRect.create(Rect2i(rect.position + inset, rect.size - inset * 2), Rr3Assets.PRESS_OUTLINE_INK, false))
