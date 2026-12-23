class_name RrfClip
extends RefCounted

var sound_key = ""
var track: RrfTrack = null

static func create(clip_sound_key: String, clip_track: RrfTrack = null) -> RrfClip:
	var clip = RrfClip.new()
	clip.sound_key = clip_sound_key
	clip.track = clip_track
	return clip
