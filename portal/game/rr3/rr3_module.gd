class_name Rr3Module
extends TlcShellModule

const PlaceholderScreen = preload("res://game/rr3/screen/rr3_placeholder_screen.gd")

static func launcher_art(pack: TlcPack) -> Texture2D:
	var image = pack.background_in_palette_colors(Rr3Assets.MAIN_MENU_BACKGROUND, Rr3Assets.MAIN_MENU_PALETTE)
	if image == null:
		return null
	return ImageTexture.create_from_image(image)

func back_exits_game() -> bool:
	return true

func start(game_host: TlcGameHost) -> void:
	start_shell(game_host)
	var screen = PlaceholderScreen.new()
	screen.module = self
	flow.goto(screen)
