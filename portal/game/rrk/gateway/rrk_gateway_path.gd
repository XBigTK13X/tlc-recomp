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

func first_visit_lines() -> Array:
	return []

func return_line() -> String:
	return ""

func crow_click_line() -> String:
	return ""

func mattie_line() -> String:
	return ""

func idle_mattie() -> void:
	pass

func idle_props() -> Array:
	return []

func click(_spot_name: String) -> void:
	pass

func resume() -> void:
	pass

func release() -> void:
	screen = null
