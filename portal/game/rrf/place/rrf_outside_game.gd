class_name RrfOutsideGame
extends RefCounted

var screen: RrfOutsideScreen = null

func build() -> void:
	pass

func on_press(_spot: String, _point: Vector2i) -> void:
	pass

func on_speech_over() -> void:
	pass

func cursor_for(_spot: String, _point: Vector2i) -> int:
	return RrfAssets.CursorNumber.ARROW

func on_tick() -> void:
	pass

func scene_after_greeting() -> void:
	pass

func solving_can_be_cut() -> bool:
	return true

func idle_lines() -> Array:
	return screen.talk.question

func release() -> void:
	pass
