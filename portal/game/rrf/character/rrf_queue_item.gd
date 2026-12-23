class_name RrfQueueItem
extends RefCounted

var started = false

func run() -> bool:
	if started:
		advance()
	else:
		started = true
		begin()
	return not is_over()

func begin() -> void:
	pass

func advance() -> void:
	pass

func is_over() -> bool:
	return true

func finish() -> void:
	pass
