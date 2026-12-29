class_name RrfProgressPicture
extends RrfScreen

const DRAWINGS_AFTER = "missing_notes"

var marks: RrfProgressMarks = null
var _previous_palette = ""
var _is_closing = false

func enter() -> void:
	freezes_screens_below = true
	session().raise_paintings()
	_previous_palette = stage.palette_key
	stage.set_palette(RrfAssets.PROGRESS_PICTURE_PALETTE)
	var picture = Sprite2D.new()
	picture.centered = false
	picture.use_parent_material = true
	picture.texture = stage.pack.background_texture(RrfAssets.PROGRESS_PICTURE_BACKGROUND)
	marks = _build_marks()
	picture.add_child(marks.build_node())
	add_widget(picture)
	set_cursor(RrfAssets.CursorNumber.ARROW)

func exit() -> void:
	if _previous_palette != "":
		stage.set_palette(_previous_palette)

func on_tick() -> void:
	pass

func zone_at(_point: Vector2i) -> String:
	return ANYWHERE_ZONE

func on_pointer(event: InputEventMouse) -> bool:
	pointer_position = Vector2i(event.position)
	if RrfMovieInput.skips_with_pointer(event):
		_close()
	return true

func on_key_event(event: InputEventKey) -> bool:
	if not event.echo and RrfMovieInput.skips_with_key(event):
		_close()
	return true

func handle_back() -> void:
	_close()

func _build_marks() -> RrfProgressMarks:
	var table = words().progress_clock()
	var built = RrfProgressMarks.create(stage.pack)
	var drawings: Dictionary = table.picture_drawings
	for row in table.picture_marks:
		built.add(row.activity, str(row.animation), range(session().rounds(row.activity)))
		if row.activity == DRAWINGS_AFTER:
			var frames = session().saved_painting_slots().map(func(slot): return int(drawings.slot_frames[slot]))
			built.add(drawings.activity, str(drawings.animation), frames)
	return built

func _close() -> void:
	if _is_closing:
		return
	_is_closing = true
	var owner_module = module
	owner_module.close_overlay(func(): owner_module.flow.top_screen().picture_closed())
