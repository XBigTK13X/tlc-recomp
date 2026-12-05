extends VBoxContainer

signal status_changed(text: String)

const RANDOM_SEED = 1
const STATE_NAMES = {0: "STOPPED", 2: "IDLE", 3: "PLAYING", 5: "HELD"}
const CURRENT_MARKER = "> "
const OTHER_MARKER = "  "

var stage: TlcStage
var clock: TlcClock
var actor: TlcActor = null
var sheet: TlcAnimationSheet = null
var track_index = 0
var ticks_played = 0
var playing = false
var _last_callback = ""
var _replaying = false
var _track_picker: OptionButton
var _play_button: Button
var _base_x: SpinBox
var _base_y: SpinBox
var _layer_spin: SpinBox
var _event_list: ItemList
var _monospace: SystemFont

func setup(browser_stage: TlcStage, browser_clock: TlcClock, monospace: SystemFont) -> void:
	stage = browser_stage
	clock = browser_clock
	_monospace = monospace
	clock.pause()
	clock.ticked.connect(_on_ticked)
	_build()

func _build() -> void:
	_track_picker = OptionButton.new()
	_track_picker.item_selected.connect(func(index): select_track(index))
	add_child(_labeled("Track [ ]", _track_picker))
	var buttons = HBoxContainer.new()
	add_child(buttons)
	_play_button = _button(buttons, "Play (Space)", toggle_play)
	_button(buttons, "< Step", step_back)
	_button(buttons, "Step >", step_forward)
	_button(buttons, "Restart (R)", restart)
	var position_row = HBoxContainer.new()
	add_child(position_row)
	_base_x = _spin(position_row, "Base x", -1024, 1024)
	_base_y = _spin(position_row, "Base y", -1024, 1024)
	_layer_spin = _spin(position_row, "Layer", -32768, 32767)
	_event_list = ItemList.new()
	_event_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_event_list.add_theme_font_override("font", _monospace)
	_event_list.focus_mode = Control.FOCUS_NONE
	add_child(_event_list)

func _labeled(text: String, control: Control) -> HBoxContainer:
	var row = HBoxContainer.new()
	var label = Label.new()
	label.text = text
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row

func _button(parent: Control, text: String, action: Callable) -> Button:
	var button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _spin(parent: Control, text: String, minimum: int, maximum: int) -> SpinBox:
	var label = Label.new()
	label.text = text
	parent.add_child(label)
	var spin = SpinBox.new()
	spin.min_value = minimum
	spin.max_value = maximum
	spin.value_changed.connect(func(_value): restart())
	parent.add_child(spin)
	return spin

func show_sheet(new_sheet: TlcAnimationSheet) -> void:
	clear()
	sheet = new_sheet
	_track_picker.clear()
	for ii in sheet.track_count:
		_track_picker.add_item("track " + str(ii) + " (" + str(sheet.track(ii).size()) + " events)", ii)
	track_index = 0
	_set_without_restart(_base_x, 0)
	_set_without_restart(_base_y, 0)
	actor = TlcActor.new()
	actor.name = "BrowsedActor"
	actor.screen_callback.connect(func(code, event): _last_callback = str(code) + " (" + str(event.offset_x) + ", " + str(event.offset_y) + ", " + str(event.flags) + ")")
	stage.add_actor(actor, int(_layer_spin.value))
	select_track(0)

func clear() -> void:
	set_playing(false)
	if actor != null:
		stage.remove_actor(actor)
		actor.free()
		actor = null
	sheet = null
	_track_picker.clear()
	_event_list.clear()
	ticks_played = 0

func select_track(index: int) -> void:
	if sheet == null or index < 0 or index >= sheet.track_count:
		return
	track_index = index
	_track_picker.select(index)
	_fill_event_list()
	restart()

func next_track(delta: int) -> void:
	if sheet != null:
		select_track(posmod(track_index + delta, sheet.track_count))

func restart() -> void:
	if actor == null:
		return
	stage.random.seed = RANDOM_SEED
	actor.load_sheet(sheet)
	actor.layer = int(_layer_spin.value)
	actor.set_base_position(Vector2i(int(_base_x.value), int(_base_y.value)))
	actor.play(track_index)
	ticks_played = 0
	_last_callback = ""
	refresh_readout()

func toggle_play() -> void:
	set_playing(not playing)

func set_playing(value: bool) -> void:
	playing = value and actor != null
	if playing:
		if actor.state == TlcActor.ActorState.STOPPED:
			restart()
		clock.resume()
	else:
		clock.pause()
	if _play_button != null:
		_play_button.text = "Pause (Space)" if playing else "Play (Space)"

func step_forward() -> void:
	if actor == null:
		return
	set_playing(false)
	clock.step_ticks(1)

func step_back() -> void:
	if actor == null or ticks_played == 0:
		return
	set_playing(false)
	var target = ticks_played - 1
	_replaying = true
	restart()
	clock.step_ticks(target)
	_replaying = false
	refresh_readout()

func _on_ticked(_tick_index: int) -> void:
	if actor == null:
		return
	ticks_played += 1
	if not _replaying:
		refresh_readout()

func _set_without_restart(spin: SpinBox, value: int) -> void:
	spin.set_value_no_signal(value)

func _fill_event_list() -> void:
	_event_list.clear()
	if sheet == null:
		return
	var events: Array = sheet.track(track_index)
	for ii in events.size():
		_event_list.add_item(OTHER_MARKER + describe_event(ii, events[ii]))

static func code_name(code: int) -> String:
	if code >= 0:
		return "CEL " + str(code)
	if code <= TlcActor.SCREEN_CALLBACK_THRESHOLD:
		return "CALLBACK " + str(code)
	var name_text = TlcActor.AnimationCode.find_key(code)
	return name_text if name_text != null else "UNKNOWN " + str(code)

static func describe_event(index: int, event: TlcAnimationEvent) -> String:
	return "%3d %-19s x%d y%d f%d" % [index, code_name(event.code), event.offset_x, event.offset_y, event.flags]

func refresh_readout() -> void:
	if actor == null:
		status_changed.emit("")
		return
	var events: Array = sheet.track(track_index)
	for ii in _event_list.item_count:
		var marker = CURRENT_MARKER if ii == actor.event_index else OTHER_MARKER
		_event_list.set_item_text(ii, marker + describe_event(ii, events[ii]))
	if actor.event_index < _event_list.item_count:
		_event_list.select(actor.event_index)
		_event_list.ensure_current_is_visible()
	status_changed.emit(status_text())

func status_text() -> String:
	var cels: Array = []
	for drawn in actor.drawn_cels:
		cels.append(str(drawn.cel) + "@" + str(drawn.position.x) + "," + str(drawn.position.y))
	var lines = [
		"sheet " + sheet.key + " track " + str(track_index) + (" absolute" if sheet.uses_absolute_coordinates else ""),
		"tick " + str(ticks_played) + "  state " + STATE_NAMES.get(actor.state, str(actor.state)) + "  next event " + str(actor.event_index),
		"base " + str(actor.base_position.x) + "," + str(actor.base_position.y) + "  loops " + str(actor.loop_count) + "  repeat " + str(actor.repeat_counter) + "  label " + str(actor.label),
		"cels " + (", ".join(cels) if not cels.is_empty() else "none"),
	]
	if _last_callback != "":
		lines.append("last screen callback " + _last_callback)
	return "\n".join(lines)
