class_name Rr1Module
extends TlcGameModule

const BootScreen = preload("res://game/rr1/screen/boot_screen.gd")
const WalkUpScreen = preload("res://game/rr1/screen/walk_up_screen.gd")
const EntranceScreen = preload("res://game/rr1/screen/entrance_screen.gd")
const SignInScreen = preload("res://game/rr1/screen/sign_in_screen.gd")
const StationHubScreen = preload("res://game/rr1/screen/station_hub_screen.gd")
const MessageDialog = preload("res://game/rr1/overlay/message_dialog.gd")
const QuitDialog = preload("res://game/rr1/overlay/quit_dialog.gd")
const ControlPanel = preload("res://game/rr1/overlay/control_panel.gd")
const ActivityPlaceholderScreen = preload("res://game/rr1/screen/activity_placeholder_screen.gd")
const MatchIntroScreen = preload("res://game/rr1/match/match_intro_screen.gd")
const MatchScreen = preload("res://game/rr1/match/match_screen.gd")
const LabelIntroScreen = preload("res://game/rr1/label/label_intro_screen.gd")
const LabelScreen = preload("res://game/rr1/label/label_screen.gd")
const SortScreen = preload("res://game/rr1/sort/sort_screen.gd")
const SortEntryScreen = preload("res://game/rr1/sort/sort_entry_screen.gd")
const TrainScreen = preload("res://game/rr1/train/train_screen.gd")
const TrainEntryScreen = preload("res://game/rr1/train/train_entry_screen.gd")

const MATCH_ACTIVITY = "match"
const LABEL_ACTIVITY = "label"
const SORT_ACTIVITY = "sort"
const SORT_TABLE_WORDS = "words"
const SORT_TABLE_MASKS = "sorter_masks"
const SORT_TABLE_TUTORIAL = "sort_tutorial"
const TRAIN_ACTIVITY = "train"
const TRAIN_TABLE_TUTORIAL = "train_tutorial"

var host: TlcGameHost = null
var session: Rr1Session = null
var stage: TlcStage = null
var flow: TlcScreenFlow = null
var _pending_change = Callable()
var _shut_down = false
var hub_greeted = false
var label_demo_seen = false
var last_sort_level = Rr1Session.MIN_LEVEL
var last_sort_celebration = 0
var last_train_level = Rr1Session.MIN_LEVEL
var _words: Rr1Words = null

static func launcher_art(pack: TlcPack) -> Texture2D:
	var image = pack.background_in_palette_colors(Rr1Assets.ENTRANCE_BACKGROUND, Rr1Assets.ENTRANCE_PALETTE)
	if image == null:
		return null
	return ImageTexture.create_from_image(image)

func start(game_host: TlcGameHost) -> void:
	host = game_host
	session = Rr1Session.load_from(host.save_directory)
	stage = TlcStage.create(host.pack)
	stage.sound_channel = host.sound
	stage.attach_clock(host.clock)
	add_child(stage)
	flow = TlcScreenFlow.create(stage, host.clock)
	add_child(flow)
	host.clock.ticked.connect(_on_ticked)
	apply_sound_settings()
	flow.goto(_screen(BootScreen))

func shutdown() -> void:
	if _shut_down:
		return
	_shut_down = true
	_pending_change = Callable()
	if host != null and host.clock.ticked.is_connected(_on_ticked):
		host.clock.ticked.disconnect(_on_ticked)
	if flow != null:
		flow.close_all()
	if session != null:
		session.save()
	if stage != null:
		stage.detach_clock()

func apply_sound_settings() -> void:
	host.sound.set_category_muted(TlcSoundChannel.Category.SPEECH, not session.speech_enabled)
	host.sound.set_category_muted(TlcSoundChannel.Category.EFFECT, not session.sound_enabled)

func copyright_text() -> String:
	return str(host.pack.manifest().get("retail_version_text", ""))

func show_walk_up() -> void:
	_request_goto(WalkUpScreen)

func show_entrance() -> void:
	_request_goto(EntranceScreen)

func show_sign_in() -> void:
	_request_goto(SignInScreen)

func show_station_hub() -> void:
	_request_goto(StationHubScreen)

func show_activity(activity: String) -> void:
	if activity == SORT_ACTIVITY:
		_request(func(): flow.push_overlay(_screen(SortEntryScreen)))
		return
	if activity == TRAIN_ACTIVITY:
		_request(func(): flow.push_overlay(_screen(TrainEntryScreen)))
		return
	_request(func(): flow.goto(_activity_screen(activity)))

