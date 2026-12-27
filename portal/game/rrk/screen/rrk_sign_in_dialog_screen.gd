class_name RrkSignInDialogScreen
extends RrkScreen

const BLOCK_SPOT = "block"
const FIRST_SPOT = "first"
const SECOND_SPOT = "second"
const BACK_SPOT = "back"
const PANEL_LAYER = 1

var panel_sheet = ""
var first_rect = Rect2i()
var second_rect = Rect2i()
var panel: RrkAnimationPlayer = null

func enter() -> void:
	panel = RrkSheetLoader.player(module.host.pack, panel_sheet, null)
	if panel != null:
		stage.actor_layer.add_child(panel)
		panel.z_index = layer_base + PANEL_LAYER
		panel.set_placed_position(RrkAssets.SIGN_IN_PANEL_POSITION)
		panel.show_cel(0)
	hotspots.add_rect(BLOCK_SPOT, full_screen())
	spot_cursors[BLOCK_SPOT] = RrkAssets.CURSOR_ARROW
	hotspots.add_rect(FIRST_SPOT, first_rect)
	hotspots.add_rect(SECOND_SPOT, second_rect)
	hotspots.bind_key(KEY_ESCAPE, BACK_SPOT)
	hotspots.add_rect(BACK_SPOT, Rect2i())

func exit() -> void:
	if panel != null:
		panel.get_parent().remove_child(panel)
		panel.free()
		panel = null

func on_hotspot(spot_name: String) -> void:
	match spot_name:
		FIRST_SPOT:
			choose_first()
		SECOND_SPOT, BACK_SPOT:
			choose_second()

func handle_back() -> void:
	choose_second()

func choose_first() -> void:
	pass

func choose_second() -> void:
	module.close_overlay()

func sign_in_screen() -> RrkSignInScreen:
	return module.flow.base_screen() as RrkSignInScreen
