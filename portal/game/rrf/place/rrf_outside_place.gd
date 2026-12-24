class_name RrfOutsidePlace
extends RefCounted

const FIELD_KIND = "kind"
const FIELD_SHEET = "sheet"
const FIELD_LAYER = "layer"
const FIELD_REST_POSE = "rest_pose"
const FIELD_STARTS_HIDDEN = "starts_hidden"
const FIELD_REST_PARTS = "rest_parts"
const FIELD_BLINKS_WHILE_SPEAKING = "blinks_while_speaking"
const KIND_CHARACTER = "character"
const KIND_ANIMATION = "animation"
const LOOP_SITE = "outside_loop_"

var place = ""
var screen_name = ""
var inside_screen = ""
var palette = ""
var background = ""
var table_name = ""
var loop_sounds: Array = []
var speakers: Dictionary = {}
var rabbit_name = ""
var song_name = ""
var regions: Array = []
var has_farewell = false
var exit_works_when_locked = false
var press_acts_after_greeting = true
var hides_rabbit_before_inside = false
var inside_by_movie = false
var game_class: GDScript = null

func table(screen: RrfScreen) -> Dictionary:
	return screen.words().table(table_name)

func pick_loop_sound(screen: RrfScreen) -> String:
	if loop_sounds.is_empty():
		return ""
	return str(loop_sounds[screen.pick(LOOP_SITE + place, loop_sounds.size())])
