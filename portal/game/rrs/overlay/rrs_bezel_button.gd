class_name RrsBezelButton
extends RefCounted

const PICTURE_EVENT = 1

var actor: TlcActor = null
var _module: RrsModule = null

static func create(module: RrsModule) -> RrsBezelButton:
	var button = RrsBezelButton.new()
	button._module = module
	button.actor = module.stage.create_actor(RrsAssets.BEZEL_BUTTON_SHEET, RrsAssets.BEZEL_BUTTON_LAYER)
	button.actor.place_corner(RrsAssets.BEZEL_BUTTON_POSITION)
	button.actor.show_event(PICTURE_EVENT)
	button.actor.visible = false
	return button

func refresh() -> void:
	actor.visible = _module.bezel_button_shown()

func covers(point: Vector2i) -> bool:
	return _module.bezel_button_shown() and Rect2i(RrsAssets.BEZEL_BUTTON_POSITION, RrsAssets.BEZEL_BUTTON_SIZE).has_point(point)
