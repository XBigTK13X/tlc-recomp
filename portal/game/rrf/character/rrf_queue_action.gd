class_name RrfQueueAction
extends RrfQueueItem

var on_begin = Callable()
var on_step = Callable()
var on_finish = Callable()
var busy_test = Callable()

static func create(begin_call: Callable, step_call: Callable = Callable(), busy_call: Callable = Callable(), finish_call: Callable = Callable()) -> RrfQueueAction:
	var action = RrfQueueAction.new()
	action.on_begin = begin_call
	action.on_step = step_call
	action.busy_test = busy_call
	action.on_finish = finish_call
	return action

static func counted(total: int, begin_call: Callable, step_call: Callable) -> RrfQueueAction:
	var progress = {"step": total + 1}
	var begin = func():
		progress.step = 0
		begin_call.call()
	var advance = func():
		if progress.step < total:
			step_call.call(progress.step)
		progress.step += 1
	var busy = func(): return progress.step <= total
	return create(begin, advance, busy)

func run() -> bool:
	if not started and is_over():
		started = true
		begin()
	if not is_over():
		advance()
	return not started or not is_over()

func begin() -> void:
	if on_begin.is_valid():
		on_begin.call()

func advance() -> void:
	if on_step.is_valid():
		on_step.call()

func is_over() -> bool:
	return not (busy_test.is_valid() and busy_test.call())

func finish() -> void:
	if on_finish.is_valid():
		on_finish.call()
