class_name Rr3Module
extends TlcShellModule

const PlaceholderScreen = preload("res://game/rr3/screen/rr3_placeholder_screen.gd")
const SOUND_BANKS_ENTRY = "data/sound_banks.json"
const TEXTS_ENTRY = "data/texts.json"

var session: Rr3Session = null
var scoop_history: Array[int] = []
var clue_history: Array[int] = []
var peek_history: Array[int] = []
var ed_words_history: Array[int] = []
var ed_words_intro_line = -1
var _words: Rr3Words = null
var dissolve: Rr3Dissolve = null
var _sound_banks: Dictionary = {}
var _texts: Dictionary = {}
var _texts_by_id: Dictionary = {}

static func launcher_art(pack: TlcPack) -> Texture2D:
	var image = pack.background_in_palette_colors(Rr3Assets.MAIN_MENU_BACKGROUND, Rr3Assets.MAIN_MENU_PALETTE)
	if image == null:
		return null
	return ImageTexture.create_from_image(image)

func start(game_host: TlcGameHost) -> void:
	session = Rr3Session.load_from(game_host.save_directory)
	start_shell(game_host)
	apply_sound_settings()
	dissolve = Rr3Dissolve.create(stage, host.clock)
	_enter_screen(_opening.bind(Rr3Assets.OpeningSegment.LOGO))

func handle_back() -> bool:
	var screen = flow.base_screen()
	if not flow.overlays().is_empty() or not screen is Rr3Screen or not screen.asks_on_back():
		return false
	screen.ask_to_leave()
	return true

func show_opening(segment: Rr3Assets.OpeningSegment, dissolve_out: bool = true) -> void:
	change_screen(_opening.bind(segment), dissolve_out)

func finish_opening(dissolve_out: bool = true) -> void:
	change_screen(func():
		host.use_music_player().stop()
		return _sign_in_screen(), dissolve_out)

func open_quit_question() -> void:
	open_dialog(ui_text(Rr3Assets.UI_QUIT_PROMPT), [Rr3QuestionDialog.YES, Rr3QuestionDialog.NO], Rr3QuestionDialog.NO, func(button_name):
		if button_name == Rr3QuestionDialog.YES:
			leave_game())

func ask_to_exit(on_stay: Callable = Callable()) -> void:
	open_question(Rr3Assets.UI_SAVE_AND_EXIT, leave_game, on_stay)

func open_question(string_name: String, on_yes: Callable, on_stay: Callable = Callable()) -> void:
	var message = ui_text(string_name + Rr3Assets.UI_TITLE_SUFFIX) + "\n\n" + ui_text(string_name + Rr3Assets.UI_BODY_SUFFIX)
	var buttons = [Rr3QuestionDialog.YES, Rr3QuestionDialog.NO, Rr3QuestionDialog.CANCEL]
	open_dialog(message, buttons, Rr3QuestionDialog.CANCEL, func(button_name):
		if button_name == Rr3QuestionDialog.YES:
			on_yes.call()
		elif on_stay.is_valid():
			on_stay.call())

func open_message(string_name: String) -> void:
	open_dialog(ui_text(string_name), [Rr3QuestionDialog.OK], Rr3QuestionDialog.OK, Callable())

func open_dialog(message: String, buttons: Array, cancel_button: String, on_answer: Callable) -> void:
	open_form(Rr3QuestionDialog.create(host.pack, stage.palette_key, message, buttons, cancel_button), on_answer)

func open_form(dialog: TlcFormDialog, on_answer: Callable) -> void:
	if on_answer.is_valid():
		dialog.answered.connect(on_answer)
	dialog.close_requested.connect(func():
		if not has_pending_change():
			close_overlay())
	flow.push_overlay(dialog)

func ui_text(string_name: String) -> String:
	return clean_text(ui_string_raw(string_name))

func ui_string_raw(string_name: String) -> String:
	return host.pack.tables().get(Rr3Assets.TABLE_UI_STRINGS, {}).get(string_name, "")

func clean_text(text: String) -> String:
	var escapes = RegEx.create_from_string("\u00ff[^\u00ff]*\u00ff")
	return escapes.sub(text, "", true).replace("\r\n", "\n").replace("\r", "\n").strip_edges()

func text_record(key: String, index: int) -> String:
	var records: Array = _text_entries().get(key, {}).get("records", [])
	return records[index].text if index >= 0 and index < records.size() else ""

func text_by_id(text_id: int) -> Dictionary:
	if _texts_by_id.is_empty():
		for key in _text_entries():
			_texts_by_id[key.get_slice(":", 1).to_int()] = _texts[key]
	return _texts_by_id.get(text_id, {})

