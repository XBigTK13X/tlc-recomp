extends Node

func _ready() -> void:
	var version = str(ProjectSettings.get_setting("application/config/version", "unknown"))
	info("The Learning Company Portal v" + version + " starting on " + OS.get_name() + " (display=" + DisplayServer.get_name() + ")")
	info("Engine log: " + engine_log_path())

func engine_log_path() -> String:
	return ProjectSettings.globalize_path(str(ProjectSettings.get_setting("debug/file_logging/log_path", "user://logs/portal.log")))

func info(message: String) -> void:
	print(_format_line("INFO", message))

func warn(message: String) -> void:
	print(_format_line("WARN", message))

func error(message: String) -> void:
	printerr(_format_line("ERROR", message))

func _format_line(level: String, message: String) -> String:
	return "[" + Time.get_datetime_string_from_system(false, true) + "] [" + level + "] " + message
