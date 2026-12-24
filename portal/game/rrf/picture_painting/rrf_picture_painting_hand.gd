class_name RrfPicturePaintingHand
extends RefCounted

var actor: TlcActor = null
var _screen: RrfScreen = null
var _rules: RrfPicturePaintingRules = null
var _canvas: RrfPicturePaintingCanvas = null
var _offset = Vector2i.ZERO

static func create(screen: RrfScreen, rules: RrfPicturePaintingRules, canvas: RrfPicturePaintingCanvas) -> RrfPicturePaintingHand:
	var hand = RrfPicturePaintingHand.new()
	hand._screen = screen
	hand._rules = rules
	hand._canvas = canvas
	return hand

func refresh(point: Vector2i) -> void:
	drop()
	var held = _rules.held()
	if held == RrfPicturePaintingRules.NOTHING:
		_screen.module.cursors.show_cursor()
		return
	var picture = _canvas.stamp_picture() if held == RrfPicturePaintingRules.STAMP else _canvas.tool_picture(held)
	_offset = RrfPicturePaintingRules.hand_offset(held, picture.get_size())
	actor = RrfImageActor.actor(_screen, RrfImageActor.sheet(picture), RrfAssets.PICTURE_PAINTING_HAND_LAYER, corner(point))
	_screen.module.cursors.hide_cursor()

func corner(point: Vector2i) -> Vector2i:
	return point - _offset

func carry_to(point: Vector2i) -> void:
	if actor != null:
		actor.move_to(corner(point))

func set_shown(shown: bool) -> void:
	if actor != null:
		actor.visible = shown

func drop() -> void:
	if actor != null:
		_screen.release_actor(actor)
		actor = null