func _text_entries() -> Dictionary:
	if _texts.is_empty():
		_texts = JSON.parse_string(host.pack.read_entry(TEXTS_ENTRY).get_string_from_utf8())
	return _texts

func help_pages(topic: int) -> Array:
	return host.pack.tables().get(Rr3Assets.TABLE_HELP_TOPICS, {}).get(str(topic), [])

func bank_sound(bank_key: String, entry: int) -> String:
	if _sound_banks.is_empty():
		_sound_banks = JSON.parse_string(host.pack.read_entry(SOUND_BANKS_ENTRY).get_string_from_utf8())
	var sound_ids = _sound_banks.get(bank_key, [])
	if entry < 0 or entry >= sound_ids.size():
		return ""
	return Rr3Assets.SOUND_EFFECT_CONTAINER + ":" + str(int(sound_ids[entry]))

func change_screen(factory: Callable, dissolve_out: bool = true) -> void:
	_request(func():
		if dissolve_out:
			dissolve.cover(_enter_screen.bind(factory))
		else:
			_enter_screen(factory))

func words() -> Rr3Words:
	if _words == null:
		_words = Rr3Words.from_pack(host.pack)
	return _words

func sign_in(profile_name: String) -> bool:
	if not session.set_active_profile(profile_name):
		return false
	session.save()
	return true

func apply_sound_settings() -> void:
	var muted = not session.sound_enabled()
	host.sound.set_category_muted(TlcSoundChannel.Category.SPEECH, muted)
	host.sound.set_category_muted(TlcSoundChannel.Category.EFFECT, muted)
	host.use_music_player().set_muted(muted)

func level(activity: String) -> int:
	return session.level(session.active_profile, activity)

func show_sign_in() -> void:
	_save_state()
	change_screen(_sign_in_screen)

func show_main_menu() -> void:
	_save_state()
	change_screen(_main_menu_screen)

func show_activity(activity: String) -> void:
	if activity != Rr3MainMenuRules.PRINTING_PRESS and not Rr3Session.ACTIVITIES.has(activity):
		return
	if activity == Rr3Session.activity_name(Rr3Assets.Activity.SCOOP):
		change_screen(_scoop_movies.bind(Rr3ScoopMovies.Kind.INTRO, 0))
	elif _clue_hounds_ready(activity):
		change_screen(_clue_movies.bind(Rr3ClueHoundsMovies.Kind.INTRO, 0))
	elif _sneak_peek_ready(activity):
		change_screen(_peek_movies.bind(Rr3SneakPeekMovies.Kind.INTRO, 0))
	elif _ed_words_ready(activity):
		change_screen(_ed_words_movies.bind(Rr3EdWordsMovies.Kind.INTRO, 0))
	elif activity == Rr3MainMenuRules.PRINTING_PRESS:
		change_screen(_press_movie)
	else:
		change_screen(_placeholder.bind(activity))

func restart_activity(activity: String) -> void:
	if activity == Rr3Session.activity_name(Rr3Assets.Activity.SCOOP):
		change_screen(_scoop_screen.bind(true))
	elif _clue_hounds_ready(activity):
		change_screen(_clue_screen.bind(true))
	elif _sneak_peek_ready(activity):
		change_screen(_peek_screen.bind(true))
	elif _ed_words_ready(activity):
		show_ed_words_board(false)
	else:
		show_activity(activity)

func show_press_board() -> void:
	change_screen(_press_screen)

func show_scoop_board() -> void:
	change_screen(_scoop_screen.bind(false))

func show_scoop_deadline(old_level: int) -> void:
	change_screen(_scoop_movies.bind(Rr3ScoopMovies.Kind.DEADLINE, old_level))

func show_clue_board() -> void:
	change_screen(_clue_screen.bind(false))

func show_clue_deadline(old_level: int) -> void:
	change_screen(_clue_movies.bind(Rr3ClueHoundsMovies.Kind.DEADLINE, old_level))

func show_peek_board() -> void:
	change_screen(_peek_screen.bind(false))

func show_peek_deadline(old_level: int) -> void:
	change_screen(_peek_movies.bind(Rr3SneakPeekMovies.Kind.DEADLINE, old_level))

func show_ed_words_board(with_line: bool) -> void:
	change_screen(_ed_words_screen.bind(with_line))

func show_ed_words_deadline(old_level: int) -> void:
	change_screen(_ed_words_movies.bind(Rr3EdWordsMovies.Kind.DEADLINE, old_level))

