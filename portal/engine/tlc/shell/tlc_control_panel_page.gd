class_name TlcControlPanelPage
extends RefCounted

class PanelButton:
	extends RefCounted

	var sheet_key = ""
	var position = Vector2i.ZERO
	var name_sound = ""
	var track = 0
	var action = Callable()
	var actor: TlcActor = null

var buttons: Array[PanelButton] = []
var on_enter = Callable()
var on_exit = Callable()
var actors: Array[TlcActor] = []
var built = false

func add_button(sheet_key: String, position: Vector2i, name_sound: String = "", track: int = 0) -> PanelButton:
	var button = PanelButton.new()
	button.sheet_key = sheet_key
	button.position = position
	button.name_sound = name_sound
	button.track = track
	buttons.append(button)
	return button

func button_with_sheet(sheet_key: String) -> PanelButton:
	for button in buttons:
		if button.sheet_key == sheet_key:
			return button
	return null
