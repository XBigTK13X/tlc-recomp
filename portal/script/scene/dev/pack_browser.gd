extends Control

const TrackPlayer = preload("res://script/scene/dev/pack_browser_track_player.gd")
const KINDS = [TlcPack.KIND_SHEETS, TlcPack.KIND_BACKGROUNDS, TlcPack.KIND_SOUNDS, TlcPack.KIND_FONTS, TlcPack.KIND_PALETTES]
const DEFAULT_NATIVE_SIZE = Vector2i(512, 384)
const SIDE_PANEL_WIDTH = 300
const DETAIL_PANEL_WIDTH = 460
const PALETTE_SWATCH_COLUMNS = 16
const SOUND_PRIORITY = 1
const FONT_PREVIEW_TEXT = "Reader Rabbit 0123"
const FONT_PREVIEW_MARGIN = 16
const NO_BACKDROP = "(none)"

static func init_container() -> Control:
	return Control.new()

var pack: TlcPack = null
var kind = TlcPack.KIND_SHEETS
var selected_key = ""
var stage: TlcStage
var clock: TlcClock
var sound: TlcSoundChannel
var track_player
var _pack_path_argument = ""
var _game_ids: Array = []
var _viewport: SubViewport
var _native_size = DEFAULT_NATIVE_SIZE
var _game_picker: OptionButton
var _kind_picker: OptionButton
var _filter: LineEdit
var _key_list: ItemList
var _palette_picker: OptionButton
var _backdrop_picker: OptionButton
var _status: Label
var _font_row: HBoxContainer
var _font_text: LineEdit
var _ink_spin: SpinBox
var _preview_labels: Array[TlcTextLabel] = []
var _monospace: SystemFont

func configure(arguments: Dictionary) -> void:
	_pack_path_argument = str(arguments.get("pack_path", ""))

func _ready() -> void:
	_monospace = SystemFont.new()
	_monospace.font_names = PackedStringArray(["monospace"])
	_build_stage()
	_build_layout()
	_fill_games()

func _exit_tree() -> void:
	_close_pack()

func _build_stage() -> void:
	_viewport = SubViewport.new()
	_viewport.size = _native_size
	_viewport.transparent_bg = false
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	clock = TlcClock.new()
	clock.name = "Clock"
	add_child(clock)
	sound = TlcSoundChannel.new()
	sound.name = "Sound"
	add_child(sound)
	stage = TlcStage.create(null)
	stage.sound_channel = sound
	stage.attach_clock(clock)
	_viewport.add_child(stage)

func _build_layout() -> void:
	var background = ColorRect.new()
	background.color = Color(0.12, 0.12, 0.12)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var columns = HBoxContainer.new()
	columns.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(columns)
	columns.add_child(_build_side_panel())
	var picture = TextureRect.new()
	picture.texture = _viewport.get_texture()
	picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	columns.add_child(picture)
	columns.add_child(_build_detail_panel())

func _build_side_panel() -> VBoxContainer:
	var panel = VBoxContainer.new()
	panel.custom_minimum_size.x = SIDE_PANEL_WIDTH
	_game_picker = OptionButton.new()
	_game_picker.item_selected.connect(func(index): open_game(_game_ids[index]))
	panel.add_child(_game_picker)
	_kind_picker = OptionButton.new()
	for kind_name in KINDS:
		_kind_picker.add_item(kind_name)
	_kind_picker.item_selected.connect(func(index): show_kind(KINDS[index]))
	panel.add_child(_kind_picker)
	_filter = LineEdit.new()
	_filter.placeholder_text = "filter keys"
	_filter.text_changed.connect(func(_text): _fill_keys())
	panel.add_child(_filter)
	_key_list = ItemList.new()
	_key_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_key_list.item_selected.connect(func(index): select_key(_key_list.get_item_text(index)))
	panel.add_child(_key_list)
	var help = Label.new()
	help.text = "Space play/pause, Left/Right step,\n[ ] track, - = palette, R restart,\nPgUp/PgDn key, Enter replay sound, Esc exit"
	panel.add_child(help)
	return panel

