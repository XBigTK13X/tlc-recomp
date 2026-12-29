class_name RrsQuitQuestion
extends TlcQuitDialog

var module: RrsModule = null
var table: Dictionary = {}
var view: RrsComposition = null
var curtain: TlcInkRect = null

func enter() -> void:
	freezes_screens_below = true
	table = module.words().table(RrsAssets.TABLE_QUIT_QUESTION)
	view = module.composition(str(table.composition))
	box_key = RrsAssets.QUIT_PLATE_SHEET
	yes_button_key = RrsAssets.QUIT_YES_SHEET
	no_button_key = RrsAssets.QUIT_NO_SHEET
	question_line = str(table.opened.sound)
	goodbye_line = str(table.confirmed.sound)
	yes_keys = [KEY_Y]
	no_keys = [KEY_N, KEY_ESCAPE]
	leave_requested.connect(_blacken)
	module.show_cursor()
	module.host.sound_pool.stop_all()
	module.sound_handles.clear()
	super()
	_place(box, box_key)
	_place(yes_button, yes_button_key)
	_place(no_button, no_button_key)

func exit() -> void:
	stop_sound()
	if curtain != null:
		curtain.free()
		curtain = null

func on_key_event(event: InputEventKey) -> bool:
	if _answered:
		return true
	if event.keycode == KEY_M and event.ctrl_pressed:
		if not event.echo:
			module.toggle_music()
		return true
	return false

func handle_back() -> void:
	on_hotspot(NO_SPOT)

func _add_button_spots() -> void:
	hotspots.add_predicate(YES_SPOT, _row_rect(yes_button_key), yes_button.is_opaque_at)
	hotspots.add_predicate(NO_SPOT, _row_rect(no_button_key), no_button.is_opaque_at)

func _row_index(sheet_key: String) -> int:
	return view.find_row(int(sheet_key.get_slice(":", 1)))

func _row_rect(sheet_key: String) -> Rect2i:
	return view.row_rect(_row_index(sheet_key))

func _place(actor: TlcActor, sheet_key: String) -> void:
	actor.layer = layer_base + RrsAssets.QUIT_ROW_LAYER + _row_index(sheet_key)
	actor.place_corner(_row_rect(sheet_key).position)

func _blacken() -> void:
	curtain = TlcInkRect.create(full_screen(), RrsAssets.SIGN_IN_BLACK_INK, true)
	stage.add_overlay_node(curtain, layer_base)
