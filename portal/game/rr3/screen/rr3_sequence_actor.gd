class_name Rr3SequenceActor
extends TlcActor

static func create(source: TlcAnimationSheet) -> Rr3SequenceActor:
	var actor = Rr3SequenceActor.new()
	actor.load_sheet(Rr3SheetPoses.layered(source))
	actor.keeps_last_frame = true
	return actor

func start(start_track: int = Rr3Assets.SheetTrack.FIRST) -> void:
	play(start_track)
	step()

func rest() -> void:
	if state == ActorState.STOPPED:
		return
	reset()
	picture_serial += 1
	state = ActorState.STOPPED
	_erase_pending = false
	_clear_cels()
	for event in Rr3SheetPoses.last_group(sheet, track_index):
		_place_cel(event)