func _build_detail_panel() -> VBoxContainer:
	var panel = VBoxContainer.new()
	panel.custom_minimum_size.x = DETAIL_PANEL_WIDTH
	_palette_picker = OptionButton.new()
	_palette_picker.item_selected.connect(func(index): set_palette(_palette_picker.get_item_text(index)))
	panel.add_child(_row("Palette - =", _palette_picker))
	_backdrop_picker = OptionButton.new()
	_backdrop_picker.item_selected.connect(func(index): _set_backdrop(_backdrop_picker.get_item_text(index)))
	panel.add_child(_row("Backdrop", _backdrop_picker))
	_font_text = LineEdit.new()
	_font_text.text = FONT_PREVIEW_TEXT
	_font_text.text_changed.connect(func(_text): _show_font())
	_ink_spin = SpinBox.new()
	_ink_spin.min_value = 0
	_ink_spin.max_value = 255
	_ink_spin.value_changed.connect(func(_value): _show_font())
	_font_row = _row("Text", _font_text)
	_font_row.add_child(_ink_spin)
	panel.add_child(_font_row)
	_status = Label.new()
	_status.add_theme_font_override("font", _monospace)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_status)
	track_player = TrackPlayer.new()
	track_player.size_flags_vertical = Control.SIZE_EXPAND_FILL
	track_player.setup(stage, clock, _monospace)
	track_player.status_changed.connect(func(text): _status.text = text)
	panel.add_child(track_player)
	return panel

func _row(text: String, control: Control) -> HBoxContainer:
	var row = HBoxContainer.new()
	var label = Label.new()
	label.text = text
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row

func _fill_games() -> void:
	_game_picker.clear()
	_game_ids.clear()
	if _pack_path_argument != "":
		_game_ids.append(_pack_path_argument)
		_game_picker.add_item(_pack_path_argument.get_file())
	else:
		for entry in Portal.Registry.available_games():
			_game_ids.append(entry.game_id)
			_game_picker.add_item(str(entry.get("title", entry.game_id)))
	if _game_ids.is_empty():
		_status.text = "No game packs. Build one with build_portal.sh or debug.sh."
		return
	open_game(_game_ids[0])

func open_game(game_id: String) -> bool:
	_close_pack()
	pack = TlcPack.open_path(game_id) if game_id == _pack_path_argument else Portal.Registry.open_game(game_id)
	if pack == null:
		_status.text = "Could not open " + game_id
		return false
	stage.pack = pack
	sound.pack = pack
	_fit_to_pack()
	_palette_picker.clear()
	for palette_key in pack.keys(TlcPack.KIND_PALETTES):
		_palette_picker.add_item(palette_key)
	_backdrop_picker.clear()
	_backdrop_picker.add_item(NO_BACKDROP)
	for background_key in pack.keys(TlcPack.KIND_BACKGROUNDS):
		_backdrop_picker.add_item(background_key)
	if _palette_picker.item_count > 0:
		set_palette(_palette_picker.get_item_text(0))
	show_kind(kind)
	return true

func _fit_to_pack() -> void:
	_native_size = DEFAULT_NATIVE_SIZE
	var background_keys = pack.keys(TlcPack.KIND_BACKGROUNDS)
	if not background_keys.is_empty():
		var first_size = pack.background_image(background_keys[0]).get_size()
		if first_size.x > 0 and first_size.y > 0:
			_native_size = Vector2i(first_size)
	_viewport.size = _native_size
	stage.native_size = _native_size

func _close_pack() -> void:
	if track_player != null:
		track_player.clear()
	_clear_font_preview()
	sound.stop()
	stage.set_background_texture(null)
	stage.pack = null
	sound.pack = null
	if pack != null:
		pack.close()
		pack = null

func show_kind(kind_name: String) -> void:
	kind = kind_name
	_kind_picker.select(KINDS.find(kind_name))
	_font_row.visible = kind == TlcPack.KIND_FONTS
	track_player.visible = kind == TlcPack.KIND_SHEETS
	_fill_keys()

func _fill_keys() -> void:
	_key_list.clear()
	if pack == null:
		return
	for key in pack.keys(kind):
		if _filter.text == "" or key.containsn(_filter.text):
			_key_list.add_item(key)

func select_key(key: String) -> void:
	selected_key = key
	for ii in _key_list.item_count:
		if _key_list.get_item_text(ii) == key:
			_key_list.select(ii)
			_key_list.ensure_current_is_visible()
	track_player.clear()
	_clear_font_preview()
	match kind:
		TlcPack.KIND_SHEETS:
			_set_backdrop(_backdrop_picker.get_item_text(_backdrop_picker.selected))
			track_player.show_sheet(pack.sheet(key))
		TlcPack.KIND_BACKGROUNDS:
			stage.set_background(key)
			_select_palette_if_present(key)
			_status.text = key + " " + str(stage.background.texture.get_size())
		TlcPack.KIND_SOUNDS:
			stage.set_background_texture(null)
			play_sound(key)
		TlcPack.KIND_FONTS:
			stage.set_background_texture(null)
			_show_font()
		TlcPack.KIND_PALETTES:
			stage.set_background_texture(_palette_swatch())
			_select_palette_if_present(key)
			_status.text = key

