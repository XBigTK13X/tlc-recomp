class_name RrkButtonFaces
extends RefCounted

const PRESSED_CEL = 1
const HOVER_CEL = 2

var _faces: Dictionary = {}
var _pressed_name = ""
var _hotspots: TlcHotspotLayer = null

func connect_to(layer: TlcHotspotLayer) -> void:
	if _hotspots != null:
		return
	_hotspots = layer
	layer.activated.connect(_on_activated)
	layer.released.connect(_on_released)
	layer.entered.connect(_on_entered)
	layer.left.connect(_on_left)

func add(spot_name: String, player: RrkAnimationPlayer, base_cel: int, hovers: bool = false) -> void:
	_faces[spot_name] = {"player": player, "base": base_cel, "hovers": hovers}
	_show(spot_name, 0)

func set_base(spot_name: String, base_cel: int) -> void:
	_faces[spot_name].base = base_cel
	_show(spot_name, PRESSED_CEL if spot_name == _pressed_name else 0)

func release() -> void:
	var spot_name = _pressed_name
	_pressed_name = ""
	_show(spot_name, 0)

func _on_activated(spot_name: String) -> void:
	release()
	_pressed_name = spot_name
	_show(spot_name, PRESSED_CEL)

func _on_released(_spot_name: String) -> void:
	var spot_name = _pressed_name
	release()
	if _hotspots.hover_name() == spot_name:
		_on_entered(spot_name)

func _on_entered(spot_name: String) -> void:
	if spot_name != _pressed_name and _faces.has(spot_name) and _faces[spot_name].hovers:
		_show(spot_name, HOVER_CEL)

func _on_left(spot_name: String) -> void:
	if spot_name != _pressed_name:
		_show(spot_name, 0)

func _show(spot_name: String, offset: int) -> void:
	if not _faces.has(spot_name) or not is_instance_valid(_faces[spot_name].player):
		return
	_faces[spot_name].player.show_cel(_faces[spot_name].base + offset)
