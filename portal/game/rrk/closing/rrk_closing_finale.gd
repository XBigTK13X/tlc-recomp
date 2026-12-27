class_name RrkClosingFinale
extends RefCounted

const LAYER_FIRE = 1
const LAYER_SPIKE = 5
const LAYER_BUTTON = 6
const GO = "Go"
const BURN = "Burn"
const SPOT_PRINT = "print"
const SPOT_DONE = "done"
const PRINT_KIND = "certificate"
const NAME_ROW = 240
const NAME_BOX_WIDTH = 190
const NAME_BOX_LEFT = 220
const TEXT_INK = 255

var screen: RrkCampScreen = null
var rules: RrkClosingRules = null
var camp: RrkClosingCamp = null
var face: RrkTextFace = null
var far_fire: RrkAnimationPlayer = null
var spike: RrkAnimationPlayer = null
var print_button: RrkAnimationPlayer = null
var done_button: RrkAnimationPlayer = null
var print_job: RrkPrintJob = null
var certificate_handle = TlcSoundPool.NO_HANDLE
var clip_handle = TlcSoundPool.NO_HANDLE
var clips_played = 0
var credits_elapsed = 0
var certificate_page: Image = null
var name_label: RrkTextLabel = null
var finished: Callable = Callable()
var protected_handle = TlcSoundPool.NO_HANDLE

func _init(owner_screen: RrkCampScreen, shared_rules: RrkClosingRules, shared_camp: RrkClosingCamp, text_face: RrkTextFace) -> void:
	screen = owner_screen
	rules = shared_rules
	camp = shared_camp
	face = text_face
	print_job = RrkPrintJob.new()

func begin_spike() -> void:
	screen.hotspots.clear()
	camp.stop_talkers()
	_stop_voices()
	camp.hide_everything()
	var backdrop = RrkAssets.CLOSING_INDEXED_BACKGROUNDS[RrkAssets.CLOSING_BACKDROP_SPIKE]
	screen.show_scene(backdrop, backdrop)
	far_fire = screen.load_sheet(RrkAssets.CLOSING_FAR_FIRE, LAYER_FIRE)
	far_fire.sequence_finished.connect(_on_far_fire_finished)
	far_fire.play_sequence(BURN)
	spike = screen.load_sheet(RrkAssets.CLOSING_SPIKE, LAYER_SPIKE)
	spike.visible = false
	spike.sequence_finished.connect(_on_spike_finished)
	clips_played = 0
	_play_next_clip()

func on_sound_finished(handle: int) -> void:
	if handle == clip_handle and rules.phase == RrkClosingRules.Phase.SPIKE:
		_play_next_clip()

func on_hotspot(spot_name: String) -> bool:
	if print_job.is_open():
		return print_job.on_hotspot(spot_name)
	if rules.phase != RrkClosingRules.Phase.CERTIFICATE:
		return false
	if spot_name == SPOT_PRINT:
		begin_print()
		return true
	if spot_name == SPOT_DONE:
		finish_certificate()
		return true
	return false

func begin_print() -> void:
	if print_job.is_open():
		return
	certificate_page = _compose_certificate()
	print_job.open(screen, face, PRINT_KIND, certificate_page)

func close_print() -> bool:
	if not print_job.is_open():
		return false
	print_job.close()
	return true

func finish_certificate() -> void:
	if rules.phase != RrkClosingRules.Phase.CERTIFICATE:
		return
	if certificate_handle != TlcSoundPool.NO_HANDLE:
		screen.pool.stop(certificate_handle)
		certificate_handle = TlcSoundPool.NO_HANDLE
	close_print()
	screen.hotspots.clear()
	for player in [print_button, done_button, spike, far_fire]:
		if player != null:
			player.visible = false
	name_label.visible = false
	rules.begin_credits()
	credits_elapsed = 0
	_show_credit_page()

func advance(milliseconds: int) -> void:
	if rules.phase != RrkClosingRules.Phase.CREDITS:
		return
	credits_elapsed += milliseconds
	while credits_elapsed >= RrkAssets.CLOSING_CREDIT_PAGE_MS and rules.phase == RrkClosingRules.Phase.CREDITS:
		credits_elapsed -= RrkAssets.CLOSING_CREDIT_PAGE_MS
		if rules.advance_credits():
			_show_credit_page()
		elif finished.is_valid():
			finished.call()

