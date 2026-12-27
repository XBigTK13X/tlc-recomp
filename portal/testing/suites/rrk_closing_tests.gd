extends RefCounted

const ShellTestSupport = preload("res://testing/suites/shell_test_support.gd")
const Phase = RrkClosingRules.Phase

const SAVE_DIRECTORY = "user://test_rrk_closing/"
const PACK_PATH = "res://retail/rrk.tlczip"
const PLAYER_NAME = "Amy"
const CHANGE_TICKS = 3
const FRAME_MILLISECONDS = 100
const FRAME_LIMIT = 700
const SITE_COUNT = 5
const FULL_SITE = 12
const CREDIT_TICKS = 50

class Harness:
	extends ShellTestSupport.ShellHarness

	var module: RrkModule

	func _module() -> TlcShellModule:
		return module

	func step(count: int = 1) -> void:
		for ii in count:
			super(1)
			var current = module.flow.base_screen() as RrkCampScreen
			if current != null:
				current.advance_animation(FRAME_MILLISECONDS)

	func screen() -> RrkClosingScreen:
		return module.flow.base_screen() as RrkClosingScreen

	func press_anywhere() -> void:
		click(Vector2(5, 5))

	func to_free() -> void:
		press_anywhere()
		step_until(func(): return screen().rules.phase == Phase.FREE, FRAME_LIMIT)

	func finish_spike_clips() -> void:
		for ii in RrkAssets.CLOSING_SPIKE_CLIP_INDEXES.size():
			host.sound_pool.stop(screen().finale.clip_handle)

func run(runner: Node) -> void:
	if not FileAccess.file_exists(PACK_PATH):
		print("SKIP: no retail pack at " + PACK_PATH)
		return
	_test_opening(runner)
	_test_second_playthrough(runner)
	_test_far_fire(runner)
	_test_campfire_intro(runner)
	_test_stories(runner)
	_test_song_and_props(runner)
	_test_early_and_natural_end(runner)
	_test_kids_and_charlie(runner)
	_test_spike_and_certificate(runner)
	_test_print(runner)
	_test_credits(runner)
	_test_keys(runner)
	_test_entry(runner)

func _open(runner: Node, story_version: int = 0, complete: bool = true) -> Harness:
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)
	var harness = Harness.new()
	harness.attach(runner, "rrk", ShellTestSupport.SharedPacks.open_path(PACK_PATH), SAVE_DIRECTORY)
	harness.finishes_sounds = false
	harness.module = RrkModule.new()
	harness.start_module()
	var session = harness.module.session
	session.create_profile(PLAYER_NAME)
	session.set_active_profile(PLAYER_NAME)
	if complete:
		for path in range(1, SITE_COUNT + 1):
			for ii in FULL_SITE:
				session.award_supply(path)
			session.award_bonus(path)
	session.record().story_ver = story_version
	harness.module.replace_screen("closing", 0)
	harness.step(CHANGE_TICKS)
	return harness

func _close(harness: Harness) -> void:
	harness.stop()
	ShellTestSupport.clear_directory(SAVE_DIRECTORY)

func _backdrop(index: int) -> String:
	return RrkAssets.CLOSING_INDEXED_BACKGROUNDS[index]

func _free_camp(runner: Node) -> Harness:
	var harness = _open(runner)
	harness.to_free()
	return harness

