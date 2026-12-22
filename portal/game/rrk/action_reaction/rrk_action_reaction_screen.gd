class_name RrkActionReactionScreen
extends RrkCampScreen

enum State { INSTRUCTIONS, TURNING, NARRATING, AUTO_WAIT, WAITING }

const EXIT_SPOT = "exit"
const PICTURE_SPOT = "picture"
const ENDING_SPOTS = ["ending_left", "ending_middle", "ending_right"]
const SAME_STORY_SPOT = "same_story"
const OTHER_STORY_SPOT = "other_story"
const TALK_SEQUENCE = "Talk"
const REST_SEQUENCE = "Blink"
const PATH_SCREEN = "entrance"

var path = 2
var rules: RrkActionReactionRules = null
var reader: RrkAnimationPlayer = null
var instructions: RrkAnimationPlayer = null
var picture: RrkAnimationPlayer = null
var exit_sprite: RrkAnimationPlayer = null
var lights: Array = []
var state: State = State.INSTRUCTIONS
var locked = true
var leaving = false
var first_visit = false
var handle = TlcSoundPool.NO_HANDLE
var elapsed = 0
var _picture_story = -1

func enter() -> void:
	pool = module.host.use_sound_pool()
	pool.finished.connect(_on_sound_finished)
	rules = RrkActionReactionRules.create(RrkAssets.reaction_stories())
	show_scene(RrkAssets.P2_REACTION_BACKGROUND, RrkAssets.P2_REACTION_BACKGROUND)
	_build_board()
	hotspots.entered.connect(_on_entered)
	hotspots.left.connect(_on_left)
	hotspots.add_rect(EXIT_SPOT, Rect2i(exit_sprite.cel_origin, exit_sprite.cel_regions[0].size))
	hotspots.bind_key(KEY_ESCAPE, EXIT_SPOT)
	_set_locked(true)
	if session().music_enabled():
		module.host.use_music_player().play(RrkAssets.P2_REACTION_MUSIC_SOUND, true)
	first_visit = not session().scene_e_intro_played(path)
	_speak(RrkAssets.P2_REACTION_INTRO_SOUND if first_visit else RrkAssets.P2_REACTION_INTRO_AGAIN_SOUND)

func exit() -> void:
	session().mark_scene_e_intro_played(path)
	session().save()
	if pool != null and pool.finished.is_connected(_on_sound_finished):
		pool.finished.disconnect(_on_sound_finished)
	if hotspots.entered.is_connected(_on_entered):
		hotspots.entered.disconnect(_on_entered)
		hotspots.left.disconnect(_on_left)
	handle = TlcSoundPool.NO_HANDLE
	if pool != null:
		pool.stop_all()
	var music = module.host.music_player
	if music != null:
		music.stop()
	free_players()
	lights.clear()
	reader = null
	instructions = null
	picture = null
	exit_sprite = null

func handle_back() -> void:
	_leave()

func advance_animation(milliseconds: int) -> void:
	super(milliseconds)
	if leaving or reader == null:
		return
	if state == State.INSTRUCTIONS and first_visit:
		elapsed += milliseconds
		var passed = RrkAssets.P2_REACTION_FLASH_MILLISECONDS.filter(func(time): return elapsed >= time).size()
		instructions.show_cel(passed % 2)
	elif state == State.AUTO_WAIT:
		elapsed += milliseconds
		if elapsed >= RrkAssets.P2_REACTION_AUTO_MILLISECONDS:
			_turn_page()

func on_hotspot(spot_name: String) -> void:
	if locked or leaving or reader == null:
		return
	match spot_name:
		EXIT_SPOT:
			_leave()
		PICTURE_SPOT:
			_turn_page()
		SAME_STORY_SPOT:
			if rules.replay_story():
				_show_page(false)
		OTHER_STORY_SPOT:
			if rules.other_story():
				_show_page(false)
		_:
			if rules.choose_ending(ENDING_SPOTS.find(spot_name)):
				_show_page(false)

func _build_board() -> void:
	reader = load_sheet(RrkAssets.P2_REACTION_READER, RrkAssets.P2_REACTION_READER_LAYER)
	reader.set_placed_position(RrkAssets.P2_REACTION_READER_POSITION)
	reader.sequence_finished.connect(_on_reader_finished)
	instructions = load_sheet(RrkAssets.P2_REACTION_SCREEN, RrkAssets.P2_REACTION_SCREEN_LAYER)
	exit_sprite = load_sheet(RrkAssets.P2_REACTION_EXIT, RrkAssets.P2_REACTION_DEFAULT_LAYER)
	_show_exit(0)
	for ii in 2:
		var light = load_sheet(RrkAssets.P2_REACTION_LIGHT, RrkAssets.P2_REACTION_DEFAULT_LAYER)
		var placement: Dictionary = light.sequences.values()[0].placements[ii]
		light.set_placed_position(Vector2i(int(placement.x), int(placement.y)))
		light.show_cel(ii)
		light.visible = false
		lights.append(light)

