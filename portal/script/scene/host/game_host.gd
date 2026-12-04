extends Control

static func init_container() -> Control:
	return Control.new()

var game_id = ""

func configure(arguments: Dictionary) -> void:
	game_id = str(arguments.get("game_id", ""))

func _ready() -> void:
	Portal.Log.info("GameHost opened for game " + game_id)
	var background = ColorRect.new()
	background.color = Color.BLACK
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
