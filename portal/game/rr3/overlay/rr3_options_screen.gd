class_name Rr3OptionsScreen
extends Rr3PanelScreen

const PANEL_WIDTH = 440
const DONE_SPOT = "done"
const ON_SUFFIX = "_on"
const OFF_SUFFIX = "_off"
const ON_LABEL = "On"
const OFF_LABEL = "Off"
const DONE_LABEL = "Done"
const PORT_LABELS = {
	Rr3OptionsRules.CHALLENGE_LEVELS: "Challenge Levels",
	Rr3OptionsRules.CHALLENGE_LEVEL: "Challenge Level",
	Rr3OptionsRules.HELP: "Help",
	Rr3OptionsRules.SAVE_NEWSPAPER: "Save Newspaper",
}
const RETAIL_LABELS = {
	Rr3OptionsRules.SOUND: Rr3Assets.UI_SOUND,
	Rr3OptionsRules.VOICE: Rr3Assets.UI_VOICE,
	Rr3OptionsRules.RETURN_TO_MENU: Rr3Assets.UI_RETURN_TO_MENU,
	Rr3OptionsRules.NEW_PLAYER: Rr3Assets.UI_NEW_PLAYER,
	Rr3OptionsRules.SAVE_EXIT: Rr3Assets.UI_SAVE_AND_EXIT,
}
const TOGGLES = [Rr3OptionsRules.SOUND, Rr3OptionsRules.VOICE]

var screen_name = ""

func commands() -> Array:
	return Rr3OptionsRules.commands_for(screen_name)

func label(command: String) -> String:
	if PORT_LABELS.has(command):
		return PORT_LABELS[command]
	return module.ui_text(RETAIL_LABELS[command] + Rr3Assets.UI_TITLE_SUFFIX)

func setting(command: String) -> bool:
	return module.session.sound_enabled() if command == Rr3OptionsRules.SOUND else module.session.voice_enabled()

func build() -> void:
	var buttons = commands().filter(func(command): return not TOGGLES.has(command))
	var button_rows = ceili(float(buttons.size()) / COLUMN_COUNT)
	add_panel(Vector2i(PANEL_WIDTH, rows_height(TOGGLES.size() + button_rows + 1)))
	var top = panel_rect.position.y + PADDING
	for command in TOGGLES:
		_add_toggle(command, top)
		top += ROW_HEIGHT + SPACING
	for ii in buttons.size():
		add_button(buttons[ii], label(buttons[ii]), column_rect(top + (ii / COLUMN_COUNT) * (ROW_HEIGHT + SPACING), ii % COLUMN_COUNT))
	add_button(DONE_SPOT, DONE_LABEL, row_rect(top + button_rows * (ROW_HEIGHT + SPACING)))

func can_toggle_options() -> bool:
	return not closing

func toggle_options() -> void:
	close()

func on_hotspot(spot_name: String) -> void:
	if spot_name == DONE_SPOT:
		close()
		return
	for command in TOGGLES:
		if spot_name == command + ON_SUFFIX or spot_name == command + OFF_SUFFIX:
			_set_setting(command, spot_name == command + ON_SUFFIX)
			return
	if commands().has(spot_name):
		close(module.run_command.bind(spot_name, screen_name))

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE or keycode == KEY_ENTER or keycode == KEY_KP_ENTER:
		close()

func _add_toggle(command: String, top: int) -> void:
	add_text(label(command), column_rect(top, 0), style.text_ink, false)
	var area = column_rect(top, 1)
	var width = (area.size.x - SPACING) / 2
	add_button(command + ON_SUFFIX, ON_LABEL, Rect2i(area.position, Vector2i(width, ROW_HEIGHT)), setting(command))
	add_button(command + OFF_SUFFIX, OFF_LABEL, Rect2i(area.position + Vector2i(width + SPACING, 0), Vector2i(width, ROW_HEIGHT)), not setting(command))

func _set_setting(command: String, enabled: bool) -> void:
	if command == Rr3OptionsRules.SOUND:
		module.set_sound(enabled)
	else:
		module.set_voice(enabled)
	rebuild()
