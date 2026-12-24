class_name RrfBoardMeasureScene
extends RefCounted

const FIRST_TRACK = 0
const REST_FRAME = 0
const LIT_FRAME = 1
const SPARK_SITE = "board_measure_spark"

var project = 0
var built = 0
var project_actor: TlcActor = null
var cloud_actor: TlcActor = null
var wall_actors: Array[TlcActor] = []
var sparks: RrfClipQueue = null
var spark_keys: Array[String] = []
var _wall_frames: Array[int] = []
var _screen: RrfScreen = null

static func create(screen: RrfScreen, sounds: TlcSoundPool, first_project: int) -> RrfBoardMeasureScene:
	var scene = RrfBoardMeasureScene.new()
	scene._screen = screen
	scene.project_actor = screen.create_actor(RrfAssets.BOARD_MEASURE_PROJECT_SHEETS[first_project], RrfAssets.BOARD_MEASURE_PROJECT_LAYER)
	scene.cloud_actor = screen.create_actor(RrfAssets.BOARD_MEASURE_CLOUD_CLOSE_SHEET, RrfAssets.BOARD_MEASURE_CLOUD_LAYER)
	for unit in RrfAssets.BOARD_MEASURE_WALL_SHEETS.size():
		var actor = screen.create_actor(RrfAssets.BOARD_MEASURE_WALL_SHEETS[unit], RrfAssets.BOARD_MEASURE_WALL_LAYER + unit)
		actor.show_frame(FIRST_TRACK, REST_FRAME)
		scene.wall_actors.append(actor)
		scene._wall_frames.append(REST_FRAME)
	scene.sparks = RrfClipQueue.create(screen, sounds)
	scene.show_project(first_project, 0)
	return scene

func show_project(new_project: int, boards_built: int) -> void:
	project = new_project
	built = boards_built
	project_actor.load_sheet(_screen.stage.pack.sheet(RrfAssets.BOARD_MEASURE_PROJECT_SHEETS[project]))
	project_actor.show_frame(FIRST_TRACK, built)

func show_wall(carried_unit: int, lit_unit: int) -> void:
	for unit in wall_actors.size():
		wall_actors[unit].visible = unit != carried_unit
		var frame = LIT_FRAME if unit == lit_unit else REST_FRAME
		if _wall_frames[unit] != frame:
			_wall_frames[unit] = frame
			wall_actors[unit].show_frame(FIRST_TRACK, frame)

func wall_frame(unit: int) -> int:
	return _wall_frames[unit]

func add_cloud(queue: RrfClipQueue, sheet_key: String) -> void:
	queue.add_actor_animation(cloud_actor, _screen.stage.pack.sheet(sheet_key), true)

func start_sparks() -> void:
	spark_keys.clear()
	for ii in RrfAssets.BOARD_MEASURE_SPARK_COUNT:
		var key = RrfAssets.BOARD_MEASURE_LAST_SPARK_SHEET
		if ii != RrfAssets.BOARD_MEASURE_LAST_SPARK:
			key = RrfAssets.BOARD_MEASURE_SPARK_SHEETS[_screen.pick(SPARK_SITE, RrfAssets.BOARD_MEASURE_SPARK_SHEETS.size())]
		spark_keys.append(key)
		sparks.add_animation(_screen.stage.pack.sheet(key), RrfAssets.BOARD_MEASURE_SPARK_LAYER)
	sparks.start_next()

func tick() -> void:
	sparks.tick()

func clear() -> void:
	sparks.clear()