func take_ed_words_intro_line() -> int:
	var count = Rr3Assets.ED_WORDS_INTRO_LINE_COUNT
	if ed_words_intro_line < 0:
		ed_words_intro_line = stage.random.randi_range(0, count - 1)
	var taken = ed_words_intro_line
	ed_words_intro_line = (taken + 1) % count
	return Rr3Assets.ED_WORDS_INTRO_LINE_FIRST + taken

func open_press_not_ready() -> void:
	var screen = Rr3PressNotReadyScreen.new()
	screen.module = self
	flow.push_overlay(screen)

func open_options() -> void:
	var screen_name = (flow.base_screen() as Rr3Screen).options_screen_name()
	if Rr3OptionsRules.commands_for(screen_name).is_empty():
		return
	var screen = Rr3OptionsScreen.new()
	screen.module = self
	screen.screen_name = screen_name
	flow.push_overlay(screen)

func run_command(command: String, screen_name: String) -> void:
	var on_press = screen_name == Rr3MainMenuRules.PRINTING_PRESS
	match command:
		Rr3OptionsRules.CHALLENGE_LEVELS:
			open_level_grid()
		Rr3OptionsRules.CHALLENGE_LEVEL:
			open_level_picker(screen_name)
		Rr3OptionsRules.HELP:
			open_help_topics(screen_name)
		Rr3OptionsRules.SAVE_NEWSPAPER:
			(flow.base_screen() as Rr3PressScreen).save_newspaper()
		Rr3OptionsRules.RETURN_TO_MENU:
			open_question(Rr3Assets.UI_LEAVE_PRESS if on_press else Rr3Assets.UI_RETURN_TO_MENU, show_main_menu)
		Rr3OptionsRules.NEW_PLAYER:
			open_question(Rr3Assets.UI_LEAVE_PRESS if on_press else Rr3Assets.UI_NEW_PLAYER, show_sign_in)
		Rr3OptionsRules.SAVE_EXIT:
			open_question(Rr3Assets.UI_LEAVE_PRESS if on_press else Rr3Assets.UI_SAVE_AND_EXIT, leave_game)

func open_help_topics(screen_name: String) -> void:
	var screen = Rr3HelpTopicsScreen.new()
	screen.module = self
	screen.screen_name = screen_name
	flow.push_overlay(screen)

func open_help(topic: int) -> void:
	if help_pages(topic).is_empty():
		return
	var screen = Rr3HelpScreen.new()
	screen.module = self
	screen.topic = topic
	flow.push_overlay(screen)

func open_level_grid() -> void:
	var dialog = Rr3LevelDialogs.grid(self)
	open_form(dialog, func(button_name):
		if button_name == Rr3LevelDialogs.DONE:
			_apply_levels(Rr3LevelDialogs.chosen_from_grid(dialog)))

func open_level_picker(activity: String) -> void:
	var dialog = Rr3LevelDialogs.picker(self, activity)
	open_form(dialog, func(button_name):
		if button_name != Rr3LevelDialogs.DONE:
			return
		var changed = _apply_levels({activity: dialog.selected_option(Rr3LevelDialogs.LEVEL_GROUP)})
		if Rr3OptionsRules.restart_needed(activity, changed):
			restart_activity(activity))

func show_level_instruction(activity: String) -> bool:
	var index = Rr3Session.ACTIVITIES.find(activity)
	var profile_name = session.active_profile
	if index < 0 or not session.has_profile(profile_name):
		return false
	var chosen = level(activity)
	var mask = session.level_instruction_mask(profile_name)
	if not Rr3DialogRules.level_instruction_due(mask, index, chosen):
		return false
	session.set_level_instruction_mask(profile_name, Rr3DialogRules.mark_level_instruction(mask, index, chosen))
	session.save()
	var body = Rr3Assets.UI_LEVEL_INSTRUCTION_PREFIX + str(Rr3DialogRules.level_instruction_index(index, chosen))
	_push_instruction(body, Rr3Assets.level_instruction_sounds(index, chosen))
	return true

func show_second_instruction(kind: Rr3DialogRules.SecondInstruction) -> bool:
	var profile_name = session.active_profile
	var mask = session.second_instruction_mask(profile_name)
	if not session.has_profile(profile_name) or not Rr3DialogRules.second_instruction_due(mask, kind):
		return false
	session.set_second_instruction_mask(profile_name, Rr3DialogRules.mark_second_instruction(mask, kind))
	session.save()
	_push_instruction(Rr3Assets.UI_SECOND_INSTRUCTIONS[kind], [Rr3Assets.SECOND_INSTRUCTION_SOUNDS[kind]])
	return true

