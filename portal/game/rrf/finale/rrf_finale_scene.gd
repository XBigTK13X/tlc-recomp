class_name RrfFinaleScene
extends RefCounted

const CORD_HOVER = "hover"
const CORD_PULL = "pulled"
const CORD_BACK = "back"

var curtain: TlcActor = null
var cord: TlcActor = null
var figures: Array[TlcActor] = []
var blinks: Array[TlcActor] = []
var cord_queue: RrfClipQueue = null
var cord_held = false
var _screen: TlcScreen = null

static func create(screen: TlcScreen, sounds: TlcSoundPool) -> RrfFinaleScene:
	var scene = RrfFinaleScene.new()
	scene._screen = screen
	scene.curtain = screen.create_actor(RrfAssets.FINALE_CURTAIN_SHEET, RrfAssets.FINALE_CURTAIN_LAYER)
	for figure in RrfAssets.FINALE_FIGURES:
		scene.figures.append(screen.create_actor(figure.leaving, RrfAssets.FINALE_FIGURE_LAYER))
		var blink = screen.create_actor(figure.blink, RrfAssets.FINALE_BLINK_LAYER)
		scene.blinks.append(blink)
	scene.cord = screen.create_actor(RrfAssets.FINALE_CORD_SHEETS[CORD_HOVER], RrfAssets.FINALE_CORD_LAYER)
	scene.cord_queue = RrfClipQueue.create(screen, sounds)
	scene.show_closed_curtain()
	scene.rest_cord()
	return scene

func tick() -> void:
	cord_queue.tick()

func release() -> void:
	cord_queue.clear()

func show_closed_curtain() -> void:
	_show(curtain, RrfAssets.FINALE_CURTAIN_SHEET, RrfAssets.FINALE_CURTAIN_CLOSED_FRAME)

func hide_curtain() -> void:
	curtain.hide_actor()

func open_curtain(queue: RrfClipQueue) -> void:
	queue.add_actor_animation(curtain, _sheet(RrfAssets.FINALE_CURTAIN_OPENING_SHEET), true)

func close_curtain(queue: RrfClipQueue, clips: RrfClipLibrary) -> void:
	queue.add_sheet_clip(clips.clip(RrfAssets.FINALE_CURTAIN_CLOSING_TRACK), _sheet(RrfAssets.FINALE_CURTAIN_OPENING_SHEET), RrfAssets.FINALE_CURTAIN_LAYER)

func figure_comes(queue: RrfClipQueue, figure_index: int) -> void:
	queue.add_actor_animation(figures[figure_index], _sheet(RrfAssets.FINALE_FIGURES[figure_index].coming), true)

func figure_leaves(queue: RrfClipQueue, figure_index: int) -> void:
	var figure: Dictionary = RrfAssets.FINALE_FIGURES[figure_index]
	queue.add_sound(figure.sound)
	queue.add_actor_animation(figures[figure_index], _sheet(figure.leaving), true)

func point_figures(region: int) -> void:
	var pointed = RrfFinaleRules.figure_of(region)
	for ii in figures.size():
		if figures[ii].state == TlcActor.ActorState.PLAYING:
			continue
		var figure: Dictionary = RrfAssets.FINALE_FIGURES[ii]
		var key: String = figure.hover if ii == pointed else figure.leaving
		if figures[ii].sheet.key != key or not figures[ii].is_active():
			_show(figures[ii], key, 0)
		if ii == pointed:
			blinks[ii].hide_actor()

func show_blinks(shown: Array, region: int) -> void:
	for ii in blinks.size():
		var is_shown = shown.has(ii) and RrfFinaleRules.figure_of(region) != ii
		if not is_shown:
			blinks[ii].hide_actor()
		elif not blinks[ii].is_active():
			blinks[ii].show_frame(0, 0)

func hide_blinks() -> void:
	for blink in blinks:
		blink.hide_actor()

func point_cord(is_over: bool) -> void:
	if is_over == cord_held:
		return
	cord_held = is_over
	_move_cord(CORD_HOVER if is_over else CORD_BACK)

func pull_cord() -> void:
	_move_cord(CORD_PULL)

func rest_cord() -> void:
	cord_queue.clear()
	cord_held = false
	_show(cord, RrfAssets.FINALE_CORD_SHEETS[CORD_HOVER], 0)

func _move_cord(motion: String) -> void:
	cord_queue.clear()
	cord_queue.add_sound(RrfAssets.FINALE_CORD_SOUNDS[motion])
	cord_queue.add_actor_animation(cord, _sheet(RrfAssets.FINALE_CORD_SHEETS[motion]), true)
	cord_queue.start_next()

func _sheet(key: String) -> TlcAnimationSheet:
	return _screen.stage.pack.sheet(key)

func _show(actor: TlcActor, key: String, frame: int) -> void:
	actor.load_sheet(_sheet(key))
	actor.show_frame(0, frame)
