class_name RrfPicturePaintingReward
extends RefCounted

var _screen: RrfScreen = null
var _activity = ""
var _rules: RrfPicturePaintingRules = null
var _canvas: RrfPicturePaintingCanvas = null

static func create(screen: RrfScreen, activity: String, rules: RrfPicturePaintingRules, canvas: RrfPicturePaintingCanvas) -> RrfPicturePaintingReward:
	var reward = RrfPicturePaintingReward.new()
	reward._screen = screen
	reward._activity = activity
	reward._rules = rules
	reward._canvas = canvas
	return reward

func settle() -> void:
	_canvas.end_stroke()
	_canvas.stop_fill()
	_canvas.note()

func save_picture() -> void:
	settle()
	if _rules.saves(_canvas.is_empty()):
		_screen.session().set_painting(_rules.slot(), _canvas.serialize())

func count_round() -> bool:
	if not _screen.session().has_active() or not _rules.counts_round():
		return false
	_screen.session().count_round(_activity)
	_rules.note_counted()
	return true

func completion_sounds() -> Array:
	return RrfHourMovie.completion_sounds(_screen.session(), _activity)
