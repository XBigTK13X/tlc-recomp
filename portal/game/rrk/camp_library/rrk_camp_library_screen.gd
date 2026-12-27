class_name RrkCampLibraryScreen
extends RrkCampScreen

enum Phase { SHELF, CHOOSE_CHARACTER, PAGE, READ_BACK, END_PAGE, SAVING, READING, READING_DONE, LEAVING }

const SPOT_BOOK = "new_book"
const SPOT_CHIME = "chime"
const SPOT_LEAVE = "leave"
const PATH_SCREEN = "entrance"
const TALK_START = "Tail"
const TALK_LOOP = "Talk"
const TALK_END = "EndTalk"
const TICK_MILLISECONDS = 100

var path = 5
var phase = Phase.SHELF
var rules: RrkCampLibraryRules = null
var pages: RrkCampLibraryPages = null
var narrator: RrkCampLibraryNarrator = null
var reader: RrkCampLibraryReader = null
var shelf: RrkCampLibraryShelf = null
var printer: RrkCampLibraryPrinter = null
var talker: RrkCanoeMatchTalker = null
var face: RrkTextFace = null
var rng = RandomNumberGenerator.new()
var mattie: RrkAnimationPlayer = null
var book_highlight: RrkAnimationPlayer = null
var shelf_highlight: RrkAnimationPlayer = null
var shelf_books: Dictionary = {}
var first_visit = false
var intro_step = 0
var entering = true

func enter() -> void:
	pool = module.host.use_sound_pool()
	pool.finished.connect(_on_sound_finished)
	hotspots.entered.connect(_on_hotspot_entered)
	hotspots.left.connect(_on_hotspot_left)
	face = RrkTextFace.create(module.host.pack.font_file(RrkAssets.SIGN_IN_FONT), RrkAssets.LIBRARY_FONT_SIZE)
	rules = RrkCampLibraryRules.create(words().table(RrkAssets.TABLE_CAMP_LIBRARY), session().library_books())
	narrator = RrkCampLibraryNarrator.new(self)
	_build_shelf()
	shelf = RrkCampLibraryShelf.new(self)
	printer = RrkCampLibraryPrinter.new(self)
	pages = RrkCampLibraryPages.new(self, rules, face)
	reader = RrkCampLibraryReader.new(self)
	first_visit = not session().scene_e_intro_played(path)
	session().mark_scene_e_intro_played(path)
	_show_shelf()
	if not first_visit:
		shelf.start_hints()
	mattie.play_sequence(RrkAssets.LIBRARY_MATTIE_ENTER)

func exit() -> void:
	if printer != null:
		printer.close()
	if reader != null and phase == Phase.END_PAGE:
		reader.save_story()
	session().save()
	if narrator != null:
		narrator.cancel()
	if talker != null:
		talker.stop()
	if pool != null:
		if pool.finished.is_connected(_on_sound_finished):
			pool.finished.disconnect(_on_sound_finished)
		pool.stop_all()
	var music = module.host.music_player
	if music != null:
		music.stop()
	free_players()
	reader = null
	shelf = null
	printer = null
	pages = null
	mattie = null

func handle_back() -> void:
	if printer.close():
		return
	match phase:
		Phase.SHELF:
			_leave(true)
		Phase.CHOOSE_CHARACTER, Phase.PAGE, Phase.READ_BACK, Phase.SAVING, Phase.READING, Phase.READING_DONE:
			return_to_shelf()
		Phase.END_PAGE:
			reader.leave_end_page()

func on_pointer(event: InputEventMouse) -> bool:
	var button = event as InputEventMouseButton
	if button != null and button.pressed:
		shelf.note_input()
	return false

func on_key(keycode: Key) -> void:
	shelf.note_input()
	if keycode == KEY_ESCAPE:
		handle_back()

func on_tick() -> void:
	if shelf == null:
		return
	narrator.advance(TICK_MILLISECONDS)
	shelf.advance(TICK_MILLISECONDS)
	shelf.advance_hover(TICK_MILLISECONDS)

func on_hotspot(spot_name: String) -> void:
	if phase == Phase.LEAVING or printer.job.on_hotspot(spot_name):
		return
	if phase == Phase.SHELF and shelf.on_hotspot(spot_name):
		return
	match spot_name:
		SPOT_BOOK:
			_start_story()
		SPOT_CHIME:
			play_clip(RrkAssets.LIBRARY_CHIME_SOUND)
		SPOT_LEAVE:
			_leave(false)
		RrkCampLibraryPages.SPOT_NORTH:
			handle_back()
		RrkCampLibraryReader.SPOT_WORM:
			reader.play_worm()
		RrkCampLibraryReader.SPOT_PRINT:
			printer.begin()
		RrkCampLibraryPages.SPOT_SENTENCE:
			_read_sentence()
		RrkCampLibraryPages.SPOT_LEFT:
			_turn_page(false)
		RrkCampLibraryPages.SPOT_RIGHT:
			_turn_page(true)
		_:
			_on_choice_spot(spot_name)

