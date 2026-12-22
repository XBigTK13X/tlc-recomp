extends RefCounted

const ROUTES = ["closing_opening", "closing_far_fire", "closing_intro", "closing_story", "closing_spike", "closing_certificate", "closing_credits"]
const STEP_LIMIT = 600
const FRAME_MILLISECONDS = 100
const Phase = RrkClosingRules.Phase

static func reach(screen: RrkClosingScreen, pool: TlcSoundPool, route: String) -> bool:
	if route == "closing_opening":
		return screen.rules.phase == Phase.OPENING
	var press = InputEventMouseButton.new()
	press.pressed = true
	press.button_index = MOUSE_BUTTON_LEFT
	screen.on_pointer(press)
	if route == "closing_far_fire":
		return screen.rules.phase == Phase.FAR_FIRE
	if not _advance_until(screen, Phase.CAMPFIRE_INTRO):
		return false
	if route == "closing_intro":
		return true
	if not _advance_until(screen, Phase.FREE):
		return false
	if route == "closing_story":
		screen.on_hotspot("babs")
		return screen.rules.phase == Phase.STORY
	screen.on_hotspot(RrkClosingCamp.SPOT_STOP)
	if route == "closing_spike":
		return screen.rules.phase == Phase.SPIKE
	for ii in RrkAssets.CLOSING_SPIKE_CLIP_INDEXES.size():
		pool.stop(screen.finale.clip_handle)
	if not _advance_until(screen, Phase.CERTIFICATE):
		return false
	if route == "closing_certificate":
		return true
	screen.on_hotspot(RrkClosingFinale.SPOT_DONE)
	return screen.rules.phase == Phase.CREDITS

static func _advance_until(screen: RrkClosingScreen, phase: int) -> bool:
	for ii in STEP_LIMIT:
		if screen.rules.phase == phase:
			return true
		screen.advance_animation(FRAME_MILLISECONDS)
	return screen.rules.phase == phase
