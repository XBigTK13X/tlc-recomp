class_name RrkLakeEntranceExits
extends RefCounted

const CANOE_TWO_HIDES_AT = 8
const CANOE_ONE_HIDES_AT = 11

var screen = null
var cast: RrkLakeEntrance = null

func _init(owner_cast: RrkLakeEntrance) -> void:
	cast = owner_cast
	screen = owner_cast.screen
	cast.paddler.placement_entered.connect(_on_paddled)
	cast.paddler.sequence_finished.connect(_on_paddle_finished)

func leave(exit: RrkEntranceRules.Exit) -> void:
	if exit == RrkEntranceRules.Exit.SKILL_SITE:
		cast.hide_reader()
	_queue(RrkLakeEntranceRules.exit_steps(cast.far, exit, screen.host_present))

func leave_for_learn() -> void:
	_queue(RrkLakeEntranceRules.learn_steps(cast.far, screen.host_present))

func queue_paddle() -> void:
	screen.queue.play(cast.paddler, ["DefSeq"])

func show_canoes(shown: bool) -> void:
	cast.canoe_one.visible = shown
	cast.canoe_two.visible = shown

func _queue(steps: Array[String]) -> void:
	for step in steps:
		match step:
			RrkLakeEntranceRules.STEP_MATTIE_LINE:
				screen.queue.together([], [[cast.talkers.mattie_near, RrkAssets.P5_ENTRANCE_MAT_LIBRARY_SOUND]])
			RrkLakeEntranceRules.STEP_READER_LINE:
				screen.queue.then(cast.stand_reader_host)
				screen.queue.together([], [[cast.talkers.reader_host, RrkAssets.P5_ENTRANCE_READER_PADDLES_SOUND]])
				screen.queue.then(cast.reader_host.set_visible.bind(false))
			RrkLakeEntranceRules.STEP_READER_WAVES:
				screen.queue.then(cast.hide_reader)
				screen.queue.play(cast.waver, ["DefSeq"])
			RrkLakeEntranceRules.STEP_READER_PADDLES:
				queue_paddle()
			_:
				if step == "SayBye":
					screen.queue.then(cast.idle_reader.set_visible.bind(false))
				screen.queue.play(cast.mattie, [step])

func _on_paddled(_sequence_name: String, placement_index: int) -> void:
	if placement_index == CANOE_TWO_HIDES_AT:
		cast.canoe_two.visible = false
	elif placement_index == CANOE_ONE_HIDES_AT:
		cast.canoe_one.visible = false

func _on_paddle_finished(_sequence_name: String) -> void:
	cast.paddler.visible = false