func _on_choice_spot(spot_name: String) -> void:
	if spot_name.begins_with(RrkCampLibraryShelf.SPOT_STORY_BOOK):
		reader.start_reading(int(spot_name.trim_prefix(RrkCampLibraryShelf.SPOT_STORY_BOOK)))
	elif spot_name.begins_with(RrkCampLibraryPages.SPOT_CHARACTER):
		_pick_character(int(spot_name.trim_prefix(RrkCampLibraryPages.SPOT_CHARACTER)))
	elif spot_name.begins_with(RrkCampLibraryPages.SPOT_OPTION):
		pages.choose(int(spot_name.trim_prefix(RrkCampLibraryPages.SPOT_OPTION)))

func _build_shelf() -> void:
	mattie = load_sheet(RrkAssets.LIBRARY_MATTIE, RrkAssets.LIBRARY_LAYER_MATTIE)
	talker = RrkCanoeMatchTalker.new(self, mattie)
	mattie.sequence_finished.connect(_on_mattie_finished)
	book_highlight = _highlight_player(RrkAssets.LIBRARY_BOOK_HIGHLIGHT, RrkAssets.LIBRARY_LAYER_BOOK_HIGHLIGHT)
	shelf_highlight = _highlight_player(RrkAssets.LIBRARY_SHELF_HIGHLIGHT, RrkAssets.LIBRARY_LAYER_SHELF_HIGHLIGHT)

func _highlight_player(sheet_key: String, layer: int) -> RrkAnimationPlayer:
	var player = load_sheet(sheet_key, layer)
	player.visible = false
	player.sequence_finished.connect(func(_name): player.visible = false)
	return player

func play_highlight(player: RrkAnimationPlayer) -> void:
	player.visible = true
	player.play_sequence(RrkAssets.LIBRARY_PICTURE_SEQUENCE)

func _show_shelf() -> void:
	phase = Phase.SHELF
	show_scene(RrkAssets.LIBRARY_SHELF_BACKGROUND, RrkAssets.LIBRARY_SHELF_BACKGROUND)
	_rebuild_books()
	mattie.visible = true
	shelf.show()
	hotspots.input_locked = false
	hotspots.clear()
	hotspots.add_rect(SPOT_BOOK, RrkAssets.LIBRARY_BOOK_RECT)
	hotspots.add_rect(SPOT_CHIME, RrkAssets.LIBRARY_CHIME_RECT)
	hotspots.add_rect(SPOT_LEAVE, RrkAssets.LIBRARY_LEAVE_RECT)
	spot_cursors[SPOT_LEAVE] = RrkAssets.CURSOR_ARROW_SOUTH
	shelf.add_spots()
	if session().music_enabled():
		module.host.use_music_player().play(RrkAssets.LIBRARY_MUSIC, true)

func _rebuild_books() -> void:
	for book in shelf_books.values():
		free_player(book)
	shelf_books.clear()
	for slot in RrkCampLibraryRules.SHELF_SIZE:
		var record: Array = rules.books[slot]
		if int(record[0]) < 0:
			continue
		var book = load_sheet(RrkAssets.LIBRARY_BOOKS, RrkAssets.LIBRARY_LAYER_BOOKS + slot % RrkAssets.LIBRARY_BOOK_ROW_SIZE)
		RrkCampLibraryPages.place(book, RrkAssets.library_book_sequence(slot, int(record[0])), slot % RrkAssets.LIBRARY_BOOK_ROW_SIZE)
		shelf_books[slot] = book

func _start_lines() -> void:
	entering = false
	if first_visit:
		intro_step = 0
		_say_intro_line()
		return
	var clip = RrkAssets.LIBRARY_RETURN_EMPTY_SOUND if rules.book_count() == 0 else RrkAssets.LIBRARY_RETURN_SOUND
	_say([clip], Callable())

func _say_intro_line() -> void:
	if intro_step >= RrkAssets.LIBRARY_INTRO_SOUNDS.size():
		return
	_say([RrkAssets.LIBRARY_INTRO_SOUNDS[intro_step]], _after_intro_line)

func _after_intro_line() -> void:
	if intro_step == RrkAssets.LIBRARY_BOOK_HIGHLIGHT_AFTER:
		play_highlight(book_highlight)
	elif intro_step == RrkAssets.LIBRARY_SHELF_HIGHLIGHT_AFTER:
		play_highlight(shelf_highlight)
	intro_step += 1
	_say_intro_line()

func _say(clips: Array, done: Callable) -> void:
	talker.say(clips, done, TALK_START, TALK_LOOP, TALK_END)

func _flush_shelf() -> void:
	entering = false
	intro_step = RrkAssets.LIBRARY_INTRO_SOUNDS.size()
	talker.stop()
	book_highlight.visible = false
	shelf_highlight.visible = false

func say_mattie_line() -> void:
	_flush_shelf()
	var lines: Array = rules.table.mattie_lines
	_say([lines[0 if rules.book_count() == 0 else 1]], Callable())

