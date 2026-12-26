class_name RrsSkillwayBonus
extends RefCounted

const LAYER = 190
const PAUSE_CODE = -4

var flight: RrsSkillwayBonusFlight = null
var actor: TlcActor = null
var _width = 0

static func create(screen: RrsScreen, place: int, sheet_keys: Array) -> RrsSkillwayBonus:
	var bonus = RrsSkillwayBonus.new()
	bonus.actor = screen.create_actor(str(sheet_keys[RrsSkillwayRules.bonus_sheet_index(place)]), LAYER)
	bonus.actor.hide_actor()
	var track = bonus.actor.current_track()
	var pauses: Array[int] = []
	var ending_cels = 0
	for index in track.size():
		if track[index].code == PAUSE_CODE:
			pauses.append(index)
		elif track[index].is_cel():
			bonus._width = maxi(bonus._width, bonus.actor.sheet.cel_size(track[index].code).x)
			if pauses.size() > 1:
				ending_cels += 1
	bonus.flight = RrsSkillwayBonusFlight.new(place, bonus._width, pauses[1] - 1, ending_cels)
	return bonus

func change_picture() -> void:
	flight.change_picture()
	_show()

func catch_piece() -> bool:
	var caught = flight.catch_piece()
	_show()
	return caught

func step() -> Array[String]:
	var sounds = flight.step()
	_show()
	return sounds

func rectangle() -> Rect2i:
	var total = Rect2i()
	for cel in actor.drawn_cels:
		var shown = Rect2i(cel.position, actor.sheet.cel_size(cel.cel))
		total = shown if total.size == Vector2i.ZERO else total.merge(shown)
	return total

func hits(area: Rect2i) -> bool:
	return flight.is_visible() and RrsSkillwayRules.overlaps(area, rectangle())

func _show() -> void:
	if not flight.is_visible():
		actor.hide_actor()
		return
	actor.mirrored = flight.mirrored
	actor.set_base_position(flight.position + Vector2i(_width if flight.mirrored else 0, 0))
	if actor.current_track()[flight.event].is_cel():
		actor.show_event(flight.event)
