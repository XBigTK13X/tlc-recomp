class_name RrfInsidePlace
extends RefCounted

const FIELD_SHEET = "sheet"
const FIELD_LAYER = "layer"
const FIELD_REST_POSE = "rest_pose"
const FIELD_FIRST_VISIT_POSE = "first_visit_pose"

var place = ""
var palette = ""
var background = ""
var table_name = ""
var characters: Dictionary = {}
var rabbit_name = ""
var regions: Array = []
var activities: Array = []
var ambient_entries: Array = []
var clears_beside_on_input = false
var restarts_idle_after_greeting = false

func table(screen: RrfScreen) -> Dictionary:
	return screen.words().table(table_name)
