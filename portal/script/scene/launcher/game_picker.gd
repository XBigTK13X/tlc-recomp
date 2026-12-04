extends Control

const LauncherUi = preload("res://script/scene/launcher/launcher_ui.gd")
const TILE_WIDTH = 320.0
const TILE_ART_SIZE = Vector2(256, 192)
const TILE_SPACING = 24

static func init_container() -> Control:
	return Control.new()

var games: Array = []
var tiles: Array = []
var selected_game_id = ""
var play_button: Button
var _grid: GridContainer

func _ready() -> void:
	games = Portal.Registry.available_games()
	if games.is_empty():
		Portal.Scenes.goto(Portal.Scenes.NO_GAMES_INSTALLED)
		return
	LauncherUi.add_background(self)
	var page = LauncherUi.add_page(self)
	LauncherUi.add_title(page, "The Learning Company Portal")
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	_grid = GridContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", TILE_SPACING)
	_grid.add_theme_constant_override("v_separation", TILE_SPACING)
	scroll.add_child(_grid)
	for game in games:
		tiles.append(_build_tile(game))
	var row = LauncherUi.add_button_row(page)
	play_button = LauncherUi.add_button(row, "Play", play_selected)
	LauncherUi.add_button(row, "Settings", func(): Portal.Scenes.goto(Portal.Scenes.SETTINGS_MENU))
	if OS.is_debug_build():
		LauncherUi.add_button(row, "Pack Spike", func(): Portal.Scenes.goto(Portal.Scenes.PACK_SPIKE))
	LauncherUi.add_button(row, "Quit", func(): Portal.Scenes.quit())
	resized.connect(_update_columns)
	_update_columns()
	var initial_game_id = Portal.Settings.last_game_id()
	if game_index(initial_game_id) < 0:
		initial_game_id = games[0].game_id
	select_game(initial_game_id)
	tiles[game_index(initial_game_id)].call_deferred("grab_focus")

func on_back_requested() -> void:
	Portal.Scenes.quit()

func game_index(game_id: String) -> int:
	for index in games.size():
		if games[index].game_id == game_id:
			return index
	return -1

func select_game(game_id: String) -> void:
	var index = game_index(game_id)
	if index < 0:
		return
	selected_game_id = game_id
	for tile_index in tiles.size():
		tiles[tile_index].button_pressed = tile_index == index

func play_selected() -> void:
	if selected_game_id == "":
		return
	Portal.Scenes.goto(Portal.Scenes.GAME_HOST, {"game_id": selected_game_id})

func _on_tile_pressed(game_id: String) -> void:
	if selected_game_id == game_id:
		play_selected()
		return
	select_game(game_id)

func _build_tile(game: Dictionary) -> Button:
	var tile = Button.new()
	tile.name = "Tile_" + game.game_id
	tile.toggle_mode = true
	tile.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	tile.text = game.title
	tile.icon = _launcher_art(game.game_id)
	tile.expand_icon = true
	tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	tile.custom_minimum_size = Vector2(TILE_WIDTH, TILE_ART_SIZE.y + 72)
	tile.add_theme_font_size_override("font_size", LauncherUi.BODY_FONT_SIZE)
	tile.add_theme_constant_override("icon_max_width", int(TILE_ART_SIZE.x))
	tile.pressed.connect(_on_tile_pressed.bind(game.game_id))
	tile.focus_entered.connect(select_game.bind(game.game_id))
	_grid.add_child(tile)
	return tile

func _launcher_art(game_id: String) -> Texture2D:
	var module_script = Portal.Registry.module_script(game_id)
	var pack = Portal.Registry.open_game(game_id)
	if module_script == null or pack == null:
		return null
	var art = module_script.launcher_art(pack)
	pack.close()
	return art

func _update_columns() -> void:
	if _grid == null:
		return
	var available_width = size.x - LauncherUi.PAGE_MARGIN * 2
	_grid.columns = maxi(1, int((available_width + TILE_SPACING) / (TILE_WIDTH + TILE_SPACING)))