func _test_opening(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	var stage = harness.module.stage
	var ok = stage.background_key == _backdrop(RrkAssets.CLOSING_BACKDROP_SPOT) and stage.palette_key == stage.background_key
	ok = ok and screen.rules.phase == Phase.OPENING and screen.speaker != null and screen.spotlight.sequence_name == "Blink"
	runner.assert_true(ok, "the opening shows the spotlight backdrop, the loudspeaker, and Mattie blinking")
	var crickets = RrkAssets.closing_sound(RrkAssets.CLOSING_CRICKETS_INDEX)
	var even_clip = RrkAssets.closing_sound(RrkAssets.CLOSING_OPENING_CLIP_EVEN)
	harness.step_until(func(): return screen.played_clips.size() >= 2, 40)
	runner.assert_true(screen.played_clips == [crickets, even_clip], "the crickets start and the even story version asks for the first clip " + str(screen.played_clips))
	runner.assert_true(screen.pool.is_active(screen.crickets_handle) and screen.speaker.sequence_name == "Talk", "the crickets loop and the loudspeaker talks while the clip plays")
	_close(harness)

func _test_second_playthrough(runner: Node) -> void:
	var harness = _open(runner, 1)
	var odd_clip = RrkAssets.closing_sound(RrkAssets.CLOSING_OPENING_CLIP_ODD)
	harness.step_until(func(): return harness.screen().played_clips.size() >= 2, 40)
	runner.assert_true(harness.screen().played_clips.has(odd_clip) and not harness.screen().played_clips.has(RrkAssets.closing_sound(RrkAssets.CLOSING_OPENING_CLIP_EVEN)), "an odd story version asks for the second clip")
	_close(harness)

func _test_far_fire(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	harness.press_anywhere()
	var stage = harness.module.stage
	var ok = screen.rules.phase == Phase.FAR_FIRE and stage.background_key == _backdrop(RrkAssets.CLOSING_BACKDROP_FAR)
	ok = ok and screen.far_fire.sequence_name == "Burn" and screen.speaker == null
	runner.assert_true(ok, "a press during the opening skips to the far-fire shot")
	harness.step_until(func(): return screen.rules.phase == Phase.CAMPFIRE_INTRO, FRAME_LIMIT)
	runner.assert_true(screen.rules.phase == Phase.CAMPFIRE_INTRO and stage.background_key == _backdrop(RrkAssets.CLOSING_BACKDROP_NIGHT), "the far-fire shot ends at the campfire")
	_close(harness)

func _test_campfire_intro(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	harness.press_anywhere()
	harness.step_until(func(): return screen.rules.phase == Phase.CAMPFIRE_INTRO, FRAME_LIMIT)
	var camp = screen.camp
	var ok = camp.charlie_first.visible and camp.charlie_first.sequence_name == "Movie1" and camp.characters.mattie.visible and camp.kids.size() == 4
	runner.assert_true(ok, "the campfire builds every sprite and Charlie's first clip plays")
	harness.step_until(func(): return camp.hops_started > 0, FRAME_LIMIT)
	runner.assert_true(camp.hops_started >= 8 and camp.characters.reader.sequence_name == "StartHop", "the camp hops at the clip's event " + str(camp.hops_started))
	var bear_hops = [0]
	var kid_hops = [0]
	camp.characters.baby_bear.sequence_finished.connect(func(name: String): bear_hops[0] += int(name == "Hop"))
	camp.kids[1].sequence_finished.connect(func(name: String): kid_hops[0] += int(name == "Hop"))
	harness.step_until(func(): return camp.characters.mattie.sequence_name == "Movie2", FRAME_LIMIT)
	runner.assert_true(camp.characters.mattie.sequence_name == "Movie2" and not camp.charlie_first.visible, "Mattie's clip follows Charlie's first")
	harness.step_until(func(): return camp.charlie_second.visible, FRAME_LIMIT)
	runner.assert_true(camp.charlie_second.sequence_name == "Movie3" and screen.rules.phase == Phase.CAMPFIRE_INTRO, "Charlie's second clip follows Mattie's")
	harness.step_until(func(): return screen.rules.phase == Phase.FREE, FRAME_LIMIT)
	ok = screen.rules.phase == Phase.FREE and camp.jumps_started >= 4 and camp.characters.babs.sequence_name == "StartJump"
	ok = ok and screen.hotspots.has_spot(RrkClosingCamp.SPOT_STOP) and not screen.hotspots.input_locked and camp.charlie_idle.visible
	runner.assert_true(ok, "the jump cheer opens free play")
	runner.assert_true(bear_hops[0] == 5 and kid_hops[0] == 1, "Baby Bear hops five times and the talking kid hops too " + str([bear_hops, kid_hops]))
	_close(harness)
	_test_intro_clicks(runner)

func _test_intro_clicks(runner: Node) -> void:
	var harness = _open(runner)
	var screen = harness.screen()
	harness.press_anywhere()
	harness.step_until(func(): return screen.camp.hops_started > 0, FRAME_LIMIT)
	var fire_point = screen.camp.fire.cel_origin + Vector2i(30, 90)
	runner.assert_true(screen.hotspots.spot_at(Vector2(fire_point)) == RrkClosingCamp.SPOT_FIRE, "the fire covers what sits behind it")
	harness.click(Vector2(RrkAssets.NATIVE_SIZE) - Vector2(25, 75))
	harness.step(3)
	runner.assert_true(screen.rules.phase == Phase.SPIKE and not screen.camp.charlie_first.visible, "Stop works while Charlie is still talking")
	_close(harness)

func _story_sound_count(harness: Harness) -> int:
	return harness.host.sound_pool.playing_handles().size() + harness.host.sound_pool.queued_handles().size()

func _test_stories(runner: Node) -> void:
	var harness = _free_camp(runner)
	var screen = harness.screen()
	var stage = harness.module.stage
	var cases = [["babs", RrkAssets.CLOSING_BACKDROP_BABS, 1, 5], ["reader", RrkAssets.CLOSING_BACKDROP_READER, 2, 6], ["pierre", RrkAssets.CLOSING_BACKDROP_PIERRE, 3, 7], ["baby_bear", RrkAssets.CLOSING_BACKDROP_BABY_BEAR, 4, 8]]
	for entry in cases:
		var seen: Array = []
		for attempt in 2:
			var before = _story_sound_count(harness)
			screen.on_hotspot(entry[0])
			harness.step(3)
			var sequence = "Benji" if attempt == 1 and entry[0] == "baby_bear" else "Show"
			var ok = screen.rules.story == entry[2 + attempt] and stage.background_key == _backdrop(entry[1]) and screen.stories.player.sequence_name == sequence
			ok = ok and screen.hotspots.input_locked == false and not screen.hotspots.has_spot(RrkClosingCamp.SPOT_STOP) and _story_sound_count(harness) > before
			seen.append(ok)
			harness.press_anywhere()
			ok = screen.rules.phase == Phase.FREE and stage.background_key == _backdrop(RrkAssets.CLOSING_BACKDROP_NIGHT) and screen.hotspots.has_spot(RrkClosingCamp.SPOT_STOP)
			seen.append(ok)
		runner.assert_true(seen == [true, true, true, true], entry[0] + " plays story one then story two, and a click returns to the campfire " + str(seen))
	_close(harness)

func _test_song_and_props(runner: Node) -> void:
	var harness = _free_camp(runner)
	var screen = harness.screen()
	screen.on_hotspot("mattie")
	harness.step(2)
	var ok = screen.rules.story == 9 and harness.module.stage.background_key == _backdrop(RrkAssets.CLOSING_BACKDROP_MATTIE)
	runner.assert_true(ok, "Mattie plays her song on its own backdrop")
	harness.press_anywhere()
	screen.on_hotspot("mattie")
	runner.assert_true(screen.rules.story == 9, "Mattie's song has no second version")
	harness.press_anywhere()
	screen.on_hotspot("baby_bear")
	harness.step(2)
	var smores: Array = screen.stories.smores
	var hidden = smores.size() == 5 and not smores[0].visible
	screen.stories.player.screen_event.emit(1)
	screen.stories.player.screen_event.emit(5)
	runner.assert_true(hidden and smores[0].visible and smores[4].visible and not smores[2].visible, "the first Baby Bear song shows its five props on the sheet's events")
	harness.press_anywhere()
	runner.assert_true(screen.stories.smores.is_empty(), "the props leave with the song")
	_close(harness)

func _test_early_and_natural_end(runner: Node) -> void:
	var harness = _free_camp(runner)
	var screen = harness.screen()
	var ended = screen.stories.ended_count
	screen.on_hotspot("reader")
	for ii in 6:
		if screen.stories.active:
			screen.stories.player.advance(100000)
	runner.assert_true(not screen.stories.active and screen.rules.phase == Phase.FREE and screen.stories.ended_count == ended + 1, "a story ends by itself when its animation ends")
	runner.assert_true(screen.camp.charlie_idle.visible and harness.module.stage.background_key == _backdrop(RrkAssets.CLOSING_BACKDROP_NIGHT), "the campfire returns without replaying Charlie")
	_close(harness)

func _test_kids_and_charlie(runner: Node) -> void:
	var harness = _free_camp(runner)
	var screen = harness.screen()
	var camp = screen.camp
	screen.on_hotspot("kid_1")
	screen.on_hotspot("kid_4")
	runner.assert_true(camp.kids[0].sequence_name == "Click" and camp.kids[3].sequence_name == "Click", "kids one and four play their click")
	var before = screen.played_clips.size()
	screen.on_hotspot("kid_2")
	var replies: Array = []
	for index in RrkAssets.CLOSING_KID_REPLY_INDEXES:
		replies.append(RrkAssets.closing_sound(index))
	var started = camp.kids[1].sequence_name == "StartTalk"
	harness.step_until(func(): return screen.played_clips.size() > before, 40)
	runner.assert_true(started and screen.played_clips.size() == before + 1 and replies.has(screen.played_clips[before]), "kid two talks and plays one of the four replies")
	runner.assert_true(camp.kids[1].sequence_name == "StartTalk" or camp.kids[1].sequence_name == "Talk", "the kid keeps talking while the clip plays")
	harness.host.sound_pool.stop(camp.talkers[camp.kids[1]].handle)
	harness.step_until(func(): return not camp.talkers[camp.kids[1]].active, 40)
	runner.assert_true(not camp.talkers[camp.kids[1]].active, "the talk ends with the clip")
	screen.on_hotspot("kid_3")
	harness.step_until(func(): return camp.talkers[camp.kids[2]].handle != TlcSoundPool.NO_HANDLE, 40)
	runner.assert_true(camp.kids[2].sequence_name == "Talk", "kid three talks too")
	screen.on_hotspot(RrkClosingCamp.SPOT_CHARLIE)
	runner.assert_true(camp.charlie_idle.sequence_name == "Movie4", "clicking Charlie replays his clip")
	harness.step_until(func(): return camp.characters.reader.sequence_name == "StartJump", 60)
	runner.assert_true(camp.characters.reader.sequence_name == "StartJump", "the camp cheers again after Charlie's clip")
	screen.on_hotspot("kid_4")
	harness.step_until(func(): return camp.star.visible, 60)
	runner.assert_true(camp.star.visible, "a star shoots while kid four points")
	harness.step_until(func(): return not camp.star.visible, 20)
	runner.assert_true(not camp.star.visible, "the star is gone after its flight")
	_close(harness)

func _test_spike_and_certificate(runner: Node) -> void:
	var harness = _free_camp(runner)
	var screen = harness.screen()
	var stage = harness.module.stage
	screen.on_hotspot(RrkClosingCamp.SPOT_STOP)
	var ok = screen.rules.phase == Phase.SPIKE and stage.background_key == _backdrop(RrkAssets.CLOSING_BACKDROP_SPIKE) and not screen.hotspots.has_spot(RrkClosingCamp.SPOT_STOP)
	ok = ok and screen.finale.far_fire.sequence_name == "Burn" and not screen.finale.spike.visible
	runner.assert_true(ok, "Stop shows Spike's backdrop with the fire and hides Spike until his clips end")
	var spike_keys: Array = []
	for index in RrkAssets.CLOSING_SPIKE_CLIP_INDEXES:
		spike_keys.append(RrkAssets.closing_sound(index))
	var played: Array = []
	for ii in spike_keys.size():
		played.append(screen.played_clips[screen.played_clips.size() - 1])
		harness.host.sound_pool.stop(screen.finale.clip_handle)
	runner.assert_true(played == spike_keys, "Spike's five clips play back to back in order")
	runner.assert_true(screen.finale.spike.visible and screen.finale.spike.sequence_name == "Go", "Spike runs after the last clip")
	harness.step_until(func(): return screen.rules.phase == Phase.CERTIFICATE, FRAME_LIMIT)
	var cert_key = RrkAssets.closing_sound(RrkAssets.CLOSING_CERT_INDEX)
	ok = screen.rules.phase == Phase.CERTIFICATE and stage.background_key == _backdrop(RrkAssets.CLOSING_BACKDROP_CERTIFICATE)
	ok = ok and screen.played_clips[screen.played_clips.size() - 1] == cert_key and screen.pool.is_active(screen.finale.certificate_handle)
	ok = ok and screen.hotspots.has_spot(RrkClosingFinale.SPOT_PRINT) and screen.hotspots.has_spot(RrkClosingFinale.SPOT_DONE)
	runner.assert_true(ok, "the certificate shows its backdrop, plays its sound, and offers print and done")
	_close(harness)

func _test_print(runner: Node) -> void:
	var harness = _free_camp(runner)
	var screen = harness.screen()
	screen.on_hotspot(RrkClosingCamp.SPOT_STOP)
	harness.finish_spike_clips()
	harness.step_until(func(): return screen.rules.phase == Phase.CERTIFICATE, FRAME_LIMIT)
	runner.assert_true(screen.finale.name_label.visible and screen.finale.name_label.text == PLAYER_NAME, "the certificate shows the player's name")
	harness.module.session.set_printing_enabled(false)
	screen.on_hotspot(RrkClosingFinale.SPOT_PRINT)
	var page: Image = screen.finale.certificate_page
	var ok = screen.finale.print_job.is_open() and page != null and page.get_size() == RrkPrintPage.page_size(RrkAssets.PRINT_PAGE_RECT)
	var ink = 0
	if page != null:
		for row in range(RrkClosingFinale.NAME_ROW + RrkAssets.PRINT_MARGIN, RrkClosingFinale.NAME_ROW + RrkAssets.PRINT_MARGIN + 24):
			for column in range(RrkClosingFinale.NAME_BOX_LEFT, RrkClosingFinale.NAME_BOX_LEFT + RrkClosingFinale.NAME_BOX_WIDTH):
				if page.get_pixel(column, row) == Color.BLACK:
					ink += 1
	runner.assert_true(ok and ink > 0, "print builds one certificate page with the player's name, also when printing is off")
	harness.press(KEY_ESCAPE)
	runner.assert_true(not screen.finale.print_job.is_open() and screen.rules.phase == Phase.CERTIFICATE, "Escape closes the preview and the certificate stays")
	_close(harness)

func _test_credits(runner: Node) -> void:
	var harness = _free_camp(runner)
	var screen = harness.screen()
	var stage = harness.module.stage
	screen.on_hotspot(RrkClosingCamp.SPOT_STOP)
	harness.finish_spike_clips()
	harness.step_until(func(): return screen.rules.phase == Phase.CERTIFICATE, FRAME_LIMIT)
	var handle = screen.finale.certificate_handle
	screen.on_hotspot(RrkClosingFinale.SPOT_DONE)
	var ok = screen.rules.phase == Phase.CREDITS and not harness.host.sound_pool.is_active(handle) and stage.background_key == RrkAssets.CLOSING_CREDITS_BACKGROUNDS[0]
	runner.assert_true(ok, "Done stops the certificate sound and shows the first credit page")
	var pages: Array = []
	for page in range(1, RrkClosingRules.CREDIT_PAGES):
		harness.step(CREDIT_TICKS - 1)
		pages.append(stage.background_key == RrkAssets.CLOSING_CREDITS_BACKGROUNDS[page - 1])
		harness.step(1)
		pages.append(stage.background_key == RrkAssets.CLOSING_CREDITS_BACKGROUNDS[page])
	runner.assert_true(not pages.has(false) and harness.exit_count == 0, "credit pages change every five seconds, twelve in all")
	harness.step(CREDIT_TICKS)
	runner.assert_true(harness.exit_count == 1 and harness.module.flow.overlays().is_empty(), "the credits end by leaving the game with no quit box")
	_close(harness)

func _test_keys(runner: Node) -> void:
	var harness = _free_camp(runner)
	var screen = harness.screen()
	var control_p = InputEventKey.new()
	control_p.keycode = KEY_P
	control_p.ctrl_pressed = true
	control_p.pressed = true
	harness.module.flow.handle_input(control_p)
	runner.assert_true(harness.module.flow.overlays().is_empty() and screen.rules.phase == Phase.FREE, "Control P does nothing in the closing")
	screen.on_hotspot("babs")
	harness.press(KEY_ESCAPE)
	runner.assert_true(screen.rules.phase == Phase.FREE and not screen.stories.active, "Escape ends a story")
	harness.press(KEY_ESCAPE)
	runner.assert_true(screen.rules.phase == Phase.SPIKE, "Escape in free play acts as Stop")
	harness.press(KEY_ESCAPE)
	harness.module.handle_back()
	runner.assert_true(screen.rules.phase == Phase.SPIKE and harness.exit_count == 0, "back is ignored during Spike")
	harness.finish_spike_clips()
	harness.step_until(func(): return screen.rules.phase == Phase.CERTIFICATE, FRAME_LIMIT)
	harness.module.handle_back()
	runner.assert_true(screen.rules.phase == Phase.CERTIFICATE and harness.exit_count == 0, "back is ignored on the certificate")
	screen.on_hotspot(RrkClosingFinale.SPOT_DONE)
	harness.module.handle_back()
	runner.assert_true(screen.rules.phase == Phase.CREDITS and harness.exit_count == 0, "back is ignored during the credits")
	_close(harness)

func _test_entry(runner: Node) -> void:
	var harness = _open(runner, 1)
	var session = harness.module.session
	runner.assert_true(session.party_due() and session.playthrough_is_second(), "the synthetic session is a completed second playthrough")
	runner.assert_true(harness.base_script().ends_with("rrk_closing_screen.gd"), "the closing route builds the closing screen")
	var before = session.total_collected()
	harness.to_free()
	harness.screen().on_hotspot("babs")
	harness.press_anywhere()
	runner.assert_true(session.total_collected() == before and session.is_complete(), "the party changes no progress")
	_close(harness)
