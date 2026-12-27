class_name RrkIntroStages
extends RefCounted

const FIRST_STAGE = 1
const MOVIE_STAGE = 2
const HAND_OFF_STAGE = 8
const FIRST_TOUR_STAGE = 9
const LIST_STAGE = 11
const CAMPSITE_STAGE = 13
const LAST_SKIPPABLE_STAGE = 8
const LIT_ROOM_CEL = 6
const PHONE_PICKUP_CEL = 12
const PHONE_OFF_HOOK_CEL = 6
const PHONE_OFF_HOOK_POSITION = Vector2i(10, 235)
const LIT_ROOM_BACKGROUND = RrkAssets.INTRO_STORY_BACKGROUNDS[1]
const LIT_ROOM_STAGE = 3
const LIT_ROOM_SHEET = RrkAssets.INTRO_MATTIE_CLIPS[0]
const SPEC_LAYERS = [50, 60, 70, 80, 90]
const LIST_REVEAL_PLACEMENT = 3
const LIST_ITEM_PLACEMENTS = [8, 9, 10, 11, 12]

const TOUR_STILLS = [
	[RrkAssets.INTRO_LITTLE_POP, "", Vector2i(299, 417)],
	[RrkAssets.INTRO_SPEAKER, "", Vector2i(3, 14)],
	[RrkAssets.INTRO_JUKEBOX, "", Vector2i(330, 345)],
	[RrkAssets.INTRO_SIGNS[0], "", Vector2i(329, 148)],
	[RrkAssets.INTRO_SIGNS[1], "", Vector2i(56, 182)],
	[RrkAssets.INTRO_SIGNS[2], "", Vector2i(79, 311)],
	[RrkAssets.INTRO_SIGNS[3], "", Vector2i(535, 217)],
	[RrkAssets.INTRO_SIGNS[4], "", Vector2i(185, 153)],
]

const LIST_POSITIONS = [Vector2i(406, 35), Vector2i(38, 55), Vector2i(26, 291), Vector2i(412, 287), Vector2i(213, 153)]
const SPEC_POSITIONS = [Vector2i(458, 132), Vector2i(20, 51), Vector2i(26, 290), Vector2i(586, 381), Vector2i(375, 255)]
const LABEL_POSITIONS = [Vector2i(406, 18), Vector2i(26, 20), Vector2i(26, 250), Vector2i(450, 250), Vector2i(260, 118)]

static func has_stage(stage: int) -> bool:
	return stage >= FIRST_STAGE and stage <= CAMPSITE_STAGE

static func background(stage: int) -> String:
	return RrkAssets.intro_background(stage)

static func is_skippable(stage: int) -> bool:
	return stage <= LAST_SKIPPABLE_STAGE

static func actors(stage: int) -> Array:
	match stage:
		1:
			return [_timed(RrkAssets.INTRO_LOGO, "Logo", Vector2i(0, 0))]
		3:
			return [_timed(RrkAssets.INTRO_MATTIE_CLIPS[0], "Mat01", Vector2i(73, 156)), _timed(RrkAssets.INTRO_PHONE_CLIPS[0], "Phone1", Vector2i(8, 225))]
		4:
			return [_still(RrkAssets.INTRO_PHONE_CLIPS[1], Vector2i(10, 235)), _timed(RrkAssets.INTRO_CHARLIE_CLIPS[1], "Charlie02", Vector2i(416, 101)), _timed(RrkAssets.INTRO_MATTIE_CLIPS[1], "Mat02", Vector2i(92, 114))]
		5:
			return [_timed(RrkAssets.INTRO_MATTIE_CLIPS[2], "Mat", Vector2i(92, 114)), _timed(RrkAssets.INTRO_PHONE_CLIPS[2], "Phone3", Vector2i(10, 235)), _timed(RrkAssets.INTRO_PONY_CLIPS[0], "Pony3", Vector2i(0, 0))]
		6:
			return [_timed(RrkAssets.INTRO_PONY_CLIPS[1], "Pony4", Vector2i(0, 0))]
		7:
			return [_timed(RrkAssets.INTRO_MATTIE_CLIPS[3], "Mat05", Vector2i(0, 0)), _timed(RrkAssets.INTRO_PONY_CLIPS[2], "Pony05", Vector2i(0, 0)), _timed(RrkAssets.INTRO_CHARLIE_CLIPS[0], "Charlie05", Vector2i(0, 0))]
		9:
			return [_timed(RrkAssets.INTRO_MATTIE_CLIPS[4], "Mat06", Vector2i(201, 192)), _timed(RrkAssets.INTRO_CHARLIE_CLIPS[2], "Charlie06", Vector2i(335, 163))]
		10:
			return [_timed(RrkAssets.INTRO_CHARLIE_CLIPS[3], "Charlie07", Vector2i(0, 0)), _timed(RrkAssets.INTRO_MATTIE_CLIPS[5], "Mat07", Vector2i(21, 158))] + _tour_stills()
		11:
			return _list_actors()
		12:
			return [_timed(RrkAssets.INTRO_CHARLIE_CLIPS[4], "Charlie08", Vector2i(22, 134)), _timed(RrkAssets.INTRO_MATTIE_CLIPS[6], "Mat08", Vector2i(244, 123))] + _tour_stills(true)
	return []

static func _timed(sheet_key: String, sequence_name: String, start: Vector2i) -> Dictionary:
	return {"sheet": sheet_key, "sequence": sequence_name, "position": start, "layer": 0, "timed": true}

static func _still(sheet_key: String, start: Vector2i, layer: int = 0) -> Dictionary:
	return {"sheet": sheet_key, "sequence": "", "position": start, "layer": layer, "timed": false}

static func _tour_stills(with_list: bool = false) -> Array:
	var stills: Array = []
	for entry in TOUR_STILLS:
		stills.append(_still(entry[0], entry[2]))
	if with_list:
		stills.append(_still(RrkAssets.INTRO_LIST, Vector2i(2, 103)))
	return stills

static func _list_actors() -> Array:
	var list: Array = []
	for ii in 5:
		list.append(_still(RrkAssets.INTRO_LIST_ENTRIES[ii], LIST_POSITIONS[ii]))
	for ii in 5:
		list.append(_still(RrkAssets.INTRO_SPECS[ii], SPEC_POSITIONS[ii], SPEC_LAYERS[ii]))
	for ii in 5:
		list.append(_still(RrkAssets.INTRO_LABELS[ii], LABEL_POSITIONS[ii]))
	list.append(_timed(RrkAssets.INTRO_DUMMY, "Dummy", Vector2i(0, 0)))
	return list