func _speak(clip: String) -> void:
	handle = play_clip(clip)
	reader.play_sequence(TALK_SEQUENCE)
	if not pool.is_active(handle):
		_finish_clip()

func _show_page(turned: bool) -> void:
	_set_locked(true)
	_clear_spots()
	_show_picture()
	if not turned or rules.cel() < 0:
		_narrate()
		return
	state = State.TURNING
	played_clips.append(RrkAssets.P2_REACTION_PAGE_SOUND)
	handle = pool.play(RrkAssets.P2_REACTION_PAGE_SOUND)
	if not pool.is_active(handle):
		_narrate()

func _narrate() -> void:
	state = State.NARRATING
	_speak(rules.sound())

func _turn_page() -> void:
	if rules.turn_page():
		_show_page(true)

func _show_picture() -> void:
	if _picture_story != rules.story():
		_picture_story = rules.story()
		if picture != null:
			_free_player(picture)
		picture = load_sheet(RrkAssets.P2_REACTION_STORY_SHEETS[_picture_story], RrkAssets.P2_REACTION_PICTURE_LAYER)
		picture.set_placed_position(RrkAssets.P2_REACTION_PICTURE_POSITION)
	picture.visible = rules.cel() >= 0
	if picture.visible:
		picture.show_cel(rules.cel())

func _finish_clip() -> void:
	handle = TlcSoundPool.NO_HANDLE
	if state == State.TURNING:
		_narrate()
		return
	reader.stop()
	_rest_reader()
	if state == State.INSTRUCTIONS:
		_free_player(instructions)
		instructions = null
		for light in lights:
			light.visible = true
		_show_page(false)
		return
	_apply_after()

func _apply_after() -> void:
	var after = rules.after()
	if after == RrkActionReactionRules.After.AUTO:
		state = State.AUTO_WAIT
		elapsed = 0
		return
	state = State.WAITING
	_set_locked(false)
	if after == RrkActionReactionRules.After.CLICK:
		hotspots.add_rect(PICTURE_SPOT, Rect2i(RrkAssets.P2_REACTION_PICTURE_POSITION, picture.cel_regions[rules.cel()].size))
	elif after == RrkActionReactionRules.After.ENDINGS:
		for ii in ENDING_SPOTS.size():
			hotspots.add_rect(ENDING_SPOTS[ii], RrkAssets.P2_REACTION_ENDING_RECTS[ii])
	else:
		hotspots.add_rect(SAME_STORY_SPOT, RrkAssets.P2_REACTION_NEXT_RECTS[0])
		hotspots.add_rect(OTHER_STORY_SPOT, RrkAssets.P2_REACTION_NEXT_RECTS[1])

func _clear_spots() -> void:
	for spot_name in ENDING_SPOTS + [PICTURE_SPOT, SAME_STORY_SPOT, OTHER_STORY_SPOT]:
		hotspots.remove(spot_name)

func _free_player(player: RrkAnimationPlayer) -> void:
	players.erase(player)
	player.get_parent().remove_child(player)
	player.queue_free()

func _rest_reader() -> void:
	reader.show_cel(int(reader.sequences[REST_SEQUENCE].placements[0].frame))

func _show_exit(cel_index: int) -> void:
	var placement: Dictionary = exit_sprite.sequences["DefSeq"].placements[cel_index]
	exit_sprite.set_placed_position(Vector2i(int(placement.x), int(placement.y)))
	exit_sprite.show_cel(cel_index)

func _leave() -> void:
	if locked or leaving or reader == null:
		return
	leaving = true
	_set_locked(true)
	pool.stop_all()
	if not module.return_from_learn():
		module.replace_screen(PATH_SCREEN, path)

func _set_locked(value: bool) -> void:
	locked = value
	hotspots.input_locked = value

func _on_entered(spot_name: String) -> void:
	if spot_name == EXIT_SPOT and exit_sprite != null:
		_show_exit(1)

func _on_left(spot_name: String) -> void:
	if spot_name == EXIT_SPOT and exit_sprite != null:
		_show_exit(0)

func _on_reader_finished(sequence_name: String) -> void:
	if sequence_name == TALK_SEQUENCE and handle != TlcSoundPool.NO_HANDLE and state != State.TURNING:
		reader.play_sequence(TALK_SEQUENCE)

func _on_sound_finished(finished_handle: int, _key: String) -> void:
	if leaving or reader == null or finished_handle != handle:
		return
	_finish_clip()
