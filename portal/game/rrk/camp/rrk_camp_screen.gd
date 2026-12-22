class_name RrkCampScreen
extends RrkScreen

var players: Array = []
var played_clips: Array = []
var pool: TlcSoundPool = null
var cursor_hidden = false
var _covered: Array = []
var _saved_palette = ""
var _saved_background = ""
var _covering = false

func set_frozen(frozen: bool) -> void:
	super(frozen)
	for player in players:
		player.paused = frozen

func advance_animation(milliseconds: int) -> void:
	for player in players:
		player.advance(milliseconds)

func load_sheet(sheet_key: String, layer: int) -> RrkAnimationPlayer:
	var player = RrkSheetLoader.player(module.host.pack, sheet_key, pool)
	if player == null:
		return null
	stage.actor_layer.add_child(player)
	player.z_index = layer_base + layer
	player.set_placed_position(RrkSheetLoader.home_position(player))
	player.show_cel(0)
	players.append(player)
	return player

func play_clip(key: String) -> int:
	played_clips.append(key)
	return pool.play(key, TlcSoundChannel.Category.SPEECH)

func cover_scene(palette_key: String, background_key: String) -> void:
	_saved_palette = stage.palette_key
	_saved_background = stage.background_key
	_covering = true
	for child in stage.actor_layer.get_children():
		if child.visible:
			_covered.append(child)
			child.visible = false
	show_scene(palette_key, background_key)

func uncover_scene() -> void:
	if not _covering:
		return
	_covering = false
	for child in _covered:
		if is_instance_valid(child):
			child.visible = true
	_covered.clear()
	if _saved_palette != "":
		stage.set_palette(_saved_palette)
	if _saved_background != "":
		stage.set_background(_saved_background)

func free_player(player: RrkAnimationPlayer) -> void:
	if player == null or not players.has(player):
		return
	players.erase(player)
	player.get_parent().remove_child(player)
	player.queue_free()

func free_players() -> void:
	for player in players:
		if is_instance_valid(player):
			player.get_parent().remove_child(player)
			player.free()
	players.clear()