func _play_next_clip() -> void:
	if clips_played >= RrkAssets.CLOSING_SPIKE_CLIP_INDEXES.size():
		clip_handle = TlcSoundPool.NO_HANDLE
		spike.visible = true
		spike.play_sequence(GO)
		return
	var index = RrkAssets.CLOSING_SPIKE_CLIP_INDEXES[clips_played]
	clips_played += 1
	clip_handle = screen.play_clip(RrkAssets.closing_sound(index))
	if not screen.pool.is_active(clip_handle):
		_play_next_clip()

func _show_credit_page() -> void:
	var backdrop = RrkAssets.CLOSING_CREDITS_BACKGROUNDS[rules.credit_page()]
	screen.show_scene(backdrop, backdrop)

func _build_certificate() -> void:
	rules.phase = RrkClosingRules.Phase.CERTIFICATE
	spike.visible = false
	far_fire.visible = false
	var backdrop = RrkAssets.CLOSING_INDEXED_BACKGROUNDS[RrkAssets.CLOSING_BACKDROP_CERTIFICATE]
	screen.show_scene(backdrop, backdrop)
	print_button = screen.load_sheet(RrkAssets.CLOSING_PRINT, LAYER_BUTTON)
	done_button = screen.load_sheet(RrkAssets.CLOSING_CERTIFICATE_STOP, LAYER_BUTTON)
	screen.hotspots.clear()
	screen.hotspots.add_rect(SPOT_PRINT, bounds(print_button))
	screen.hotspots.add_rect(SPOT_DONE, bounds(done_button))
	screen.add_button_face(SPOT_PRINT, print_button, 0)
	screen.add_button_face(SPOT_DONE, done_button, 0)
	_show_name(screen.session().active_profile)
	screen.hotspots.input_locked = false
	certificate_handle = screen.play_clip(RrkAssets.closing_sound(RrkAssets.CLOSING_CERT_INDEX))

static func bounds(player: RrkAnimationPlayer) -> Rect2i:
	return Rect2i(Vector2i(player.position) + player.cel_origin, player.cel_regions[player.current_cel].size)

func _compose_certificate() -> Image:
	var backdrop = RrkAssets.CLOSING_INDEXED_BACKGROUNDS[RrkAssets.CLOSING_BACKDROP_CERTIFICATE]
	var page = RrkPrintPage.compose(screen.module.host.pack, face, backdrop, backdrop, RrkAssets.PRINT_PAGE_RECT, [], "", "")
	_stamp_name(page, screen.session().active_profile)
	return page

func _name_left(text: String) -> int:
	return (NAME_BOX_WIDTH - face.measure(text)) / 2 + NAME_BOX_LEFT

func _show_name(profile_name: String) -> void:
	var point = Vector2i(_name_left(profile_name), NAME_ROW + face.ascent())
	name_label = RrkTextLabel.make(face, profile_name, TEXT_INK, point)
	name_label.z_index = screen.layer_base + LAYER_BUTTON
	screen.add_widget(name_label)

func _stamp_name(page: Image, profile_name: String) -> void:
	if profile_name == "":
		return
	var rendered = face.rendered_text(profile_name, TEXT_INK, false)
	var left = _name_left(profile_name)
	var baseline = NAME_ROW + RrkAssets.PRINT_MARGIN + face.ascent()
	var origin = Vector2i(left, baseline) - rendered.anchor
	var pixels = rendered.image.get_data()
	var width = rendered.image.get_width()
	var target = Rect2i(origin, rendered.size()).intersection(Rect2i(Vector2i.ZERO, page.get_size()))
	for row in range(target.position.y, target.end.y):
		for column in range(target.position.x, target.end.x):
			if pixels[((row - origin.y) * width + column - origin.x) * RrkPrintPage.SOURCE_CHANNELS + 1] != 0:
				page.set_pixel(column, row, Color.BLACK)

func _stop_voices() -> void:
	var handles: Array = screen.pool.playing_handles() + screen.pool.queued_handles()
	for handle in handles:
		if handle != protected_handle:
			screen.pool.stop(handle)

func _on_far_fire_finished(_sequence_name: String) -> void:
	if rules.phase == RrkClosingRules.Phase.SPIKE and far_fire.visible:
		far_fire.play_sequence(BURN)

func _on_spike_finished(sequence_name: String) -> void:
	if sequence_name == GO and rules.phase == RrkClosingRules.Phase.SPIKE:
		_build_certificate()
