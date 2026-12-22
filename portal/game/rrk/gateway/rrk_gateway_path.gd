class_name RrkGatewayPath
extends RefCounted

signal solved

var screen: RrkGatewayScreen = null

func build(gateway: RrkGatewayScreen) -> void:
	screen = gateway

func cast_config() -> Dictionary:
	return {}

func visited_index() -> int:
	return 0

func idle_ticks() -> int:
	return 0

func play_entry(first_visit: bool) -> void:
	if not first_visit:
		screen.set_locked(false)
		screen.cast.say_crow(return_line())
		screen.lock_line()
		return
	screen.cast.add_lines(first_visit_lines())
	screen.cast.then(screen.set_locked.bind(false))

func first_visit_lines() -> Array:
	return []

func return_line() -> String:
	return ""

func crow_click_line() -> String:
	return ""

func click_crow() -> void:
	screen.cast.say_crow(crow_click_line())

func mattie_line() -> String:
	return ""

func forward_region() -> Rect2i:
	return Rect2i()

func can_talk(_actor: String) -> bool:
	return not screen.cast.is_busy()

func interrupt() -> void:
	pass

func on_tick() -> void:
	pass

func idle_draws() -> int:
	return RrkGatewayScreen.IDLE_DRAWS

func locks_lines() -> bool:
	return false

func idle_other(_value: int) -> void:
	pass

func idle_props() -> Array:
	return []

func click(_spot_name: String) -> void:
	pass

func resume() -> void:
	pass

func release() -> void:
	screen = null
