class_name TlcSequence
extends RefCounted

signal cancelled

const MILLISECONDS_PER_TICK = 100

class StepWaiter:
	extends RefCounted

	signal released

	var done = false
	var predicate: Callable

	func check(first_value: Variant = null, _second_value: Variant = null) -> void:
		if done:
			return
		if predicate.is_valid() and not predicate.call(first_value):
			return
		release()

	func release() -> void:
		if done:
			return
		done = true
		released.emit()

var clock: TlcClock = null
var sound_channel = null
var _cancelled = false
var _pending: Array[StepWaiter] = []

static func create(sequence_clock: TlcClock, sequence_sound_channel) -> TlcSequence:
	var sequence = TlcSequence.new()
	sequence.clock = sequence_clock
	sequence.sound_channel = sequence_sound_channel
	return sequence

func is_cancelled() -> bool:
	return _cancelled

func pending_step_count() -> int:
	return _pending.size()

func cancel() -> void:
	if _cancelled:
		return
	_cancelled = true
	var waiters = _pending.duplicate()
	_pending.clear()
	for waiter in waiters:
		waiter.release()
	cancelled.emit()

func say(key: String, priority: int, category: TlcSoundChannel.Category = TlcSoundChannel.Category.SPEECH) -> bool:
	if _cancelled:
		return false
	if sound_channel == null or not sound_channel.play(key, priority, category):
		return true
	if not sound_channel.is_playing_key(key):
		return true
	return await _wait_for(sound_channel.finished, func(finished_key): return finished_key == key)

func wait_ms(milliseconds: int) -> bool:
	return await wait_ticks(ceili(float(milliseconds) / MILLISECONDS_PER_TICK))

func wait_ticks(count: int) -> bool:
	if _cancelled:
		return false
	if count <= 0:
		return true
	var remaining = [count]
	return await _wait_for(clock.ticked, func(_tick_index):
		remaining[0] -= 1
		return remaining[0] <= 0)

func until_held(actor: TlcActor) -> bool:
	if _cancelled:
		return false
	if actor.state == TlcActor.ActorState.HELD:
		return true
	return await _wait_for(actor.held, Callable())

func until_finished(actor: TlcActor) -> bool:
	if _cancelled:
		return false
	if actor.state == TlcActor.ActorState.STOPPED and not actor.is_active():
		return true
	return await _wait_for(actor.finished, Callable())

func until_sound_idle() -> bool:
	if _cancelled:
		return false
	if sound_channel == null or not sound_channel.is_playing():
		return true
	return await _wait_for(sound_channel.finished, func(_finished_key): return not sound_channel.is_playing())

func until_signal(source_signal: Signal) -> bool:
	if _cancelled:
		return false
	return await _wait_for(source_signal, Callable())

func _wait_for(source_signal: Signal, predicate: Callable) -> bool:
	var waiter = StepWaiter.new()
	waiter.predicate = predicate
	source_signal.connect(waiter.check)
	_pending.append(waiter)
	await waiter.released
	if is_instance_valid(source_signal.get_object()) and source_signal.is_connected(waiter.check):
		source_signal.disconnect(waiter.check)
	_pending.erase(waiter)
	return not _cancelled