func say_hover_name(spot_name: String) -> void:
	if phase == Phase.CHOOSE_CHARACTER and spot_name.begins_with(RrkCampLibraryPages.SPOT_CHARACTER):
		narrator.play([{"sound": rules.table.characters[int(spot_name.trim_prefix(RrkCampLibraryPages.SPOT_CHARACTER))].name_clip}])
	elif phase == Phase.PAGE and spot_name.begins_with(RrkCampLibraryPages.SPOT_OPTION):
		narrator.play([{"sound": rules.option_clip(rules.page, int(spot_name.trim_prefix(RrkCampLibraryPages.SPOT_OPTION)))}])

func close_shelf() -> void:
	_flush_shelf()
	shelf.hide()
	pool.stop_all()
	var music = module.host.music_player
	if music != null:
		music.stop()
	mattie.visible = false
	for book in shelf_books.values():
		book.visible = false

func _start_story() -> void:
	close_shelf()
	phase = Phase.CHOOSE_CHARACTER
	hotspots.input_locked = true
	show_scene(RrkAssets.LIBRARY_BOOK_CHARACTER_BACKGROUND, RrkAssets.LIBRARY_BOOK_CHARACTER_BACKGROUND)
	pages.show_characters()
	hotspots.clear()
	pages.add_character_spots()
	var prompts: Array = words().table(RrkAssets.TABLE_CAMP_LIBRARY).character_prompts
	narrator.play([{"sound": prompts[rng.randi_range(0, prompts.size() - 1)]}, {"sound": RrkAssets.LIBRARY_CHOOSE_CHARACTER_SOUND}], Callable(), unlock)

func _pick_character(index: int) -> void:
	hotspots.input_locked = true
	rules.begin_story(index)
	var name_clip: String = words().table(RrkAssets.TABLE_CAMP_LIBRARY).characters[index].name_clip
	narrator.play([{"sound": name_clip}], Callable(), _open_story)

func _open_story() -> void:
	phase = Phase.PAGE
	show_scene(RrkAssets.LIBRARY_BOOK_STORY_BACKGROUND, RrkAssets.LIBRARY_BOOK_STORY_BACKGROUND)
	_open_page()

func _open_page() -> void:
	pages.open_page()
	hotspots.clear()
	pages.add_spots()
	_read_page()

func _read_page() -> void:
	hotspots.input_locked = true
	var items: Array = []
	var page = rules.page
	var spoken = rules.clip(page)
	items.append({"sound": spoken.sound, "cues": spoken.cues})
	if rules.chosen(page) == RrkCampLibraryRules.NONE:
		for option in rules.option_count(page):
			items.append({"sound": rules.option_clip(page, option), "before": pages.show_box.bind(option, true), "after": pages.show_box.bind(option, false)})
	narrator.play(items, pages.highlight, unlock)

func _read_sentence() -> void:
	if phase != Phase.PAGE or hotspots.input_locked:
		return
	hotspots.input_locked = true
	var spoken = rules.clip(rules.page)
	narrator.play([{"sound": spoken.sound, "cues": spoken.cues}], pages.highlight, unlock)

func _turn_page(forward: bool) -> void:
	if phase != Phase.PAGE or hotspots.input_locked:
		return
	if forward and rules.page == RrkCampLibraryRules.PAGE_COUNT - 1 and rules.is_complete():
		reader.start_read_back()
		return
	if forward and not rules.go_forward():
		return
	if not forward and not rules.go_back():
		return
	hotspots.input_locked = true
	narrator.cancel()
	hotspots.clear()
	pages.play_turn(forward, _open_page)

func unlock() -> void:
	hotspots.input_locked = false

func return_to_shelf() -> void:
	narrator.cancel()
	reader.clear()
	pages.hide_all()
	_rebuild_books()
	_show_shelf()

func _leave(immediate: bool) -> void:
	phase = Phase.LEAVING
	hotspots.input_locked = true
	narrator.cancel()
	talker.stop()
	if immediate:
		pool.stop_all()
		_finish_leave()
		return
	_flush_shelf()
	if not mattie.play_sequence(RrkAssets.LIBRARY_MATTIE_LEAVE):
		_finish_leave()

func _finish_leave() -> void:
	if not module.return_from_learn():
		module.replace_screen(PATH_SCREEN, path)

func _on_mattie_finished(sequence_name: String) -> void:
	if sequence_name == RrkAssets.LIBRARY_MATTIE_ENTER and phase == Phase.SHELF and entering:
		_start_lines()
	elif sequence_name == RrkAssets.LIBRARY_MATTIE_LEAVE and phase == Phase.LEAVING:
		_finish_leave()

func _on_hotspot_entered(spot_name: String) -> void:
	if phase == Phase.PAGE and spot_name.begins_with(RrkCampLibraryPages.SPOT_OPTION):
		pages.show_box(int(spot_name.trim_prefix(RrkCampLibraryPages.SPOT_OPTION)), true)

func _on_hotspot_left(spot_name: String) -> void:
	if phase == Phase.PAGE and spot_name.begins_with(RrkCampLibraryPages.SPOT_OPTION):
		pages.show_box(int(spot_name.trim_prefix(RrkCampLibraryPages.SPOT_OPTION)), false)

func _on_sound_finished(finished_handle: int, _key: String) -> void:
	talker.on_sound_finished(finished_handle)
	narrator.on_sound_finished(finished_handle)
