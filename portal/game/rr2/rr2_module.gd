class_name Rr2Module
extends TlcGameModule

const PlaceholderScreen = preload("res://game/rr2/screen/rr2_placeholder_screen.gd")

var host: TlcGameHost = null
var stage: TlcStage = null
var flow: TlcScreenFlow = null
var _shut_down = false
var _exit_pending = false

static func launcher_art(pack: TlcPack) -> Texture2D:
	var image = pack.background_in_palette_colors(Rr2Assets.MAIN_MENU_BACKGROUND, Rr2Assets.MAIN_MENU_PALETTE)
	if image == null:
		return null
	return ImageTexture.create_from_image(image)

func start(game_host: TlcGameHost) -> void:
	host = game_host
	stage = TlcStage.create(host.pack)
	stage.sound_channel = host.sound
	stage.attach_clock(host.clock)
	add_child(stage)
	flow = TlcScreenFlow.create(stage, host.clock)
	add_child(flow)
	host.clock.ticked.connect(_on_ticked)
	var screen = PlaceholderScreen.new()
	screen.module = self
	flow.goto(screen)

func shutdown() -> void:
	if _shut_down:
		return
	_shut_down = true
	_exit_pending = false
	if host != null and host.clock.ticked.is_connected(_on_ticked):
		host.clock.ticked.disconnect(_on_ticked)
	if flow != null:
		flow.close_all()
	if stage != null:
		stage.detach_clock()

func request_exit() -> void:
	if not _shut_down:
		_exit_pending = true

func _on_ticked(_tick_index: int) -> void:
	if not _exit_pending:
		return
	_exit_pending = false
	exit_requested.emit()
