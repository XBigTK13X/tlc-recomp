extends Logger

var error_count = 0
var messages: Array = []
var _mutex = Mutex.new()

func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	_record(file + ":" + str(line) + " " + function + ": " + code + " " + rationale)

func _log_message(message: String, error: bool) -> void:
	if error:
		_record(message)

func _record(message: String) -> void:
	_mutex.lock()
	error_count += 1
	messages.append(message)
	_mutex.unlock()
