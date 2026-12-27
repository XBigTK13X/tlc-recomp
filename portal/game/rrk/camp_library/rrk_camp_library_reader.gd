class_name RrkCampLibraryReader
extends RefCounted

const SPOT_WORM = "worm"
const SPOT_PRINT = "print"
const NO_VARIANT = -1

var screen: RrkCampLibraryScreen = null
var rules: RrkCampLibraryRules = null
var pages: RrkCampLibraryPages = null
var narrator: RrkCampLibraryNarrator = null
var the_end: RrkTextBlock = null
var by_line: RrkTextBlock = null
var print_button: RrkAnimationPlayer = null
var worm: RrkAnimationPlayer = null
var variant_player: RrkAnimationPlayer = null
var variant = NO_VARIANT

func _init(owner_screen: RrkCampLibraryScreen) -> void:
	screen = owner_screen
	rules = screen.rules
	pages = screen.pages
	narrator = screen.narrator

func start_reading(slot: int) -> void:
	if not rules.load_book(slot):
		return
	screen.close_shelf()
	screen.phase = RrkCampLibraryScreen.Phase.READING
	screen.show_scene(RrkAssets.LIBRARY_BOOK_STORY_BACKGROUND, RrkAssets.LIBRARY_BOOK_STORY_BACKGROUND)
	screen.hotspots.clear()
	screen.hotspots.add_rect(RrkCampLibraryPages.SPOT_NORTH, RrkAssets.LIBRARY_NORTH_RECT)
	screen.spot_cursors[RrkCampLibraryPages.SPOT_NORTH] = RrkAssets.CURSOR_ARROW_NORTH
	pages.show_reading(0)
	var items: Array = [{"sound": RrkAssets.LIBRARY_TITLE_SOUND}]
	items.append_array(_sentence_items(_finish_reading))
	narrator.play(items, pages.highlight)

func start_read_back() -> void:
	screen.phase = RrkCampLibraryScreen.Phase.READ_BACK
	screen.hotspots.input_locked = true
	screen.hotspots.clear()
	pages.hide_all()
	pages.show_reading(0)
	var items: Array = [_spacer()]
	items.append_array(_sentence_items(_open_end_page))
	narrator.play(items, pages.highlight, _start_worm)

func _sentence_items(after_last: Callable) -> Array:
	var items: Array = []
	for page_index in RrkCampLibraryRules.PAGE_COUNT:
		var spoken = rules.clip(page_index)
		var is_last = page_index == RrkCampLibraryRules.PAGE_COUNT - 1
		var after = after_last if is_last else pages.show_reading.bind(page_index + 1)
		items.append({"sound": spoken.sound, "cues": spoken.cues, "after": after})
		items.append(_spacer())
	return items

func play_worm() -> void:
	if screen.phase != RrkCampLibraryScreen.Phase.END_PAGE or screen.hotspots.input_locked:
		return
	screen.hotspots.input_locked = true
	variant = next_variant()
	worm.visible = false
	variant_player = screen.load_sheet(RrkAssets.LIBRARY_WORM_VARIANTS[variant], RrkAssets.LIBRARY_LAYER_WORM)
	variant_player.sequence_finished.connect(_on_variant_finished)
	variant_player.play_sequence(RrkAssets.LIBRARY_WORM_SEQUENCE)

func next_variant() -> int:
	var count = RrkAssets.LIBRARY_WORM_VARIANTS.size()
	if variant == NO_VARIANT:
		return screen.rng.randi_range(0, count - 1)
	return (variant + screen.rng.randi_range(1, count - 1)) % count

func leave_end_page() -> void:
	var line = save_story()
	screen.phase = RrkCampLibraryScreen.Phase.SAVING
	screen.hotspots.input_locked = true
	narrator.play([{"sound": line}], Callable(), screen.return_to_shelf)

func save_story() -> String:
	var saved = rules.save_story()
	screen.session().set_library_book(saved.slot, saved.books[saved.slot])
	return saved.line

func clear() -> void:
	for block in [the_end, by_line]:
		if block != null:
			screen.release_widget(block)
	the_end = null
	by_line = null
	for player in [print_button, worm, variant_player]:
		screen.free_player(player)
	print_button = null
	worm = null
	variant_player = null

func _spacer() -> Dictionary:
	return {"sound": RrkAssets.LIBRARY_SPACER_SOUND}

func _finish_reading() -> void:
	screen.phase = RrkCampLibraryScreen.Phase.READING_DONE
	_show_the_end()
	_add_print_spot()

func _show_the_end() -> void:
	pages.hide_all()
	the_end = _text_block(screen.module.host.pack.text(rules.table.the_end), RrkAssets.LIBRARY_THE_END_POSITION)
	if screen.session().printing_enabled():
		print_button = screen.load_sheet(RrkAssets.LIBRARY_PRINT, RrkAssets.LIBRARY_LAYER_PRINT)

func _add_print_spot() -> void:
	if print_button != null:
		screen.hotspots.add_rect(SPOT_PRINT, Rect2i(print_button.placed_position(), print_button.cel_regions[0].size))

func _open_end_page() -> void:
	screen.phase = RrkCampLibraryScreen.Phase.END_PAGE
	_show_the_end()
	var credit: String = rules.table.formats.by_line % screen.session().active_profile
	var center = RrkAssets.LIBRARY_BY_LINE_CENTER
	by_line = _text_block(credit, Vector2i(center.x - screen.face.measure(credit) / 2, center.y))
	worm = screen.load_sheet(RrkAssets.LIBRARY_WORM, RrkAssets.LIBRARY_LAYER_WORM)
	worm.visible = false
	worm.sequence_finished.connect(_on_worm_arrived)

func _text_block(text: String, point: Vector2i) -> RrkTextBlock:
	var runs: Array[TlcTextBlock.Run] = [TlcTextBlock.text_run(text, RrkAssets.LIBRARY_INK_BLACK)]
	var block = RrkTextBlock.make(screen.face, runs, RrkAssets.LIBRARY_TEXT_RECT.size.x, point)
	block.z_index = screen.layer_base + RrkAssets.LIBRARY_LAYER_TEXT
	screen.add_widget(block)
	return block

func _start_worm() -> void:
	worm.visible = true
	worm.play_sequence(RrkAssets.LIBRARY_WORM_SEQUENCE)

func _on_worm_arrived(_sequence_name: String) -> void:
	_rest_worm()
	if screen.phase != RrkCampLibraryScreen.Phase.END_PAGE:
		return
	screen.hotspots.add_rect(RrkCampLibraryPages.SPOT_NORTH, RrkAssets.LIBRARY_NORTH_RECT)
	screen.spot_cursors[RrkCampLibraryPages.SPOT_NORTH] = RrkAssets.CURSOR_ARROW_NORTH
	screen.hotspots.add_rect(SPOT_WORM, Rect2i(worm.placed_position(), worm.cel_regions[worm.current_cel].size))
	_add_print_spot()
	screen.unlock()

func _on_variant_finished(_sequence_name: String) -> void:
	screen.free_player(variant_player)
	variant_player = null
	_rest_worm()
	if screen.phase == RrkCampLibraryScreen.Phase.END_PAGE:
		screen.unlock()

func _rest_worm() -> void:
	worm.visible = true
	RrkCampLibraryPages.place(worm, RrkAssets.LIBRARY_WORM_SEQUENCE, RrkAssets.LIBRARY_WORM_REST_PLACEMENT)
