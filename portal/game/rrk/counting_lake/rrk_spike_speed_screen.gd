class_name RrkSpikeSpeedScreen
extends RrkCampScreen

const CATCH_SPOT = "catch"
const DONE_SPOT = "done"
const BUTTON_PREFIX = "speed_"
const SELECTED_CEL = 1
const NORMAL_CEL = 0
const TEXT_SIZE = 18
const TEXT_INK = 255

var speed = 0
var pointer: RrkAnimationPlayer = null
var buttons: Array = []
var done_button: RrkAnimationPlayer = null
var highlight: TlcInkRect = null
var title: RrkTextBlock = null
var face: RrkTextFace = null
var clip_handle = TlcSoundPool.NO_HANDLE

static func button_spot(value: int) -> String:
	return BUTTON_PREFIX + str(value)

func enter() -> void:
	freezes_screens_below = true
	pool = module.host.use_sound_pool()
	speed = clampi(module.session.spike_speed(), 0, RrkAssets.SEQUENCE_SPIKE_SPEEDS.size() - 1)
	var layers: Dictionary = RrkAssets.COUNTING_LAKE_SPEED_LAYERS
	_sheet(RrkAssets.SPIKE_SPEED_BACKDROP, layers.backdrop)
	_sheet(RrkAssets.SPIKE_SPEED_BAR, layers.bar)
	done_button = _sheet(RrkAssets.SPIKE_SPEED_DONE, layers.done)
	pointer = _sheet(RrkAssets.SPIKE_SPEED_POINTER, layers.pointer)
	for value in RrkAssets.SEQUENCE_SPIKE_SPEEDS.size():
		var button = _sheet(RrkAssets.SPIKE_SPEED_BUTTON, layers.button)
		_place(button, RrkAssets.SEQUENCE_SPIKE_SPEEDS[value])
		buttons.append(button)
	face = RrkTextFace.create(module.host.pack.font_file(RrkAssets.SIGN_IN_FONT), TEXT_SIZE)
	title = RrkTextBlock.make_words(face, module.host.pack.text(RrkAssets.SPIKE_SPEED_TEXT), TEXT_INK, RrkAssets.COUNTING_LAKE_SPEED_TITLE_WIDTH, RrkAssets.COUNTING_LAKE_SPEED_TITLE_POSITION)
	title.z_index = layer_base + RrkAssets.COUNTING_LAKE_DEPTH_BASE - layers.title
	add_widget(title)
	hotspots.add_rect(CATCH_SPOT, full_screen())
	spot_cursors[CATCH_SPOT] = RrkAssets.CURSOR_ARROW
	for value in buttons.size():
		hotspots.add_rect(button_spot(value), button_rect(value))
	hotspots.add_rect(DONE_SPOT, Rect2i(done_button.placed_position(), done_button.cel_regions[0].size))
	hotspots.bind_key(KEY_ESCAPE, DONE_SPOT)
	hotspots.bind_key(KEY_ENTER, DONE_SPOT)
	hotspots.bind_key(KEY_KP_ENTER, DONE_SPOT)
	choose(speed)
	var sounds = RrkAssets.SPIKE_SPEED_SOUNDS
	clip_handle = play_clip(sounds[randi() % sounds.size()])

func exit() -> void:
	if pool != null and clip_handle != TlcSoundPool.NO_HANDLE:
		pool.stop(clip_handle)
	clip_handle = TlcSoundPool.NO_HANDLE
	_clear_highlight()
	if title != null:
		release_widget(title)
	title = null
	free_players()
	buttons.clear()
	pointer = null
	done_button = null

func handle_back() -> void:
	module.go_back()

func on_hotspot(spot_name: String) -> void:
	if spot_name == DONE_SPOT:
		module.go_back()
	elif spot_name.begins_with(BUTTON_PREFIX):
		choose(int(spot_name.trim_prefix(BUTTON_PREFIX)))

func choose(value: int) -> bool:
	if value < 0 or value >= buttons.size():
		return false
	speed = value
	module.session.set_spike_speed(value)
	_place(pointer, RrkAssets.SEQUENCE_SPIKE_SPEEDS[value])
	for index in buttons.size():
		buttons[index].show_cel(SELECTED_CEL if index == value else NORMAL_CEL)
	_clear_highlight()
	highlight = TlcInkRect.create(button_rect(value).grow(RrkAssets.COUNTING_LAKE_SPEED_HIGHLIGHT_GROW), RrkAssets.COUNTING_LAKE_SPEED_HIGHLIGHT_INK, false)
	highlight.z_index = layer_base + RrkAssets.COUNTING_LAKE_DEPTH_BASE - RrkAssets.COUNTING_LAKE_SPEED_LAYERS.highlight
	stage.actor_layer.add_child(highlight)
	return true

func button_rect(value: int) -> Rect2i:
	var button: RrkAnimationPlayer = buttons[value]
	return Rect2i(button.placed_position(), button.cel_regions[NORMAL_CEL].size)

func _sheet(sheet_key: String, retail_layer: int) -> RrkAnimationPlayer:
	return load_sheet(sheet_key, RrkAssets.COUNTING_LAKE_DEPTH_BASE - retail_layer)

func _place(player: RrkAnimationPlayer, sequence_name: String) -> void:
	var placement: Dictionary = player.sequences[sequence_name].placements[0]
	player.set_placed_position(Vector2i(int(placement.x), int(placement.y)))
	if player != pointer:
		player.show_cel(NORMAL_CEL)

func _clear_highlight() -> void:
	if highlight != null and is_instance_valid(highlight):
		highlight.get_parent().remove_child(highlight)
		highlight.free()
	highlight = null
