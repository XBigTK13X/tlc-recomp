class_name RrfOptionsButton
extends RefCounted

var character: RrfCharacter = null
var pose = RrfAssets.HubOptionsPose.REST
var is_hidden = false

static func create(screen: TlcScreen, character_sheet: RrfCharacterSheet, layer: int) -> RrfOptionsButton:
	var button = RrfOptionsButton.new()
	button.character = RrfCharacter.create(screen, character_sheet, layer)
	button.show_pose(RrfAssets.HubOptionsPose.REST)
	return button

func show_pose(new_pose: RrfAssets.HubOptionsPose) -> void:
	pose = new_pose
	is_hidden = false
	character.rest(new_pose)

func hover(is_over: bool) -> void:
	var wanted = RrfAssets.HubOptionsPose.HOVER if is_over else RrfAssets.HubOptionsPose.REST
	if wanted != pose or is_hidden:
		show_pose(wanted)

func hide() -> void:
	is_hidden = true
	character.hide()
