class_name RrkCountingLakeIntro
extends RefCounted

const WELCOME_LINES = ["RRMESS", "RRPICKUP"]
const HURRY_LINE = "RRHURRY1"
const HELP_LINE = "MATGLADTOHELP"
const READY_LINE = "RRREADY"
const EXAMPLE_SUFFIX = "EX"

var screen: RrkCountingLakeScreen = null
var cues: Array[Dictionary] = []
var demo_elapsed = 0
var demo_cue_index = 0
var demo_running = false

func _init(owner_screen: RrkCountingLakeScreen) -> void:
	screen = owner_screen

func welcome_due() -> bool:
	return not screen.session().practice and not screen.session().intro_played(screen.path)

func welcome_steps() -> Array:
	var lines: Array = WELCOME_LINES.duplicate()
	if screen.session().spike_speed() > 0:
		lines.append(HURRY_LINE)
	lines.append(HELP_LINE)
	return RrkCountingLakeTalker.line_steps(lines)

func prompt_steps(with_ready: bool) -> Array:
	var steps: Array = []
	if screen.instruct:
		screen.instruct = false
		steps += instruction_steps()
		with_ready = true
	if with_ready:
		steps.append(RrkCountingLakeTalker.line_step(READY_LINE))
	steps += RrkCountingLakeTalker.line_steps(RrkCountingLakeRules.prompt_lines(screen.card_round))
	steps.append(RrkCountingLakeTalker.call_step(screen.after_prompt))
	return steps

func instruction_steps() -> Array:
	var steps: Array = []
	for line_name in RrkCountingLakeRules.instruction_lines(screen.level, screen.session().spike_speed()):
		steps.append(RrkCountingLakeTalker.line_step(line_name))
		if line_name.ends_with(EXAMPLE_SUFFIX):
			steps.append(RrkCountingLakeTalker.call_step(end_demo))
	return steps

func on_line_started(line_name: String) -> void:
	if line_name.ends_with(EXAMPLE_SUFFIX):
		begin_demo()

func begin_demo() -> void:
	var pieces = RrkCountingLakeRules.demo_pieces(screen.level)
	if pieces.is_empty():
		return
	screen.board.show_demo(pieces)
	cues = RrkCountingLakeRules.demo_cues(screen.level)
	demo_elapsed = 0
	demo_cue_index = 0
	demo_running = true

func end_demo() -> void:
	demo_running = false
	cues.clear()
	if screen.board != null:
		screen.board.clear_demo()

func on_tick(milliseconds: int) -> void:
	if not demo_running:
		return
	demo_elapsed += milliseconds
	while demo_cue_index < cues.size() and demo_elapsed >= int(cues[demo_cue_index].time_ms):
		var cue: Dictionary = cues[demo_cue_index]
		screen.board.mark_demo(int(cue.piece), bool(cue.outline))
		demo_cue_index += 1
