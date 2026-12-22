class_name RrkGetYourBearingsDemo
extends RefCounted

const FINAL_LINES = {2: ["05", "05A", "05B", "05C", "05D", "05E"], 3: ["06", "06A", "06B", "06C", "06D", "06E", "06F"], 4: ["07"]}

var screen: RrkGetYourBearingsScreen = null
var active = false
var step = 0

func _init(owner_screen: RrkGetYourBearingsScreen) -> void:
	screen = owner_screen

func begin() -> void:
	active = true
	step = RrkGetYourBearingsRules.demo_start(screen.current_round.level)

func clips() -> Array:
	return FINAL_LINES.get(screen.current_round.level, []).map(func(line_id): return RrkAssets.GET_YOUR_BEARINGS_BABY_SOUNDS[line_id])

func on_line_started(clip: String) -> void:
	if not active or clip == "":
		return
	var level = screen.current_round.level
	if level == 1:
		_apply_clue()
	elif level == RrkGetYourBearingsRules.LAST_LEVEL:
		if clip == RrkAssets.GET_YOUR_BEARINGS_BABY_SOUNDS["07"]:
			_apply_clue()
	elif RrkGetYourBearingsRules.demo_done(level, step):
		_apply_clue()
	else:
		if step >= 1:
			screen.board.show_demo(RrkGetYourBearingsRules.demo_cells(level, step))
		step += 1

func _apply_clue() -> void:
	active = false
	screen.board.clear_demo()
	screen.board.highlight(screen.rules.current_clue(screen.current_round).kind)