func _push_instruction(body_name: String, sounds: Array) -> void:
	var voiced = sounds if session.voice_enabled() else []
	var dialog = Rr3InstructionDialog.build(host.pack, stage.palette_key, ui_text(body_name), ui_text(Rr3Assets.UI_GO_ON), voiced)
	open_form(dialog, Callable())

func set_sound(enabled: bool) -> void:
	session.set_sound_enabled(enabled)
	session.save()
	apply_sound_settings()

func set_voice(enabled: bool) -> void:
	session.set_voice_enabled(enabled)
	session.save()

func _apply_levels(chosen: Dictionary) -> Array:
	var changed = Rr3OptionsRules.apply_levels(session, session.active_profile, chosen)
	session.save()
	return changed

func toggle_sound() -> void:
	host.sound.stop()
	set_sound(not session.sound_enabled())

func _enter_screen(factory: Callable) -> void:
	if _shut_down or _leaving:
		return
	dissolve.reveal()
	flow.goto(factory.call())

func _opening(segment: Rr3Assets.OpeningSegment) -> Rr3Screen:
	var screen: Rr3OpeningScreen = Rr3TitleScreen.new() if segment == Rr3Assets.OpeningSegment.TITLES else Rr3OpeningScreen.new()
	screen.module = self
	screen.segment = segment
	return screen

func _sign_in_screen() -> Rr3Screen:
	var screen = Rr3SignInScreen.new()
	screen.module = self
	return screen

func _main_menu_screen() -> Rr3Screen:
	var screen = Rr3MainMenuScreen.new()
	screen.module = self
	return screen

func _placeholder(activity: String) -> Rr3Screen:
	var screen = PlaceholderScreen.new()
	screen.module = self
	screen.activity = activity
	return screen

func _scoop_screen(restarted: bool) -> Rr3Screen:
	var screen = Rr3ScoopScreen.new()
	screen.module = self
	screen.restarted = restarted
	return screen

func _scoop_movies(kind: Rr3ScoopMovies.Kind, old_level: int) -> Rr3Screen:
	var screen = Rr3ScoopMovies.new()
	screen.module = self
	screen.kind = kind
	screen.old_level = old_level
	return screen

func _clue_hounds_ready(activity: String) -> bool:
	return activity == Rr3Session.activity_name(Rr3Assets.Activity.CLUE_HOUNDS) and not words().clue_stories(level(activity)).is_empty()

func _clue_screen(restarted: bool) -> Rr3Screen:
	var screen = Rr3ClueHoundsScreen.new()
	screen.module = self
	screen.restarted = restarted
	return screen

func _clue_movies(kind: Rr3ClueHoundsMovies.Kind, old_level: int) -> Rr3Screen:
	var screen = Rr3ClueHoundsMovies.new()
	screen.module = self
	screen.kind = kind
	screen.old_level = old_level
	return screen

func _sneak_peek_ready(activity: String) -> bool:
	return activity == Rr3Session.activity_name(Rr3Assets.Activity.SNEAK_PEEK) and not words().peek_stories(level(activity)).is_empty()

func _peek_screen(restarted: bool) -> Rr3Screen:
	var screen = Rr3SneakPeekScreen.new()
	screen.module = self
	screen.restarted = restarted
	return screen

func _peek_movies(kind: Rr3SneakPeekMovies.Kind, old_level: int) -> Rr3Screen:
	var screen = Rr3SneakPeekMovies.new()
	screen.module = self
	screen.kind = kind
	screen.old_level = old_level
	return screen

func _ed_words_ready(activity: String) -> bool:
	return activity == Rr3Session.activity_name(Rr3Assets.Activity.ED_WORDS) and not words().ed_words_stories(level(activity)).is_empty()

func _ed_words_screen(with_line: bool) -> Rr3Screen:
	var screen = Rr3EdWordsScreen.new()
	screen.module = self
	screen.line_pending = with_line
	return screen

func _ed_words_movies(kind: Rr3EdWordsMovies.Kind, old_level: int) -> Rr3Screen:
	var screen = Rr3EdWordsMovies.new()
	screen.module = self
	screen.kind = kind
	screen.old_level = old_level
	return screen

func _press_movie() -> Rr3Screen:
	var screen = Rr3PressMovie.new()
	screen.module = self
	return screen

func _press_screen() -> Rr3Screen:
	var screen = Rr3PressScreen.new()
	screen.module = self
	return screen

func _save_state() -> void:
	if session != null:
		session.save()
