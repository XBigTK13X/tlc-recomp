class_name TlcScreen
extends Node

var flow: TlcScreenFlow = null
var stage: TlcStage = null
var sequence: TlcSequence = null
var hotspots: TlcHotspotLayer = null
var freezes_screens_below = false
var _actors: Array[TlcActor] = []
var _text_labels: Array[TlcTextLabel] = []

func enter() -> void:
	pass

func exit() -> void:
	pass

func on_tick() -> void:
	pass

func on_hotspot(_spot_name: String) -> void:
	pass

func on_key(_keycode: Key) -> void:
	pass

func sound_channel():
	return stage.sound_channel if stage != null else null

func create_actor(sheet_key: String, layer: int) -> TlcActor:
	var actor = stage.create_actor(sheet_key, layer)
	if actor != null:
		_actors.append(actor)
	return actor

func add_actor(actor: TlcActor, layer: int) -> TlcActor:
	stage.add_actor(actor, layer)
	_actors.append(actor)
	return actor

func actors() -> Array[TlcActor]:
	return _actors

func create_text_label(font_key: String, text: String, ink: int, point: Vector2i, alignment: TlcTextLabel.Alignment = TlcTextLabel.Alignment.LEFT) -> TlcTextLabel:
	var label = stage.create_text_label(font_key, text, ink, point, alignment)
	if label != null:
		_text_labels.append(label)
	return label

func add_text_label(label: TlcTextLabel) -> TlcTextLabel:
	stage.add_text_label(label)
	_text_labels.append(label)
	return label

func set_frozen(frozen: bool) -> void:
	for actor in _actors:
		actor.frozen = frozen

func release_owned_nodes() -> void:
	for actor in _actors:
		stage.remove_actor(actor)
		actor.free()
	_actors.clear()
	for label in _text_labels:
		stage.remove_text_label(label)
		label.free()
	_text_labels.clear()
