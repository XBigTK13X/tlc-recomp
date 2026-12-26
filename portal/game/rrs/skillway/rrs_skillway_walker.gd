class_name RrsSkillwayWalker
extends RefCounted

const REFERENCE_EVENT = 1
const SPLASH_PROPS = [RrsAssets.SKILLWAY_PROP_SPLASH, RrsAssets.SKILLWAY_PROP_SPLASH_SECOND]

var tracks: Dictionary = {}
var sam: RrsSam = null
var mover: TlcActor = null
var _screen: RrsScreen = null
var _board: RrsSkillwayBoard = null
var _sheet = 0
var _is_standing = false

static func create(screen: RrsScreen, board: RrsSkillwayBoard) -> RrsSkillwayWalker:
	var walker = RrsSkillwayWalker.new()
	walker._screen = screen
	walker._board = board
	walker._load_tracks()
	walker.sam = RrsSam.create(screen, RrsAssets.SAM_SKILLWAY_HEAD_SHEET)
	walker.sam.hide_figure()
	walker.mover = screen.create_actor(RrsAssets.SKILLWAY_MOVE_SHEET % RrsAssets.SAM_SKILLWAY_WALK, RrsSam.LAYER)
	return walker

func adopt_picture(movement: RrsSkillwayMovement) -> void:
	for prop in movement.props.list:
		if SPLASH_PROPS.has(prop.number):
			prop.corner.y = movement.ground + RrsSkillwayFalls.WATER_PROP_DROP
	_refresh_props(movement)

func refresh(movement: RrsSkillwayMovement) -> void:
	var figure = movement.figure
	if figure.is_standing():
		_show_standing(figure)
	else:
		_show_moving(figure)
	_refresh_props(movement)

func _show_standing(figure: RrsSkillwayFigure) -> void:
	mover.hide_actor()
	if not _is_standing or sam.position != figure.corner or sam.facing_left != figure.faces_left:
		sam.stand_at(figure.corner, figure.faces_left)
		_is_standing = true
	else:
		sam.step()

func _show_moving(figure: RrsSkillwayFigure) -> void:
	if _is_standing:
		sam.hide_figure()
		_is_standing = false
	if _sheet != figure.sheet:
		_sheet = figure.sheet
		mover.load_sheet(_screen.stage.pack.sheet(RrsAssets.SKILLWAY_MOVE_SHEET % _sheet))
	mover.mirrored = figure.faces_left
	mover.show_event(figure.last_event)
	mover.place_corner(figure.bounds().position)

func _refresh_props(movement: RrsSkillwayMovement) -> void:
	for prop in movement.props.list:
		if not RrsAssets.SKILLWAY_DRIVEN_PROPS.has(prop.number) or prop.get("running", false):
			continue
		var actor = _board.composition.row_actor(prop.row)
		if actor == null:
			continue
		var reference: TlcAnimationEvent = actor.current_track()[REFERENCE_EVENT]
		var base = prop.corner - Vector2i(reference.offset_x, reference.offset_y)
		if prop.mirrored:
			base.x = prop.corner.x + actor.sheet.cel_size(reference.code).x + reference.offset_x
		actor.mirrored = prop.mirrored
		actor.set_base_position(base)
		actor.show_event(prop.event)
		if prop.get("resumed", false):
			actor.resume()
			prop.running = true

func _load_tracks() -> void:
	var constants: Dictionary = (RrsAssets as GDScript).get_script_constant_map()
	for constant_name in constants:
		if constant_name.begins_with(RrsAssets.SKILLWAY_MOVE_PREFIX) and constants[constant_name] is int:
			_load_track(constants[constant_name], RrsAssets.SKILLWAY_MOVE_SHEET)
	for composition_key in _board.picture_keys():
		for row in _screen.composition(composition_key).rows:
			var number = int(row.number)
			if RrsAssets.SKILLWAY_DRIVEN_PROPS.has(number) and row.kind == RrsComposition.PLACED_KIND:
				_load_track(number, RrsAssets.SKILLWAY_PROP_SHEET)

func _load_track(number: int, key_format: String) -> void:
	if tracks.has(number):
		return
	var sheet = _screen.stage.pack.sheet(key_format % number)
	if sheet == null:
		push_error("RrsSkillwayWalker: no sheet " + key_format % number)
		return
	var events = []
	for event in sheet.track(0):
		events.append({"cel": event.code, "x": event.offset_x, "y": event.offset_y})
	var sizes = []
	for cel_index in sheet.cel_count:
		sizes.append(sheet.cel_size(cel_index))
	tracks[number] = {"events": events, "sizes": sizes}
