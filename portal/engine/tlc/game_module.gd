class_name TlcGameModule
extends Node

signal exit_requested

const DEFAULT_NATIVE_SIZE = Vector2i(512, 384)

static func launcher_art(_pack: TlcPack) -> Texture2D:
	return null

func native_size() -> Vector2i:
	return DEFAULT_NATIVE_SIZE

func handle_back() -> bool:
	return false

func back_exits_game() -> bool:
	return false

func can_toggle_options() -> bool:
	return false

func toggle_options() -> void:
	pass

func zone_at(_point: Vector2i) -> String:
	return ""

func start(_host: TlcGameHost) -> void:
	pass

func shutdown() -> void:
	pass
