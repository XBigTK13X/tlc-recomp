extends TlcGameModule

const BACKGROUND_KEY = "FIXTURE_256:1"
const PALETTE_KEY = "FIXTURE_256:1"

var host: TlcGameHost
var tick_count = 0
var received_events: Array = []
var shutdown_count = 0
var exits_on_back = false
var offers_options = true
var options_toggles = 0

static func launcher_art(pack: TlcPack) -> Texture2D:
	var image = pack.background_in_palette_colors(BACKGROUND_KEY, PALETTE_KEY)
	if image == null:
		return null
	return ImageTexture.create_from_image(image)

func back_exits_game() -> bool:
	return exits_on_back

func can_toggle_options() -> bool:
	return offers_options

func toggle_options() -> void:
	options_toggles += 1

func zone_at(point: Vector2i) -> String:
	return "corner" if Rect2i(40, 40, 80, 40).has_point(point) else TlcScreen.ANYWHERE_ZONE

func start(game_host: TlcGameHost) -> void:
	host = game_host
	var background = Sprite2D.new()
	background.centered = false
	background.texture = host.pack.background_texture(BACKGROUND_KEY)
	background.scale = Vector2(native_size()) / Vector2(background.texture.get_size())
	add_child(background)
	host.clock.ticked.connect(_on_tick)

func shutdown() -> void:
	shutdown_count += 1
	if host != null and host.clock.ticked.is_connected(_on_tick):
		host.clock.ticked.disconnect(_on_tick)

func _on_tick(_tick_index: int) -> void:
	tick_count += 1

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch:
		received_events.append(event)
