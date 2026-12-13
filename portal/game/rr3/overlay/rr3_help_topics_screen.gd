class_name Rr3HelpTopicsScreen
extends Rr3PanelScreen

const PANEL_WIDTH = 480
const DONE_SPOT = "done"
const TOPIC_PREFIX = "topic"

var screen_name = ""

func topics() -> Array:
	return Rr3OptionsRules.topics_for(screen_name)

func build() -> void:
	var topic_rows = ceili(float(topics().size()) / COLUMN_COUNT)
	add_panel(Vector2i(PANEL_WIDTH, rows_height(topic_rows + 1)))
	var top = panel_rect.position.y + PADDING
	for ii in topics().size():
		var pages = module.help_pages(topics()[ii])
		var title = pages[0] if not pages.is_empty() else ""
		add_button(TOPIC_PREFIX + str(ii), title, column_rect(top + (ii / COLUMN_COUNT) * (ROW_HEIGHT + SPACING), ii % COLUMN_COUNT))
	add_button(DONE_SPOT, module.ui_text(Rr3Assets.UI_HELP_DONE), row_rect(top + topic_rows * (ROW_HEIGHT + SPACING)))

func on_hotspot(spot_name: String) -> void:
	if spot_name == DONE_SPOT:
		close()
	elif spot_name.begins_with(TOPIC_PREFIX):
		close(module.open_help.bind(topics()[spot_name.trim_prefix(TOPIC_PREFIX).to_int()]))

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		close()
