extends Control

const LauncherUi = preload("res://script/scene/launcher/launcher_ui.gd")
const EXPLANATION = """No games are installed in this build.

The portal only plays games from retail copies you own. To add one:

1. Copy example-build.json to build.json, set each game's retail_path to your retail files, and set enabled to true.
2. Rebuild the portal with ./build_portal.sh debug (or release). The build extracts each enabled game and bundles it.
3. Start the rebuilt portal. Every game that extracted cleanly appears here."""

static func init_container() -> Control:
	return Control.new()

func _ready() -> void:
	LauncherUi.add_background(self)
	var page = LauncherUi.add_page(self)
	LauncherUi.add_title(page, "The Learning Company Portal")
	LauncherUi.add_body(page, EXPLANATION)
	var row = LauncherUi.add_button_row(page)
	var settings_button = LauncherUi.add_button(row, "Settings", func(): Portal.Scenes.goto(Portal.Scenes.SETTINGS_MENU))
	if OS.is_debug_build():
		LauncherUi.add_button(row, "Pack Spike", func(): Portal.Scenes.goto(Portal.Scenes.PACK_SPIKE))
	LauncherUi.add_button(row, "Quit", func(): Portal.Scenes.quit())
	settings_button.call_deferred("grab_focus")

func on_back_requested() -> void:
	Portal.Scenes.quit()
