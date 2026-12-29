class_name Rr3Screen
extends TlcShellScreen

const PALETTE_ENTRIES = 256
const PALETTE_CHANNELS = 3
const OPTIONS_SPOT = "options"
const OPTIONS_LABEL = "Options"

var module: Rr3Module = null

func asks_on_back() -> bool:
	return false

func ask_to_leave() -> void:
	module.open_quit_question()

func options_screen_name() -> String:
	return ""

func options_spot() -> String:
	return OPTIONS_SPOT

func options_button_rect() -> Rect2i:
	return Rr3Assets.OPTIONS_BUTTON_RECT

func add_options_button() -> void:
	var box = options_button_rect()
	add_widget(Rr3ButtonFace.create(stage.pack.font(Rr3Assets.FONT), box, OPTIONS_LABEL))
	hotspots.add_rect(OPTIONS_SPOT, box)

static func extreme_ink(pack: TlcPack, palette_key: String, brightest: bool) -> int:
	var colors = pack.palette_bytes(palette_key)
	var best_index = 0
	var best_sum = -1
	for ii in colors.size() / PALETTE_CHANNELS:
		var offset = ii * PALETTE_CHANNELS
		var channel_sum = colors[offset] + colors[offset + 1] + colors[offset + 2]
		var score = channel_sum if brightest else PALETTE_ENTRIES * PALETTE_CHANNELS - channel_sum
		if score > best_sum:
			best_sum = score
			best_index = ii
	return best_index

func ui_string(name: String) -> String:
	return stage.pack.tables().get(Rr3Assets.TABLE_UI_STRINGS, {}).get(name, "")
