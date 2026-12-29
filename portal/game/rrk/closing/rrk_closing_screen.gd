class_name RrkClosingScreen
extends RrkCampScreen

const TICK_MILLISECONDS = 100
const LAYER_SPOTLIGHT = 1
const LAYER_SPEAKER = 2
const LAYER_FAR_FIRE = 1
const BLINK = "Blink"
const BURN = "Burn"
const TALK_START = "StartTalk"
const TALK_LOOP = "Talk"
const TALK_END = "EndTalk"

var rules: RrkClosingRules = null
var camp: RrkClosingCamp = null
var stories: RrkClosingStories = null
var finale: RrkClosingFinale = null
var talker: RrkCanoeMatchTalker = null
var face: RrkTextFace = null
var speaker: RrkAnimationPlayer = null
var spotlight: RrkAnimationPlayer = null
var far_fire: RrkAnimationPlayer = null
var crickets_handle = TlcSoundPool.NO_HANDLE
var opening_clip = ""
var leaving = false

func enter() -> void:
	pool = module.host.use_sound_pool()
	pool.finished.connect(_on_sound_finished)
	face = RrkTextFace.create(module.host.pack.font_file(RrkAssets.SIGN_IN_FONT), RrkAssets.SIGN_IN_FONT_SIZE)
	rules = RrkClosingRules.new()
	camp = RrkClosingCamp.new(self, rules)
	stories = RrkClosingStories.new(self, rules, camp)
	finale = RrkClosingFinale.new(self, rules, camp, face)
	finale.finished = _leave
	camp.build()
	_start_crickets()
	_begin_opening()

func exit() -> void:
	session().save()
	if finale != null:
		finale.close_print()
	if camp != null:
		camp.stop_talkers()
	if talker != null:
		talker.stop()
	if pool != null:
		if pool.finished.is_connected(_on_sound_finished):
			pool.finished.disconnect(_on_sound_finished)
		pool.stop_all()
	free_players()
	speaker = null
	spotlight = null
	far_fire = null

func handle_back() -> void:
	if leaving:
		return
	match rules.phase:
		RrkClosingRules.Phase.CAMPFIRE_INTRO, RrkClosingRules.Phase.FREE:
			_stop()
		RrkClosingRules.Phase.STORY:
			stories.end_story()

func on_key(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		handle_back()

func on_tick() -> void:
	if leaving or finale == null:
		return
	finale.advance(TICK_MILLISECONDS)

func zone_at(point: Vector2i) -> String:
	if [RrkClosingRules.Phase.OPENING, RrkClosingRules.Phase.STORY].has(rules.phase):
		return ANYWHERE_ZONE
	return super(point)

func on_pointer(event: InputEventMouse) -> bool:
	if leaving or not event is InputEventMouseButton or not event.pressed:
		return false
	if rules.phase == RrkClosingRules.Phase.OPENING:
		_end_opening()
		return true
	if rules.phase == RrkClosingRules.Phase.STORY:
		stories.end_story()
		return true
	return false

func on_hotspot(spot_name: String) -> void:
	if leaving:
		return
	if finale.on_hotspot(spot_name):
		return
	if not [RrkClosingRules.Phase.CAMPFIRE_INTRO, RrkClosingRules.Phase.FREE].has(rules.phase):
		return
	if camp.on_hotspot(spot_name):
		return
	if spot_name == RrkClosingCamp.SPOT_STOP:
		_stop()
	elif RrkClosingCamp.SOUND_CHARACTERS.has(spot_name):
		camp.end_intro()
		stories.begin(rules.character_clicked(spot_name))

func _start_crickets() -> void:
	var key = RrkAssets.closing_sound(RrkAssets.CLOSING_CRICKETS_INDEX)
	played_clips.append(key)
	crickets_handle = pool.play(key, TlcSoundChannel.Category.EFFECT, 0.0, true)
	stories.protected_handle = crickets_handle
	finale.protected_handle = crickets_handle

func _begin_opening() -> void:
	rules.phase = RrkClosingRules.Phase.OPENING
	hotspots.input_locked = true
	var backdrop = RrkAssets.CLOSING_INDEXED_BACKGROUNDS[RrkAssets.CLOSING_BACKDROP_SPOT]
	show_scene(backdrop, backdrop)
	spotlight = load_sheet(RrkAssets.CLOSING_MATTIE[2], LAYER_SPOTLIGHT)
	spotlight.play_sequence(BLINK)
	speaker = load_sheet(RrkAssets.CLOSING_SPEAKER, LAYER_SPEAKER)
	talker = RrkCanoeMatchTalker.new(self, speaker)
	var story_version = int(session().record().get("story_ver", 0))
	var index = RrkAssets.CLOSING_OPENING_CLIP_ODD if RrkClosingRules.opening_clip(story_version) == 1 else RrkAssets.CLOSING_OPENING_CLIP_EVEN
	opening_clip = RrkAssets.closing_sound(index)
	talker.say([opening_clip], _end_opening, TALK_START, TALK_LOOP, TALK_END)

func _end_opening() -> void:
	if rules.phase != RrkClosingRules.Phase.OPENING:
		return
	rules.phase = RrkClosingRules.Phase.FAR_FIRE
	talker.stop()
	free_player(speaker)
	free_player(spotlight)
	speaker = null
	spotlight = null
	var backdrop = RrkAssets.CLOSING_INDEXED_BACKGROUNDS[RrkAssets.CLOSING_BACKDROP_FAR]
	show_scene(backdrop, backdrop)
	far_fire = load_sheet(RrkAssets.CLOSING_FAR_FIRE, LAYER_FAR_FIRE)
	far_fire.sequence_finished.connect(_on_far_fire_finished)
	far_fire.play_sequence(BURN)

func _on_far_fire_finished(_sequence_name: String) -> void:
	if rules.phase != RrkClosingRules.Phase.FAR_FIRE:
		return
	free_player(far_fire)
	far_fire = null
	var backdrop = RrkAssets.CLOSING_INDEXED_BACKGROUNDS[RrkAssets.CLOSING_BACKDROP_NIGHT]
	show_scene(backdrop, backdrop)
	camp.start_intro()

func _stop() -> void:
	camp.end_intro()
	if rules.stop_pressed():
		finale.begin_spike()

func _leave() -> void:
	if leaving:
		return
	leaving = true
	hotspots.input_locked = true
	session().save()
	module.leave_game()

func _on_sound_finished(finished_handle: int, _key: String) -> void:
	if leaving or finale == null:
		return
	if talker != null:
		talker.on_sound_finished(finished_handle)
	camp.on_sound_finished(finished_handle)
	finale.on_sound_finished(finished_handle)
