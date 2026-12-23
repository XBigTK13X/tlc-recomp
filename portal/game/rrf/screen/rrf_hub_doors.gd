class_name RrfHubDoors
extends RefCounted

var actors: Dictionary = {}
var frames: Dictionary = {}

static func create(screen: TlcShellScreen) -> RrfHubDoors:
	var doors = RrfHubDoors.new()
	for place in RrfAssets.HUB_DOORS:
		var door: Array = RrfAssets.HUB_DOORS[place]
		doors.actors[place] = screen.create_actor(door[0], door[1])
		doors.frames[place] = 0
		doors.actors[place].show_frame(0, 0)
	return doors

func step(open_place: String) -> void:
	for place in actors:
		var wanted = mini(frames[place] + 1, RrfAssets.HUB_DOOR_OPEN_FRAME) if place == open_place else maxi(frames[place] - 1, 0)
		if wanted != frames[place]:
			frames[place] = wanted
			actors[place].show_frame(0, wanted)