func show_sort_play() -> void:
	_request(func(): flow.goto(_screen(SortScreen)))

func show_train_play() -> void:
	_request(func(): flow.goto(_screen(TrainScreen)))

func show_match_play(group_index: int) -> void:
	_request(func():
		var screen = _screen(MatchScreen)
		screen.group_index = group_index
		flow.goto(screen))

func show_label_play(from_demo: bool) -> void:
	_request(func(): flow.goto(_label_screen(from_demo)))

func words() -> Rr1Words:
	if _words == null:
		_words = Rr1Words.from_pack(host.pack)
	return _words

func match_level() -> int:
	return MatchRules.clamp_level(session.level(session.active_profile, MATCH_ACTIVITY))

func label_level() -> int:
	return LabelRules.clamp_level(session.level(session.active_profile, LABEL_ACTIVITY))

func sort_level() -> int:
	return session.level(session.active_profile, SORT_ACTIVITY)

func sort_words() -> Array:
	return host.pack.tables().get(SORT_TABLE_WORDS, [])

func sort_masks() -> Array:
	return host.pack.tables().get(SORT_TABLE_MASKS, [])

func sort_tutorial_data() -> Dictionary:
	return host.pack.tables().get(SORT_TABLE_TUTORIAL, {})

func train_level() -> int:
	return clampi(session.level(session.active_profile, TRAIN_ACTIVITY), Rr1Session.MIN_LEVEL, Rr1Session.ACTIVITY_LEVEL_LIMITS[TRAIN_ACTIVITY])

func train_words() -> Array:
	return sort_words()

func train_tutorial_data() -> Array:
	return host.pack.tables().get(TRAIN_TABLE_TUTORIAL, [])

func open_control_panel(context: String) -> void:
	var panel = _screen(ControlPanel)
	panel.context = context
	flow.push_overlay(panel)

func open_message_dialog(message_key: String, has_cancel: bool, on_answer: Callable) -> void:
	var dialog = _screen(MessageDialog)
	dialog.message_key = message_key
	dialog.has_cancel = has_cancel
	dialog.answered.connect(on_answer)
	flow.push_overlay(dialog)

func open_quit_dialog() -> void:
	flow.push_overlay(_screen(QuitDialog))

func close_overlay(after: Callable = Callable()) -> void:
	_request(func():
		flow.pop_overlay()
		if after.is_valid():
			after.call())

func play_help_on_base_screen() -> void:
	var screen = flow.base_screen()
	if screen != null:
		screen.play_help()

func close_overlay_and_show_sign_in() -> void:
	close_overlay(func(): flow.goto(_screen(SignInScreen)))

func close_overlay_and_show_station_hub() -> void:
	close_overlay(func(): flow.goto(_screen(StationHubScreen)))

func leave_game() -> void:
	_request(_emit_exit)

func has_pending_change() -> bool:
	return _pending_change.is_valid()

func _screen(screen_script: GDScript) -> Rr1Screen:
	var screen: Rr1Screen = screen_script.new()
	screen.module = self
	return screen

func _activity_screen(activity: String) -> Rr1Screen:
	if activity == MATCH_ACTIVITY:
		return _screen(MatchIntroScreen)
	if activity == LABEL_ACTIVITY:
		var shows_demo = not label_demo_seen and label_level() == Rr1Session.MIN_LEVEL
		label_demo_seen = true
		return _screen(LabelIntroScreen) if shows_demo else _label_screen(false)
	var screen = _screen(ActivityPlaceholderScreen)
	screen.activity = activity
	return screen

func _label_screen(from_demo: bool) -> Rr1Screen:
	var screen = _screen(LabelScreen)
	screen.entered_from_hub = not from_demo
	screen.entered_from_demo = from_demo
	return screen

func _request_goto(screen_script: GDScript) -> void:
	_request(func(): flow.goto(_screen(screen_script)))

func _request(change: Callable) -> void:
	if _shut_down:
		return
	_pending_change = change

func _emit_exit() -> void:
	session.save()
	exit_requested.emit()

func _on_ticked(_tick_index: int) -> void:
	if not _pending_change.is_valid():
		return
	var change = _pending_change
	_pending_change = Callable()
	change.call()
