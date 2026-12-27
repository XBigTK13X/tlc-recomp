class_name Rr3OpeningScreen
extends Rr3Screen

const SKIP_SPOT = "skip"
const EFFECT_PRIORITY = 4

var segment: Rr3Assets.OpeningSegment = Rr3Assets.OpeningSegment.LOGO
var actor: TlcActor = null
var animation_done = false
var prompt: TlcTextLabel = null

func enter() -> void:
	hotspots.add_rect(SKIP_SPOT, FULL_SCREEN)
	match segment:
		Rr3Assets.OpeningSegment.LOGO:
			_enter_logo()
		Rr3Assets.OpeningSegment.SECOND:
			_enter_second()
		Rr3Assets.OpeningSegment.CONTINUE:
			_enter_continue()

func exit() -> void:
	stop_sound()

func asks_on_back() -> bool:
	return not (segment == Rr3Assets.OpeningSegment.LOGO and animation_done)

func on_hotspot(spot_name: String) -> void:
	if spot_name == SKIP_SPOT:
		advance(false)

func on_key(keycode: Key) -> void:
	if segment == Rr3Assets.OpeningSegment.LOGO and animation_done:
		advance(false)
		return
	match keycode:
		KEY_ENTER, KEY_KP_ENTER:
			advance(false)
		KEY_SPACE:
			module.finish_opening(false)
		KEY_ESCAPE:
			if segment == Rr3Assets.OpeningSegment.SECOND:
				module.open_quit_question()
			else:
				module.leave_game()

func advance(dissolve_out: bool) -> void:
	if segment == Rr3Assets.OpeningSegment.CONTINUE:
		module.finish_opening(dissolve_out)
	else:
		module.show_opening(segment + 1, dissolve_out)

func _wait_for_top() -> bool:
	return await sequence.until(is_top_screen)

func _enter_logo() -> void:
	show_scene(Rr3Assets.OPENING_LOGO_PALETTE, Rr3Assets.OPENING_LOGO_BACKGROUND)
	actor = add_actor(_persistent_actor(Rr3Assets.OPENING_LOGO), Rr3Assets.OPENING_ACTOR_LAYER)
	actor.play(Rr3Assets.SheetTrack.FIRST)
	module.host.use_music_player().play(Rr3Assets.OPENING_LOGO_MUSIC)
	start_script(_run_logo)

func _persistent_actor(sheet_key: String) -> TlcActor:
	var source = stage.pack.sheet(sheet_key)
	var flag = source.persistent_cel_flags
	var tracks: Array = []
	for source_track in source.tracks:
		var track: Array[TlcAnimationEvent] = []
		for event in source_track:
			track.append(TlcAnimationEvent.create(event.offset_x, event.offset_y, event.code, event.flags | flag) if event.is_cel() else event)
		tracks.append(track)
	var sheet = TlcAnimationSheet.create(sheet_key, tracks, source.cel_regions, source.atlas_texture)
	sheet.persistent_cel_flags = flag
	sheet.uses_absolute_coordinates = source.uses_absolute_coordinates
	var created = TlcActor.new()
	created.load_sheet(sheet)
	return created

func _run_logo() -> void:
	if not await sequence.until_finished(actor):
		return
	animation_done = true
	var music = module.host.use_music_player()
	if not await sequence.until(music.is_idle):
		return
	if not await _wait_for_top():
		return
	advance(true)

func _enter_second() -> void:
	show_scene(Rr3Assets.OPENING_SECOND_PALETTE, Rr3Assets.OPENING_SECOND_BACKGROUND)
	module.host.use_music_player().play(Rr3Assets.OPENING_SECOND_MUSIC, true)
	start_script(_run_second)

func _run_second() -> void:
	if not await say_line(Rr3Assets.OPENING_SECOND_SOUND):
		return
	if not await _wait_for_top():
		return
	advance(true)

func _enter_continue() -> void:
	show_scene(Rr3Assets.OPENING_CONTINUE_PALETTE, Rr3Assets.OPENING_CONTINUE_BACKGROUND)
	actor = create_actor(Rr3Assets.OPENING_CONTINUE_ANIMATION, Rr3Assets.OPENING_ACTOR_LAYER)
	actor.screen_callback.connect(_on_animation_sound)
	actor.play(Rr3Assets.SheetTrack.FIRST)
	start_script(_run_continue)

func _on_animation_sound(code: int, event: TlcAnimationEvent) -> void:
	if code == Rr3Assets.EVENT_SOUND_STOP:
		stop_sound()
	elif code == Rr3Assets.EVENT_SOUND_START:
		var key = module.bank_sound(Rr3Assets.OPENING_LOGO_BANK, event.offset_x)
		var channel = sound_channel()
		if channel != null and key != "":
			channel.play(key, EFFECT_PRIORITY, TlcSoundChannel.Category.EFFECT)

func _run_continue() -> void:
	if not await sequence.until_finished(actor):
		return
	_show_prompt()
	if not await sequence.wait_ms(Rr3Assets.OPENING_CONTINUE_TIMEOUT_MILLISECONDS):
		return
	if not await _wait_for_top():
		return
	advance(true)

func _show_prompt() -> void:
	var font = stage.pack.font(Rr3Assets.FONT)
	var point = Rr3Assets.OPENING_CONTINUE_TEXT_CENTER - Vector2i(0, font.line_height() / 2)
	var ink = extreme_ink(stage.pack, Rr3Assets.OPENING_CONTINUE_PALETTE, true)
	prompt = create_text_label(Rr3Assets.FONT, ui_string(Rr3Assets.UI_OPENING_CONTINUE), ink, point, TlcTextLabel.Alignment.CENTER)
