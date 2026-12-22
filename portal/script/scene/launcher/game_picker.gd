extends Control

const LauncherUi = preload("res://script/scene/launcher/launcher_ui.gd")
const TileLayout = preload("res://script/scene/launcher/tile_layout.gd")
const TILE_ART_SIZE = 500
const TILE_FONT_SIZE = 20

static func init_container() -> Control:
	return Control.new()

var games: Array = []
var tiles: Array = []
var selected_game_id = ""
var play_button: Button
var _tile_area: Control

func _ready() -> void:
	games = Portal.Registry.available_games()
	if games.is_empty():
		Portal.Scenes.goto(Portal.Scenes.NO_GAMES_INSTALLED)
		return
	LauncherUi.add_background(self)
	var page = LauncherUi.add_page(self)
	LauncherUi.add_title(page, "The Learning Company Portal")
	_tile_area = Control.new()
	_tile_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(_tile_area)
	for game in games:
		tiles.append(_build_tile(game))
	var row = LauncherUi.add_button_row(page)
	play_button = LauncherUi.add_button(row, "Play", play_selected)
	LauncherUi.add_button(row, "Settings", func(): Portal.Scenes.goto(Portal.Scenes.SETTINGS_MENU))
	if OS.is_debug_build():
		LauncherUi.add_button(row, "Pack Spike", func(): Portal.Scenes.goto(Portal.Scenes.PACK_SPIKE))
	LauncherUi.add_button(row, "Quit", func(): Portal.Scenes.quit())
	_tile_area.resized.connect(_layout_tiles)
	_layout_tiles()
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
	tile.icon = Portal.Registry.cover_art(game.game_id)
	if tile.icon == null:
		tile.icon = _scaled_down(_launcher_art(game.game_id))
	tile.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tile.expand_icon = true
	tile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	tile.add_theme_font_size_override("font_size", TILE_FONT_SIZE)
	tile.pressed.connect(_on_tile_pressed.bind(game.game_id))
	tile.focus_entered.connect(select_game.bind(game.game_id))
	_tile_area.add_child(tile)
	return tile

func _launcher_art(game_id: String) -> Texture2D:
	var module_script = Portal.Registry.module_script(game_id)
	var pack = Portal.Registry.open_game(game_id)
	if module_script == null or pack == null:
		return null
	var art = module_script.launcher_art(pack)
	pack.close()
	return art

func _scaled_down(art: Texture2D) -> Texture2D:
	if art == null:
		return null
	var image = art.get_image()
	var longest_side = maxi(image.get_width(), image.get_height())
	if longest_side <= TILE_ART_SIZE:
		return art
	var scale_factor = float(TILE_ART_SIZE) / longest_side
	image.resize(roundi(image.get_width() * scale_factor), roundi(image.get_height() * scale_factor), Image.INTERPOLATE_LANCZOS)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _layout_tiles() -> void:
	var rects = TileLayout.tile_rects(tiles.size(), _tile_area.size)
	for tile_index in tiles.size():
		var tile = tiles[tile_index]
		tile.add_theme_constant_override("icon_max_width", int(rects[tile_index].size.y - TileLayout.TITLE_HEIGHT))
		tile.position = rects[tile_index].position
		tile.size = rects[tile_index].size
