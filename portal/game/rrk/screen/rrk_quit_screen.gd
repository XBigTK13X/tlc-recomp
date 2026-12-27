class_name RrkQuitScreen
extends RrkScreen

signal answered(accepted: bool)

const BLOCK_SPOT = "block"
const YES_SPOT = "yes"
const NO_SPOT = "no"
const BACK_SPOT = "back"

var screen_name = "quit_box"
var box: RrkAnimationPlayer = null
var yes_head: RrkAnimationPlayer = null
var no_head: RrkAnimationPlayer = null
var answer_given = false
var question_started = false

func enter() -> void:
	box = _place(RrkAssets.QUIT_BOX, RrkAssets.QUIT_BOX_LAYER, RrkAssets.QUIT_BOX_POSITION)
	if box != null:
		box.show_cel(0)
	yes_head = _place(RrkAssets.QUIT_HEADS, RrkAssets.QUIT_HEAD_LAYER, RrkAssets.QUIT_YES_POSITION)
	no_head = _place(RrkAssets.QUIT_HEADS, RrkAssets.QUIT_HEAD_LAYER, RrkAssets.QUIT_NO_POSITION)
	if yes_head != null:
		yes_head.play_sequence(RrkAssets.QUIT_YES_SEQUENCE)
	if no_head != null:
		no_head.play_sequence(RrkAssets.QUIT_NO_SEQUENCE)
	hotspots.add_rect(BLOCK_SPOT, full_screen())
	spot_cursors[BLOCK_SPOT] = RrkAssets.CURSOR_ARROW
	hotspots.add_rect(YES_SPOT, RrkAssets.QUIT_YES_RECT)
	hotspots.add_rect(NO_SPOT, RrkAssets.QUIT_NO_RECT)
	hotspots.add_rect(BACK_SPOT, Rect2i())
	hotspots.bind_key(KEY_ESCAPE, BACK_SPOT)
	var channel = sound_channel()
	if channel != null:
		question_started = channel.play(RrkAssets.QUIT_QUESTION_SOUND, LINE_PRIORITY, TlcSoundChannel.Category.SPEECH)

func exit() -> void:
	stop_sound()
	for player in [box, yes_head, no_head]:
		if player != null and is_instance_valid(player):
			if player.get_parent() != null:
				player.get_parent().remove_child(player)
			player.free()
	box = null
	yes_head = null
	no_head = null

func set_frozen(frozen: bool) -> void:
	super(frozen)
	for player in [yes_head, no_head]:
		if player != null:
			player.paused = frozen

func on_key_event(event: InputEventKey) -> bool:
	if event.echo:
		return true
	match RrkLeaveRules.answer(event.keycode):
		RrkLeaveRules.Answer.YES:
			say_yes()
		RrkLeaveRules.Answer.NO:
			say_no()
	return event.keycode != KEY_ESCAPE

func on_hotspot(spot_name: String) -> void:
	match spot_name:
		YES_SPOT:
			say_yes()
		NO_SPOT, BACK_SPOT:
			say_no()

func handle_back() -> void:
	say_no()

func say_yes() -> void:
	if answer_given:
		return
	answer_given = true
	stop_sound()
	module.session.save()
	module.leave_game()
	answered.emit(true)

func say_no() -> void:
	if answer_given:
		return
	answer_given = true
	stop_sound()
	module.close_overlay()
	answered.emit(false)

func _place(sheet_key: String, layer: int, point: Vector2i) -> RrkAnimationPlayer:
	var player = RrkSheetLoader.player(module.host.pack, sheet_key, null)
	if player == null:
		return null
	stage.actor_layer.add_child(player)
	player.z_index = layer_base + layer
	player.set_placed_position(point)
	return player