func step_key(delta: int) -> void:
	if _key_list.item_count == 0:
		return
	var selected = _key_list.get_selected_items()
	var index = selected[0] + delta if not selected.is_empty() else 0
	select_key(_key_list.get_item_text(posmod(index, _key_list.item_count)))

func set_palette(palette_key: String) -> void:
	if pack == null or not stage.set_palette(palette_key):
		return
	for ii in _palette_picker.item_count:
		if _palette_picker.get_item_text(ii) == palette_key:
			_palette_picker.select(ii)

func step_palette(delta: int) -> void:
	if _palette_picker.item_count > 0:
		set_palette(_palette_picker.get_item_text(posmod(_palette_picker.selected + delta, _palette_picker.item_count)))

func _select_palette_if_present(key: String) -> void:
	if pack.keys(TlcPack.KIND_PALETTES).has(key):
		set_palette(key)

func _set_backdrop(background_key: String) -> void:
	if background_key == NO_BACKDROP or pack == null:
		stage.set_background_texture(null)
	else:
		stage.set_background(background_key)

func play_sound(key: String) -> void:
	sound.stop()
	sound.play(key, SOUND_PRIORITY)
	var stream = pack.sound(key)
	if stream != null:
		_status.text = key + "  " + str(stream.mix_rate) + " Hz  " + str(snappedf(stream.get_length(), 0.001)) + " s  " + str(stream.data.size()) + " bytes"

func _show_font() -> void:
	_clear_font_preview()
	if pack == null or kind != TlcPack.KIND_FONTS or selected_key == "":
		return
	var font = pack.font(selected_key)
	if font == null:
		return
	var ink = int(_ink_spin.value)
	var baseline = FONT_PREVIEW_MARGIN + font.ascent()
	_preview_labels.append(stage.add_text_label(TlcTextLabel.create(font, _font_text.text, ink, Vector2i(FONT_PREVIEW_MARGIN, baseline))))
	_preview_labels.append(stage.add_text_label(TlcTextLabel.create(font, _font_text.text, ink, Vector2i(_native_size.x / 2, baseline + font.line_height() * 2), TlcTextLabel.Alignment.CENTER)))
	_preview_labels.append(stage.add_text_label(TlcTextLabel.create(font, _font_text.text, ink, Vector2i(FONT_PREVIEW_MARGIN, baseline + font.line_height() * 4), TlcTextLabel.Alignment.LEFT, true)))
	_status.text = selected_key + "  width " + str(font.measure(_font_text.text)) + "  ascent " + str(font.ascent()) + "  descent " + str(font.descent()) + "  kern " + str(font.kern_max())

func _clear_font_preview() -> void:
	for label in _preview_labels:
		stage.remove_text_label(label)
		label.free()
	_preview_labels.clear()

func _palette_swatch() -> ImageTexture:
	var cell = Vector2i(_native_size.x / PALETTE_SWATCH_COLUMNS, _native_size.y / PALETTE_SWATCH_COLUMNS)
	var image = Image.create_empty(_native_size.x, _native_size.y, false, Image.FORMAT_L8)
	for palette_index in 256:
		var cell_position = Vector2i(palette_index % PALETTE_SWATCH_COLUMNS, palette_index / PALETTE_SWATCH_COLUMNS) * cell
		image.fill_rect(Rect2i(cell_position, cell), Color8(palette_index, palette_index, palette_index))
	return ImageTexture.create_from_image(image)

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		if event.keycode == KEY_ESCAPE:
			get_viewport().gui_release_focus()
			get_viewport().set_input_as_handled()
		return
	if handle_shortcut(event.keycode):
		get_viewport().set_input_as_handled()

func handle_shortcut(keycode: Key) -> bool:
	match keycode:
		KEY_SPACE:
			track_player.toggle_play()
		KEY_RIGHT:
			track_player.step_forward()
		KEY_LEFT:
			track_player.step_back()
		KEY_BRACKETLEFT:
			track_player.next_track(-1)
		KEY_BRACKETRIGHT:
			track_player.next_track(1)
		KEY_R:
			track_player.restart()
		KEY_MINUS:
			step_palette(-1)
		KEY_EQUAL:
			step_palette(1)
		KEY_PAGEUP:
			step_key(-1)
		KEY_PAGEDOWN:
			step_key(1)
		KEY_ENTER, KEY_KP_ENTER:
			if kind == TlcPack.KIND_SOUNDS and selected_key != "":
				play_sound(selected_key)
		KEY_ESCAPE:
			Portal.Scenes.goto(Portal.Scenes.FIRST_SCENE)
		_:
			return false
	return true
