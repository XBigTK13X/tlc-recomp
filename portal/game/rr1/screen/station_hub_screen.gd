extends Rr1Screen

func enter() -> void:
	show_scene(Rr1Assets.HUB_PALETTE, Rr1Assets.HUB_BACKGROUND)

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		module.open_quit_dialog()
