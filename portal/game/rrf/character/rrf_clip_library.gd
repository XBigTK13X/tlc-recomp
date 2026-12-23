class_name RrfClipLibrary
extends RefCounted

const TRACKS_ENTRY = "data/tracks.json"

var _pack: TlcPack = null
var _track_data: Dictionary = {}

static func from_pack(pack: TlcPack) -> RrfClipLibrary:
	var library = RrfClipLibrary.new()
	library._pack = pack
	var parsed = JSON.parse_string(pack.read_entry(TRACKS_ENTRY).get_string_from_utf8())
	if parsed is Dictionary:
		library._track_data = parsed
	return library

func clip(key: String) -> RrfClip:
	var track = RrfTrack.from_data(_track_data[key]) if _track_data.has(key) else null
	var has_sound = _pack.has_entry(TlcPack.resource_entry(TlcPack.KIND_SOUNDS, key, ".wav"))
	if track == null and not has_sound:
		push_error("RrfClipLibrary: clip " + key + " is not in the pack")
	return RrfClip.create(key if has_sound else "", track)
