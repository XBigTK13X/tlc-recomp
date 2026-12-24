class_name RrfAssets
extends RefCounted

enum QuestionButtonFrame { REST = 0, PRESSED = 1 }
enum CursorNumber { ARROW = 2, POINTING = 3 }
enum SignInButtonFrame { ERASE = 0, NEW = 2, ENTER = 4, QUIT = 6 }
enum OptionsPageFrame { PREVIOUS = 0, NEXT = 2 }
enum HubOptionsPose { REST = 0, PRESSED = 1, HOVER = 2 }

const NATIVE_SIZE = Vector2i(640, 480)
const MOVIE_EXTENSION = ".ogv"

const TABLE_UI_STRINGS = "ui_strings"
const TABLE_OPENING = "opening"
const TABLE_SIGN_IN = "sign_in"
const TABLE_HUB_VOICES = "hub_voices"
const TABLE_TRAVEL = "travel"
const TABLE_PROGRESS_CLOCK = "progress_clock"
const TABLE_OPTIONS = "options"
const TABLE_TREEHOUSE = "treehouse"
const TABLE_STORE = "store"
const TABLE_WORKSHOP = "workshop"
const TABLE_STUDIO = "studio"
const TABLE_ANIMAL_MAP = "animal_map"
const TABLE_FEELINGS = "feelings"
const TABLE_PICTURE_SPELLING = "picture_spelling"
const TABLE_WEEK_DAYS = "week_days"
const TABLE_MISSING_WORDS = "missing_words"
const TABLE_WORD_BLENDS = "word_blends"
const UI_COPYRIGHT = "copyright"
const UI_REMOVE_NAME_QUESTION = "remove_name_question"
const UI_PLAYER_LIST_FULL = "player_list_full"

const ACTIVITY_SOUNDS = ["5010", "5011"]

const QUESTION_BOX_SHEET = "5018"
const QUESTION_RIGHT_BUTTON_SHEET = "5016"
const QUESTION_LEFT_BUTTON_SHEET = "5017"
const QUESTION_CLICK_SOUND = "5024"
const REMOVE_NAME_BOX_SHEET = "5027"
const ROSTER_FULL_BOX_SHEET = "5028"
const ROSTER_FULL_BUTTON_SHEET = "5029"
const NOTICE_FONT = "5026"
const NOTICE_TEXT = "5030"

const CURSOR_DIRECTORY = "EXE"
const CURSOR_GROUP_BASE = 1998
const CURSOR_NUMBER_FIRST = 2
const CURSOR_NUMBER_LAST = 11

const OPENING_COPYRIGHT_FONT = "101"
const OPENING_COPYRIGHT_RECT = Rect2i(160, 335, 360, 60)
const OPENING_COPYRIGHT_INK = 254
const OPENING_COPYRIGHT_COLOR = Color8(0, 255, 255)
const OPENING_FIRST_WAIT_MILLISECONDS = 1000
const OPENING_COPYRIGHT_MILLISECONDS = 5000
const OPENING_FIELD_COMPANY_LOGO = "company_logo"
const OPENING_FIELD_LOGO = "logo"
const OPENING_FIELD_OPENER = "opener"

const SIGN_IN_PALETTE = "200"
const SIGN_IN_BACKGROUND = "205"
const SIGN_IN_NAME_FONT = "206"
const SIGN_IN_BUTTON_SHEET = "201"
const SIGN_IN_LETTER_SHEET = "202"
const SIGN_IN_NEXT_SHEET = "203"
const SIGN_IN_PREVIOUS_SHEET = "204"
const SIGN_IN_ROW_RECT = Rect2i(97, 54, 397, 23)
const SIGN_IN_ROW_LAYER = 2
const SIGN_IN_TEXT_OFFSET = Vector2i(5, 3)
const SIGN_IN_ROW_INK = 253
const SIGN_IN_HIGHLIGHT_INK = 218
const SIGN_IN_NAME_INK = 200
const SIGN_IN_TYPED_INK = 204
const SIGN_IN_VOICE_COUNT = 4
const SIGN_IN_SOUND_PRIORITY = 10
const SIGN_IN_HOLD_MILLISECONDS = 600
const SIGN_IN_FIELD_WELCOME_SOUNDS = "welcome_sounds"
const SIGN_IN_FIELD_LETTER_SOUNDS = "letter_sounds"
const SIGN_IN_FIELD_NAME_LIMIT = "name_length_limit"
const SIGN_IN_FIELD_PLAYER_LIMIT = "player_limit"
const SIGN_IN_FIELD_VISIBLE_NAMES = "visible_names"

const QUESTION_RIGHT_FIGURE_SHEET = "5021"
const QUESTION_LEFT_FIGURE_SHEET = "5022"
const QUESTION_RIGHT_FIGURE_MILLISECONDS = 125
const QUESTION_LEFT_FIGURE_MILLISECONDS = 166
const QUESTION_FIGURE_FRAMES = 8
const QUESTION_LEFT_REGION = Rect2i(225, 294, 54, 33)
const QUESTION_RIGHT_REGION = Rect2i(350, 294, 54, 33)
const ROSTER_FULL_BUTTON_REGION = Rect2i(292, 315, 52, 32)
const REMOVE_NAME_TEXT_RECT = Rect2i(177, 160, 290, 50)
const ROSTER_FULL_TEXT_RECT = Rect2i(147, 168, 342, 70)
const QUESTION_BOX_LAYER = 300
const QUESTION_BUTTON_LAYER = 301
const QUESTION_FIGURE_LAYER = 302
const QUESTION_TEXT_INK = 254
const QUESTION_CLICK_PRIORITY = 100
const QUESTION_CLOSE_MILLISECONDS = 2000

const HUB_PALETTE = "500"
const HUB_BACKGROUND = "501"
const HUB_MOUSE_SHEET = "507"
const HUB_AMBIENT_SHEETS = ["907", "908", "909"]
const HUB_AMBIENT_LAYERS = [30, 4, 12]
const HUB_STILL_PARTS_SHEET = "502"
const HUB_WORKSHOP_DOOR_SHEET = "503"
const HUB_TREEHOUSE_DOOR_SHEET = "504"
const HUB_STUDIO_DOOR_SHEET = "505"
const HUB_STORE_DOOR_SHEET = "506"
const HUB_OPTIONS_BUTTON_SHEET = "508"
const HUB_DOORS = {
	"workshop": [HUB_WORKSHOP_DOOR_SHEET, 4],
	"treehouse": [HUB_TREEHOUSE_DOOR_SHEET, 4],
	"studio": [HUB_STUDIO_DOOR_SHEET, 11],
	"store": [HUB_STORE_DOOR_SHEET, 11],
}
const HUB_DOOR_OPEN_FRAME = 8
const HUB_STILL_PARTS_LAYER = 10
const HUB_OPTIONS_BUTTON_LAYER = 0
const HUB_MOUSE_LAYER = 5
const HUB_MOUSE_FRONT_LAYER = 15
const HUB_REGIONS = [
	{"spot": "options", "target": "options", "rect": Rect2i(483, 192, 38, 39), "cursor": 3},
	{"spot": "mouse", "target": "mouse", "rect": Rect2i(287, 187, 57, 193), "cursor": 3},
	{"spot": "clock", "target": "progress_clock", "rect": Rect2i(229, 43, 183, 229), "cursor": 4},
	{"spot": "studio_part", "target": "studio", "rect": Rect2i(55, 268, 63, 100), "cursor": 9},
	{"spot": "workshop_part", "target": "workshop", "rect": Rect2i(37, 108, 63, 133), "cursor": 11},
	{"spot": "store_part", "target": "store", "rect": Rect2i(529, 277, 63, 99), "cursor": 7},
	{"spot": "treehouse_part", "target": "treehouse", "rect": Rect2i(536, 113, 63, 128), "cursor": 5},
	{"spot": "studio", "target": "studio", "rect": Rect2i(0, 368, 248, 111), "cursor": 9},
	{"spot": "workshop", "target": "workshop", "rect": Rect2i(0, 241, 237, 126), "cursor": 11},
	{"spot": "store", "target": "store", "rect": Rect2i(345, 376, 294, 103), "cursor": 7},
	{"spot": "treehouse", "target": "treehouse", "rect": Rect2i(410, 241, 229, 122), "cursor": 5},
	{"spot": "background", "target": "", "rect": Rect2i(0, 0, 640, 480), "cursor": 2},
]
const HUB_PLACE_SCREENS = {
	"treehouse": ["treehouse", "missing_words", "word_blends", "picture_spelling"],
	"store": ["store", "word_problems", "coin_counter", "week_days"],
	"workshop": ["workshop", "animal_riddles", "board_measure", "animal_map"],
	"studio": ["studio", "missing_notes", "picture_painting", "feelings"],
}
const HUB_DOOR_FRAME_MILLISECONDS = 50
const HUB_OPTIONS_PRESS_MILLISECONDS = 125
const HUB_VOICE_COUNT = 4
const HUB_LOOP_PRIORITY = 6
const HUB_MUSIC_PRIORITY = 5

const TRAVEL_PAINTING_PALETTE = "4100"
const TRAVEL_MUSIC_PRIORITY = HUB_MUSIC_PRIORITY
const TRAVEL_FIELD_PLACES = "places"
const TRAVEL_FIELD_INSIDE_TRIP = "inside_trip"
const PLACE_OUTSIDE_SCREENS = {"treehouse": "picture_spelling", "store": "week_days", "workshop": "animal_map", "studio": "feelings"}

const AMBIENT_POINTER_NONE = "none"
const AMBIENT_POINTER_FIRST_CEL = "first_cel"
const INSIDE_HOST_LAYER = 5
const INSIDE_RABBIT_LAYER = 20

const TREEHOUSE_PALETTE = "1900"
const TREEHOUSE_BACKGROUND = "1901"
const TREEHOUSE_RABBIT_SHEET = "1902"
const TREEHOUSE_OWL_SHEET = "1903"
const TREEHOUSE_ACTIVITIES = ["missing_words", "word_blends"]
const TREEHOUSE_REGIONS = [
	{"spot": "rabbit", "target": "rabbit", "rect": Rect2i(236, 148, 64, 256), "cursor": 3},
	{"spot": "owl", "target": "owl", "rect": Rect2i(382, 195, 78, 180), "cursor": 3},
	{"spot": "second", "target": "word_blends", "rect": Rect2i(0, 0, 150, 479), "cursor": 10},
	{"spot": "first", "target": "missing_words", "rect": Rect2i(380, 120, 259, 359), "cursor": 6},
	{"spot": "exit", "target": "exit", "rect": Rect2i(153, 106, 98, 303), "cursor": 9},
	{"spot": "background", "target": "", "rect": Rect2i(0, 0, 640, 480), "cursor": 2},
]
const TREEHOUSE_AMBIENT = [
	{"layer": 0, "steps": [
		{"sheet": "919", "pointer": AMBIENT_POINTER_NONE, "shown": false, "runs": false},
	]},
	{"layer": 0, "steps": [
		{"sheet": "912", "pointer": AMBIENT_POINTER_FIRST_CEL, "shown": true, "runs": false},
		{"sheet": "913", "pointer": AMBIENT_POINTER_FIRST_CEL, "shown": true, "runs": false},
		{"sheet": "914", "pointer": AMBIENT_POINTER_FIRST_CEL, "shown": true, "runs": false},
	]},
	{"layer": 0, "steps": [
		{"sheet": "911", "pointer": AMBIENT_POINTER_FIRST_CEL, "shown": false, "runs": false},
		{"sheet": "911", "pointer": AMBIENT_POINTER_FIRST_CEL, "shown": true, "runs": false},
	]},
	{"layer": 0, "steps": [
		{"sheet": "915", "pointer": AMBIENT_POINTER_FIRST_CEL, "shown": false, "runs": false},
	]},
	{"layer": 0, "steps": [
		{"sheet": "916", "pointer": AMBIENT_POINTER_NONE, "shown": false, "runs": false},
		{"sheet": "917", "pointer": AMBIENT_POINTER_NONE, "shown": false, "runs": false},
		{"sheet": "918", "pointer": AMBIENT_POINTER_NONE, "shown": false, "runs": false},
	]},
	{"layer": 0, "steps": [
		{"sheet": "1904", "pointer": AMBIENT_POINTER_FIRST_CEL, "shown": true, "runs": true},
		{"sheet": "1905", "pointer": AMBIENT_POINTER_FIRST_CEL, "shown": true, "runs": false},
	]},
]

const STORE_PALETTE = "2900"
const STORE_BACKGROUND = "2901"
const STORE_CUB_SHEET = "2903"
const STORE_PAPA_BEAR_SHEET = "2904"
const STORE_RABBIT_SHEET = "2905"
const STORE_CUB_LAYER = 10
const STORE_ACTIVITIES = ["word_problems", "coin_counter"]
const STORE_REGIONS = [
	{"spot": "rabbit", "target": "rabbit", "rect": Rect2i(117, 98, 63, 263), "cursor": 3},
	{"spot": "papa_bear", "target": "papa_bear", "rect": Rect2i(330, 60, 95, 256), "cursor": 3},
	{"spot": "cub", "target": "cub", "rect": Rect2i(434, 81, 67, 124), "cursor": 3},
	{"spot": "second", "target": "coin_counter", "rect": Rect2i(110, 0, 250, 290), "cursor": 4},
	{"spot": "first", "target": "word_problems", "rect": Rect2i(400, 0, 239, 479), "cursor": 6},
	{"spot": "exit", "target": "exit", "rect": Rect2i(0, 135, 100, 256), "cursor": 10},
	{"spot": "background", "target": "", "rect": Rect2i(0, 0, 640, 480), "cursor": 2},
]
const STORE_AMBIENT = [
	{"layer": 18, "steps": [
		{"sheet": "920", "pointer": AMBIENT_POINTER_FIRST_CEL, "shown": true, "runs": false},
	]},
	{"layer": 0, "steps": [
		{"sheet": "921", "pointer": AMBIENT_POINTER_NONE, "shown": false, "runs": false},
		{"sheet": "922", "pointer": AMBIENT_POINTER_NONE, "shown": false, "runs": false},
	]},
	{"layer": 0, "steps": [
		{"sheet": "923", "pointer": AMBIENT_POINTER_FIRST_CEL, "shown": true, "runs": false},
		{"sheet": "924", "pointer": AMBIENT_POINTER_FIRST_CEL, "shown": true, "runs": false},
		{"sheet": "925", "pointer": AMBIENT_POINTER_FIRST_CEL, "shown": true, "runs": false},
	]},
	{"layer": 0, "steps": [
		{"sheet": "926", "pointer": AMBIENT_POINTER_NONE, "shown": false, "runs": false},
		{"sheet": "927", "pointer": AMBIENT_POINTER_NONE, "shown": false, "runs": false},
		{"sheet": "928", "pointer": AMBIENT_POINTER_NONE, "shown": false, "runs": false},
	]},
	{"layer": 25, "steps": [
		{"sheet": "929", "pointer": AMBIENT_POINTER_NONE, "shown": false, "runs": false},
		{"sheet": "930", "pointer": AMBIENT_POINTER_NONE, "shown": false, "runs": false},
		{"sheet": "931", "pointer": AMBIENT_POINTER_NONE, "shown": false, "runs": false},
		{"sheet": "932", "pointer": AMBIENT_POINTER_NONE, "shown": false, "runs": false},
	]},
]

const STUDIO_PALETTE = "4900"
const STUDIO_BACKGROUND = "4901"
const STUDIO_PIERRE_SHEET = "4902"
const STUDIO_RABBIT_SHEET = "4903"
const STUDIO_ACTIVITIES = ["missing_notes", "picture_painting"]
const STUDIO_REGIONS = [
	{"spot": "rabbit", "target": "rabbit", "rect": Rect2i(446, 100, 60, 260), "cursor": 3},
	{"spot": "pierre", "target": "pierre", "rect": Rect2i(176, 119, 93, 163), "cursor": 3},
	{"spot": "second", "target": "picture_painting", "rect": Rect2i(200, 0, 315, 285), "cursor": 4},
	{"spot": "first", "target": "missing_notes", "rect": Rect2i(0, 95, 200, 384), "cursor": 10},
	{"spot": "exit", "target": "exit", "rect": Rect2i(300, 380, 339, 99), "cursor": 7},
	{"spot": "background", "target": "", "rect": Rect2i(0, 0, 640, 480), "cursor": 2},
]
const STUDIO_AMBIENT = [
	{"layer": 11, "steps": [
		{"sheet": "933", "pointer": AMBIENT_POINTER_FIRST_CEL, "shown": true, "runs": false},
		{"sheet": "934", "pointer": AMBIENT_POINTER_FIRST_CEL, "shown": true, "runs": false},
	]},
	{"layer": 0, "steps": [
		{"sheet": "935", "pointer": AMBIENT_POINTER_FIRST_CEL, "shown": true, "runs": false},
		{"sheet": "937", "pointer": AMBIENT_POINTER_FIRST_CEL, "shown": true, "runs": false},
		{"sheet": "936", "pointer": AMBIENT_POINTER_FIRST_CEL, "shown": true, "runs": false},
		{"sheet": "937", "pointer": AMBIENT_POINTER_FIRST_CEL, "shown": true, "runs": false},
	]},
	{"layer": 0, "steps": [
		{"sheet": "940", "pointer": AMBIENT_POINTER_NONE, "shown": false, "runs": false},
	]},
	{"layer": 12, "steps": [
		{"sheet": "938", "pointer": AMBIENT_POINTER_NONE, "shown": false, "runs": false},
		{"sheet": "939", "pointer": AMBIENT_POINTER_NONE, "shown": false, "runs": false},
		{"sheet": "941", "pointer": AMBIENT_POINTER_NONE, "shown": false, "runs": false},
	]},
]

const WORKSHOP_PALETTE = "3900"
const WORKSHOP_BACKGROUND = "3901"
const WORKSHOP_BABS_SHEET = "3902"
const WORKSHOP_RABBIT_SHEET = "3903"
const WORKSHOP_ACTIVITIES = ["animal_riddles", "board_measure"]
const WORKSHOP_REGIONS = [
	{"spot": "rabbit", "target": "rabbit", "rect": Rect2i(440, 100, 70, 255), "cursor": 3},
	{"spot": "babs", "target": "babs", "rect": Rect2i(115, 88, 118, 163), "cursor": 3},
	{"spot": "second", "target": "board_measure", "rect": Rect2i(0, 255, 290, 224), "cursor": 10},
	{"spot": "first", "target": "animal_riddles", "rect": Rect2i(118, 0, 391, 230), "cursor": 4},
	{"spot": "exit", "target": "exit", "rect": Rect2i(541, 183, 89, 225), "cursor": 6},
	{"spot": "background", "target": "", "rect": Rect2i(0, 0, 640, 480), "cursor": 2},
]
const WORKSHOP_AMBIENT_AREA = Rect2i(540, 0, 99, 180)
const WORKSHOP_AMBIENT = [
	{"layer": 30, "steps": [
		{"sheet": "900", "pointer": AMBIENT_POINTER_NONE, "shown": true, "runs": false},
	]},
	{"layer": 0, "steps": [
		{"sheet": "901", "pointer": AMBIENT_POINTER_NONE, "shown": true, "runs": false},
	]},
	{"layer": 0, "steps": [
		{"sheet": "906", "pointer": WORKSHOP_AMBIENT_AREA, "shown": true, "runs": true},
		{"sheet": "902", "pointer": WORKSHOP_AMBIENT_AREA, "shown": false, "runs": false},
	]},
	{"layer": 1, "steps": [
		{"sheet": "904", "pointer": AMBIENT_POINTER_NONE, "shown": false, "runs": false},
	]},
	{"layer": 0, "steps": [
		{"sheet": "905", "pointer": AMBIENT_POINTER_NONE, "shown": false, "runs": false},
	]},
]

const OUTSIDE_EFFECT_PRIORITY = 5
const OUTSIDE_VOICE_LAYER = 5

const ANIMAL_MAP_PALETTE = "3000"
const ANIMAL_MAP_BACKGROUND = "3001"
const ANIMAL_MAP_CROOK_SHEET = "3002"
const ANIMAL_MAP_SET_SHEETS = ["3003", "3004", "3005", "3006", "3007", "3008", "3009", "3010", "3011", "3012"]
const ANIMAL_MAP_PAINTING_SHEETS = ["3013", "3014", "3015", "3016", "3017"]
const ANIMAL_MAP_SINGER_SHEET = "3018"
const ANIMAL_MAP_RABBIT_SHEET = "3019"
const ANIMAL_MAP_BABS_SHEET = "3020"
const ANIMAL_MAP_EXIT_CURSOR = 6
const ANIMAL_MAP_REGIONS = [
	{"spot": "birds", "target": "singer", "rect": Rect2i(440, 30, 90, 60), "cursor": CursorNumber.POINTING},
	{"spot": "rabbit", "target": "rabbit", "rect": Rect2i(491, 212, 100, 256), "cursor": CursorNumber.POINTING},
	{"spot": "babs", "target": "babs", "rect": Rect2i(3, 289, 104, 185), "cursor": CursorNumber.POINTING},
	{"spot": "exit", "target": "exit", "rect": Rect2i(540, 150, 99, 329), "cursor": ANIMAL_MAP_EXIT_CURSOR},
	{"spot": "background", "target": "game", "rect": Rect2i(0, 0, 640, 480), "cursor": CursorNumber.ARROW},
]
const ANIMAL_MAP_SINGER_LAYER = 0
const ANIMAL_MAP_PAINTING_LAYER = 1
const ANIMAL_MAP_ANIMAL_LAYER = 4
const ANIMAL_MAP_BABS_LAYER = 20
const ANIMAL_MAP_RABBIT_LAYER = 20
const ANIMAL_MAP_SINGER_REST_PARTS = {0: 2}
const ANIMAL_MAP_BABS_REST_PARTS = {3: 5, 5: RrfCharacterSheet.HIDDEN_FRAME, 6: RrfCharacterSheet.HIDDEN_FRAME}

const WEEK_DAYS_PALETTE = "2000"
const WEEK_DAYS_BACKGROUND = "2001"
const WEEK_DAYS_RING_SHEET = "2003"
const WEEK_DAYS_BUBBLE_SHEET = "2006"
const WEEK_DAYS_RESTING_SHEETS = ["2008", "2009", "2010", "2011", "2012", "2013", "2014"]
const WEEK_DAYS_SWIMMING_SHEETS = ["2015", "2016", "2017", "2018", "2019", "2020", "2021"]
const WEEK_DAYS_DIVING_SHEETS = ["2022", "2023", "2024", "2025", "2026", "2027", "2028"]
const WEEK_DAYS_RISING_SHEETS = ["2029", "2030", "2031", "2032", "2033", "2034", "2035"]
const WEEK_DAYS_SINGER_SHEET = "2036"
const WEEK_DAYS_TURTLE_SHEET = "2037"
const WEEK_DAYS_RABBIT_SHEET = "2038"
const WEEK_DAYS_LOOP_SOUND = "14552"
const WEEK_DAYS_EXIT_CURSOR = 10
const WEEK_DAYS_REGIONS = [
	{"spot": "turtle", "target": "turtle", "rect": Rect2i(550, 145, 71, 109), "cursor": 3},
	{"spot": "rabbit", "target": "rabbit", "rect": Rect2i(17, 155, 40, 205), "cursor": 3},
	{"spot": "birds", "target": "singer", "rect": Rect2i(457, 15, 128, 84), "cursor": 3},
	{"spot": "exit", "target": "exit", "rect": Rect2i(0, 170, 100, 309), "cursor": WEEK_DAYS_EXIT_CURSOR},
	{"spot": "background", "target": "game", "rect": Rect2i(0, 0, 640, 480), "cursor": 2},
]
const WEEK_DAYS_RING_LAYER = 5
const WEEK_DAYS_BUBBLE_LAYER = 7
const WEEK_DAYS_DAY_LAYER = 8
const WEEK_DAYS_SINGER_LAYER = 9
const WEEK_DAYS_TURTLE_LAYER = 10
const WEEK_DAYS_RABBIT_LAYER = 19
const WEEK_DAYS_SINGER_REST_PARTS = {0: 2}
const WEEK_DAYS_WATER_MILLISECONDS = 125

const PICTURE_SPELLING_PALETTE = "1000"
const PICTURE_SPELLING_BACKGROUND = "1001"
const PICTURE_SPELLING_WAY_IN_SHEET = "1002"
const PICTURE_SPELLING_TALKER_SHEET = "1003"
const PICTURE_SPELLING_WORD_SHEET = "1004"
const PICTURE_SPELLING_EFFECT_SHEET = "1005"
const PICTURE_SPELLING_PLATE_SHEETS = ["1006", "1007", "1008"]
const PICTURE_SPELLING_SINGER_SHEET = "1009"
const PICTURE_SPELLING_RABBIT_SHEET = "1010"
const PICTURE_SPELLING_FONT = "1020"
const PICTURE_SPELLING_REGIONS = [
	{"spot": "word_picture", "target": "game", "rect": Rect2i(242, 57, 152, 162), "cursor": 2},
	{"spot": "singer", "target": "singer", "rect": Rect2i(510, 25, 80, 70), "cursor": 3},
	{"spot": "letter_3", "target": "game", "rect": Rect2i(291, 331, 60, 41), "cursor": 3},
	{"spot": "letter_2", "target": "game", "rect": Rect2i(291, 290, 60, 41), "cursor": 3},
	{"spot": "letter_1", "target": "game", "rect": Rect2i(291, 249, 60, 41), "cursor": 3},
	{"spot": "rabbit", "target": "rabbit", "rect": Rect2i(35, 211, 82, 268), "cursor": 3},
	{"spot": "talker", "target": "talker", "rect": Rect2i(508, 266, 72, 130), "cursor": 3},
	{"spot": "exit", "target": "exit", "rect": Rect2i(0, 430, 640, 50), "cursor": 8},
	{"spot": "background", "target": "", "rect": Rect2i(0, 0, 640, 480), "cursor": 2},
]
const PICTURE_SPELLING_WAY_IN_LAYER = 1
const PICTURE_SPELLING_BOARD_LAYER = 4
const PICTURE_SPELLING_TEXT_LAYER = 5
const PICTURE_SPELLING_SINGER_LAYER = 5
const PICTURE_SPELLING_EFFECT_LAYER = 7
const PICTURE_SPELLING_RABBIT_LAYER = 10
const PICTURE_SPELLING_QUESTION_INK = 253
const PICTURE_SPELLING_LETTER_INK = 254
const PICTURE_SPELLING_WRONG_INK = 148
const PICTURE_SPELLING_RIGHT_INK = 28
const PICTURE_SPELLING_WORD_CENTER = 320
const PICTURE_SPELLING_WORD_TOP = 174
const WORD_PICTURE_MARGIN = Vector2i(14, 4)

const MISSING_WORDS_PALETTE = "1500"
const MISSING_WORDS_BACKGROUND = "1501"
const MISSING_WORDS_PAGE_SHEET = "1502"
const MISSING_WORDS_PAGE_TURN_SHEET = "1503"
const MISSING_WORDS_PICTURE_SHEET = "1506"
const MISSING_WORDS_OWL_SHEET = "1507"
const MISSING_WORDS_FONT = "1520"
const MISSING_WORDS_REGIONS = [
	{"spot": "progress", "rect": Rect2i(7, 97, 73, 76), "cursor": 3},
	{"spot": "owl", "rect": Rect2i(483, 227, 156, 252), "cursor": 3},
	{"spot": "page", "rect": Rect2i(220, 102, 234, 210), "cursor": 2},
	{"spot": "list", "rect": Rect2i(55, 220, 92, 128), "cursor": 2},
	{"spot": "exit", "rect": Rect2i(0, 430, 640, 50), "cursor": 8},
	{"spot": "background", "rect": Rect2i(0, 0, 640, 480), "cursor": 2},
]
const MISSING_WORDS_TEXT_RECT = Rect2i(220, 102, 234, 210)
const MISSING_WORDS_LIST_ORIGIN = Vector2i(55, 220)
const MISSING_WORDS_LIST_PITCH = 16
const MISSING_WORDS_BLANK_LENGTH = 8
const MISSING_WORDS_TEXT_INK = 254
const MISSING_WORDS_HIGHLIGHT_INK = 131
const MISSING_WORDS_PAGE_LAYER = 1
const MISSING_WORDS_BLANK_LAYER = 2
const MISSING_WORDS_LIST_LAYER = 3
const MISSING_WORDS_PAGE_TURN_LAYER = 4
const MISSING_WORDS_OWL_LAYER = 5
const MISSING_WORDS_CARRIED_LAYER = 30
const MISSING_WORDS_PAGES_PER_STORY = 4
const MISSING_WORDS_TOUCH_DRAG_DISTANCE = 24
const MISSING_WORDS_TOUCH_BLANK_MARGIN = 6
const WORD_BLENDS_PALETTE = "1100"
const WORD_BLENDS_BACKGROUND = "1101"
const WORD_BLENDS_BAR_SHEET = "1102"
const WORD_BLENDS_PLACE_SHEETS = ["1103", "1104", "1105"]
const WORD_BLENDS_LETTER_SHEET = "1106"
const WORD_BLENDS_BLEND_LETTER_SHEET = "1107"
const WORD_BLENDS_OWL_SHEET = "1113"
const WORD_BLENDS_HELPER_SHEET = "1114"
const WORD_BLENDS_REGIONS = [
	{"spot": "progress", "rect": Rect2i(10, 7, 74, 97), "cursor": CursorNumber.POINTING},
	{"spot": "owl", "rect": Rect2i(450, 190, 180, 240), "cursor": CursorNumber.POINTING},
	{"spot": "helper", "rect": Rect2i(160, 20, 220, 285), "cursor": CursorNumber.POINTING},
	{"spot": "place_2", "rect": Rect2i(319, 324, 104, 104), "cursor": CursorNumber.POINTING},
	{"spot": "place_1", "rect": Rect2i(207, 325, 104, 104), "cursor": CursorNumber.POINTING},
	{"spot": "place_0", "rect": Rect2i(92, 324, 104, 104), "cursor": CursorNumber.POINTING},
	{"spot": "exit", "rect": Rect2i(0, 430, 640, 50), "cursor": CLOCK_EXIT_CURSOR},
	{"spot": "background", "rect": Rect2i(0, 0, 640, 480), "cursor": CursorNumber.ARROW},
]
const WORD_BLENDS_LETTERS_LEFT = 400
const WORD_BLENDS_LETTER_GAP = 1
const WORD_BLENDS_LETTER_LAYER = 0
const WORD_BLENDS_OWL_LAYER = 4
const WORD_BLENDS_BAR_LAYER = 9
const WORD_BLENDS_HELPER_LAYER = 10
const WORD_BLENDS_PLACE_LAYER = 21
const WORD_BLENDS_REWARD_LAYER = 21
const WORD_BLENDS_FIGURE_LAYER = 22
const WORD_BLENDS_SLIDE_STEP = 16
const WORD_BLENDS_SLIDE_STEPS = 12
const WORD_BLENDS_WORDS_PER_ROUND = 4
const WORD_BLENDS_HELD_POSE = 3

const PROGRESS_CLOCK_FIELD_HOUR_MOVIES = "hour_movies"
const CLOCK_PALETTE = "300"
const CLOCK_BACKGROUND = "301"
const CLOCK_SPEAKER_SHEET = "309"
const CLOCK_SPEAKER_REST_TRACK = "310"
const CLOCK_SPEAKER_LAYER = 5
const CLOCK_PICTURE_BUTTON_RECT = Rect2i(432, 398, 92, 81)
const CLOCK_SPEAKER_RECT = Rect2i(490, 300, 149, 179)
const CLOCK_EXIT_RECT = Rect2i(0, 430, 640, 50)
const CLOCK_EXIT_CURSOR = 8
const CLOCK_MUSIC_PRIORITY = 6

const PROGRESS_PICTURE_PALETTE = "600"
const PROGRESS_PICTURE_BACKGROUND = "601"

const OPTIONS_BOARD_SHEET = "5050"
const OPTIONS_CORNER_SHEET = "5051"
const OPTIONS_CORNER_RECT = Rect2i(440, 55, 70, 62)
const OPTIONS_PAPER_RECT = Rect2i(127, 54, 373, 361)
const OPTIONS_BOARD_LAYER = 200
const OPTIONS_CORNER_LAYER = 205
const OPTIONS_PAGE_LAYER = 210
const OPTIONS_BUTTON_LAYER = 215
const OPTIONS_CORNER_HIDDEN_MILLISECONDS = 5000
const OPTIONS_CORNER_SHOWN_MILLISECONDS = 166
const OPTIONS_PRESS_MILLISECONDS = 125
const OPTIONS_CLOSE_MILLISECONDS = 6000
const OPTIONS_CLICK_PRIORITY = 100
const OPTIONS_VOICE_PRIORITY = 110

const FINALE_PALETTE = "803"
const FINALE_BACKGROUND = "809"
const FINALE_OPENING_EFFECT_SOUNDS = ["844", "845", "840"]
const FINALE_OPENING_WELCOME_SOUND = "870"
const FINALE_OPENING_AUDIENCE_SOUND = "878"
const FINALE_OPENING_CUE_SOUND = "865"
const FINALE_OPENING_LAST_SOUNDS = ["866", "867", "868", "869"]
const FINALE_SONG_SOUNDS = ["850", "851", "852"]
const FINALE_SINGER_OPENING_SOUND = "853"
const FINALE_SINGER_WAITING_SOUND = "854"
const FINALE_REMINDER_RABBIT_SOUNDS = ["871", "872"]
const FINALE_REMINDER_AUDIENCE_SOUND = "876"
const FINALE_REMINDER_CHEER_SOUND = "877"
const FINALE_REGION_SOUNDS = ["861", "862", "863"]
const FINALE_FAREWELL_SOUNDS = ["880", "881"]
const FINALE_CORD_SOUNDS = {"hover": "888", "pulled": "889", "back": "890"}
const FINALE_OPENING_GESTURE_TRACK = "864"
const FINALE_SONG_GESTURE_TRACK = "882"
const FINALE_CURTAIN_CLOSING_TRACK = "894"
const FINALE_CURTAIN_SHEET = "806"
const FINALE_CURTAIN_CLOSED_FRAME = 1
const FINALE_CURTAIN_OPENING_SHEET = "808"
const FINALE_CORD_SHEETS = {"hover": "800", "back": "801", "pulled": "802"}
const FINALE_RABBIT_SHEET = "858"
const FINALE_SINGER_SHEET = "859"
const FINALE_AUDIENCE_SHEET = "860"
const FINALE_FIGURES = [
	{"name": "top", "leaving": "815", "coming": "816", "hover": "817", "blink": "886", "sound": "892", "first_blink": 30, "movies": ["movies/finale/tfb1", "movies/finale/tfb2", "movies/finale/tfb3"]},
	{"name": "middle", "leaving": "820", "coming": "821", "hover": "822", "blink": "887", "sound": "893", "first_blink": 80, "movies": ["movies/finale/foj2", "movies/finale/foj6", "movies/finale/toj3"]},
	{"name": "low", "leaving": "810", "coming": "811", "hover": "812", "blink": "885", "sound": "891", "first_blink": 50, "movies": ["movies/finale/tfmat1", "movies/finale/tfmat2"]},
]
const FINALE_MOVIE_FRAMES = {
	"movies/finale/tfb1": 374, "movies/finale/tfb2": 510, "movies/finale/tfb3": 284,
	"movies/finale/foj2": 203, "movies/finale/foj6": 222, "movies/finale/toj3": 116,
	"movies/finale/tfmat1": 401, "movies/finale/tfmat2": 332, "movies/finale/tfinale": 571,
}
const FINALE_FAREWELL_MOVIE = "movies/finale/tfinale"
const FINALE_REGIONS = [
	Rect2i(268, 353, 118, 96),
	Rect2i(554, 0, 45, 243),
	Rect2i(35, 141, 79, 203),
	Rect2i(289, 159, 37, 66),
	Rect2i(271, 69, 66, 81),
	Rect2i(281, 241, 50, 70),
	Rect2i(0, 0, 640, 480),
]
const FINALE_CURTAIN_LAYER = 3
const FINALE_FIGURE_LAYER = 5
const FINALE_BLINK_LAYER = 6
const FINALE_CORD_LAYER = 7
const FINALE_CHARACTER_LAYER = 10

const TABLE_WORD_PROBLEMS = "word_problems"
const WORD_PROBLEMS_PALETTE = "2500"
const WORD_PROBLEMS_BACKGROUND = "2501"
const WORD_PROBLEMS_DONE_SHEET = "2502"
const WORD_PROBLEMS_DIGIT_SHEETS = ["2506", "2505", "2507", "2504", "2503"]
const WORD_PROBLEMS_SIGN_SHEET = "2508"
const WORD_PROBLEMS_PICTURE_SHEET = "2509"
const WORD_PROBLEMS_BOARD_SHEET = "2510"
const WORD_PROBLEMS_THREE_SHEET = "2511"
const WORD_PROBLEMS_PARKED_SHEET = "2512"
const WORD_PROBLEMS_TWO_SHEET = "2513"
const WORD_PROBLEMS_DOWN_SHEET = "2514"
const WORD_PROBLEMS_UP_SHEET = "2515"
const WORD_PROBLEMS_THING_SHEET = "2516"
const WORD_PROBLEMS_CUB_SHEET = "2518"
const WORD_PROBLEMS_PAPA_SHEET = "2519"
const WORD_PROBLEMS_RABBIT_SHEET = "2520"
const WORD_PROBLEMS_PEEK_TRACK = "2522"
const WORD_PROBLEMS_PUSH_IN_TRACK = "2523"
const WORD_PROBLEMS_STEP_BACK_TRACK = "2524"
const WORD_PROBLEMS_BEHIND_TRACK = "2525"
const WORD_PROBLEMS_RABBIT_ARRIVES_TRACK = "2526"
const WORD_PROBLEMS_RABBIT_PUSH_TRACK = "2527"
const WORD_PROBLEMS_DOWN_SOUND = "14632"
const WORD_PROBLEMS_UP_SOUND = "14633"
const WORD_PROBLEMS_CLIPBOARD_DOWN_SOUND = "14634"
const WORD_PROBLEMS_CLIPBOARD_UP_SOUND = "14635"
const WORD_PROBLEMS_BOARD_OUT_SOUND = "14636"
const WORD_PROBLEMS_BOARD_IN_SOUND = "14637"
const WORD_PROBLEMS_PICTURE_IN_SOUNDS = ["14638", "14639", "14640", "14641"]
const WORD_PROBLEMS_DONE_SOUND = "14642"
const WORD_PROBLEMS_REGIONS = [
	{"spot": "progress", "rect": Rect2i(55, 8, 54, 69), "cursor": 3},
	{"spot": "down", "rect": Rect2i(470, 390, 50, 35), "cursor": 3},
	{"spot": "up", "rect": Rect2i(470, 320, 50, 35), "cursor": 3},
	{"spot": "done", "rect": Rect2i(529, 342, 60, 60), "cursor": 3},
	{"spot": "cub", "rect": Rect2i(520, 130, 119, 170), "cursor": 3},
	{"spot": "papa", "rect": Rect2i(0, 210, 210, 269), "cursor": 3},
	{"spot": "exit", "rect": Rect2i(0, 430, 640, 50), "cursor": CLOCK_EXIT_CURSOR},
	{"spot": "background", "rect": Rect2i(0, 0, 640, 480), "cursor": 2},
]
const WORD_PROBLEMS_BOARD_LAYER = 4
const WORD_PROBLEMS_THING_LAYER = 5
const WORD_PROBLEMS_PICTURE_LAYER = 9
const WORD_PROBLEMS_RING_LAYER = 10
const WORD_PROBLEMS_CUB_LAYER = 11
const WORD_PROBLEMS_PAPA_LAYER = 15
const WORD_PROBLEMS_SHEET_LAYER = 19
const WORD_PROBLEMS_DIGIT_LAYER = 20
const WORD_PROBLEMS_BUTTON_LAYER = 21
const WORD_PROBLEMS_CUB_BEHIND_LAYER = -10
const WORD_PROBLEMS_THING_ORIGIN = Vector2i(6, 0)
const WORD_PROBLEMS_THING_STEP = 57
const WORD_PROBLEMS_THINGS_PER_ROW = 5
const WORD_PROBLEMS_BOARD_STEP = Vector2i(4, 2)
const WORD_PROBLEMS_PICTURE_SHIFT = Vector2i(-2, -4)
const WORD_PROBLEMS_CLIP_LEFT = 176
const WORD_PROBLEMS_DIGIT_Y = 374
const WORD_PROBLEMS_PUSH_STEP = 40
const WORD_PROBLEMS_SHEET_STEP = 40
const WORD_PROBLEMS_SHEET_STEPS = 7
const TABLE_COIN_COUNTER = "coin_counter"
const COIN_COUNTER_PALETTE = "2100"
const COIN_COUNTER_BACKGROUND = "2101"
const COIN_COUNTER_ARROW_SHEET = "2102"
const COIN_COUNTER_LIT_SHEET = "2103"
const COIN_COUNTER_COIN_SHEET = "2104"
const COIN_COUNTER_CARRIED_SHEET = "2105"
const COIN_COUNTER_SLOT_SHEET = "2106"
const COIN_COUNTER_THING_SHEETS = ["2115", "2107", "2109", "2110"]
const COIN_COUNTER_WORN_BASES = [2158, 2120, 2132, 2146]
const COIN_COUNTER_WORN_ORDER = [1, 2, 3, 0]
const COIN_COUNTER_HAND_SHEET = "2108"
const COIN_COUNTER_DIGIT_SHEET = "2111"
const COIN_COUNTER_CUP_SHEET = "2112"
const COIN_COUNTER_MACHINE_SHEET = "2113"
const COIN_COUNTER_PRICE_SHEET = "2114"
const COIN_COUNTER_PAID_SHEET = "2116"
const COIN_COUNTER_SHIMMER_SHEET = "2117"
const COIN_COUNTER_RIM_SHEET = "2118"
const COIN_COUNTER_DOOR_SHEET = "2184"
const COIN_COUNTER_PICTURE_PALETTE = "2200"
const COIN_COUNTER_PICTURE_BACKGROUND = "2201"
const COIN_COUNTER_ARROW_SOUND = "14500"
const COIN_COUNTER_BOUGHT_SOUNDS = ["14502", "14501"]
const COIN_COUNTER_ONE_COIN_SOUND = "14507"
const COIN_COUNTER_COINS_SOUND = "14508"
const COIN_COUNTER_CUP_SOUND = "14509"
const COIN_COUNTER_PUT_BACK_SOUND = "14510"
const COIN_COUNTER_TAKE_SOUND = "14511"
const COIN_COUNTER_PRESENT_SOUND = "14512"
const COIN_COUNTER_CHOSEN_SOUND = "14513"
const COIN_COUNTER_SHOW_SOUND = "14514"
const COIN_COUNTER_REGIONS = [
	{"spot": "progress", "rect": Rect2i(7, 5, 62, 80), "cursor": 3},
	{"spot": "arrow_3", "rect": Rect2i(611, 339, 25, 48), "cursor": 3},
	{"spot": "arrow_2", "rect": Rect2i(611, 243, 25, 48), "cursor": 3},
	{"spot": "arrow_1", "rect": Rect2i(611, 147, 25, 48), "cursor": 3},
	{"spot": "arrow_0", "rect": Rect2i(611, 51, 25, 48), "cursor": 3},
	{"spot": "stand_3", "rect": Rect2i(494, 321, 110, 76), "cursor": 3},
	{"spot": "stand_2", "rect": Rect2i(494, 225, 110, 76), "cursor": 3},
	{"spot": "stand_1", "rect": Rect2i(494, 129, 110, 76), "cursor": 3},
	{"spot": "stand_0", "rect": Rect2i(494, 33, 110, 76), "cursor": 3},
	{"spot": "slot", "rect": Rect2i(20, 200, 100, 100), "cursor": 2},
	{"spot": "hand", "rect": Rect2i(0, 300, 190, 180), "cursor": 3},
	{"spot": "cup", "rect": Rect2i(52, 82, 44, 43), "cursor": 3},
	{"spot": "machine", "rect": Rect2i(37, 138, 77, 65), "cursor": 3},
	{"spot": "exit", "rect": Rect2i(0, 430, 640, 50), "cursor": CLOCK_EXIT_CURSOR},
	{"spot": "background", "rect": Rect2i(0, 0, 640, 480), "cursor": 2},
]
const COIN_COUNTER_TAG_BACK_LAYER = -2
const COIN_COUNTER_TAG_LAYER = -1
const COIN_COUNTER_SLOT_LAYER = 0
const COIN_COUNTER_DOOR_LAYER = 1
const COIN_COUNTER_MACHINE_LAYER = 2
const COIN_COUNTER_THING_LAYER = 3
const COIN_COUNTER_LIT_LAYER = 4
const COIN_COUNTER_WORN_LAYER = 5
const COIN_COUNTER_HAND_LAYER = 6
const COIN_COUNTER_COIN_LAYER = 7
const COIN_COUNTER_CARRIED_LAYER = 30
const COIN_COUNTER_RABBIT_LAYER = 40
const COIN_COUNTER_PRESENT_LAYER = 50
const COIN_COUNTER_STAND_PITCH = 96
const COIN_COUNTER_HAND_UP_Y = 300
const COIN_COUNTER_HAND_DOWN_Y = 520
const COIN_COUNTER_HAND_STEP = 20
const COIN_COUNTER_COIN_PITCH = 5
const COIN_COUNTER_TOUCH_DRAG_DISTANCE = 24
const COIN_COUNTER_GLYPH_DOLLAR = 10
const COIN_COUNTER_GLYPH_CENT = 11
const COIN_COUNTER_GLYPH_POINT = 12

const PLACEHOLDER_BACKGROUND = HUB_BACKGROUND
const PLACEHOLDER_PALETTE = HUB_PALETTE

const TABLE_ANIMAL_RIDDLES = "animal_riddles"
const ANIMAL_RIDDLES_PALETTE = "3500"
const ANIMAL_RIDDLES_BACKGROUND = "3501"
const ANIMAL_RIDDLES_LINE_SHEET = "3502"
const ANIMAL_RIDDLES_PRESSED_SHEET = "3503"
const ANIMAL_RIDDLES_BUTTON_SHEET = "3504"
const ANIMAL_RIDDLES_LOG_SHEET = "3505"
const ANIMAL_RIDDLES_FLAP_SHEET = "3506"
const ANIMAL_RIDDLES_ANIMAL_SHEET = "3507"
const ANIMAL_RIDDLES_TUNNEL_SHEET = "3508"
const ANIMAL_RIDDLES_TUNNEL_FRONT_SHEET = "3509"
const ANIMAL_RIDDLES_CLAW_BACK_SHEET = "3511"
const ANIMAL_RIDDLES_CLAW_FRONT_SHEET = "3512"
const ANIMAL_RIDDLES_BABS_SHEET = "3514"
const ANIMAL_RIDDLES_FONT = "3522"
const ANIMAL_RIDDLES_THROW_SOUND = "14655"
const ANIMAL_RIDDLES_LOG_SOUND = "14656"
const ANIMAL_RIDDLES_LOOP_SOUND = "14657"
const ANIMAL_RIDDLES_CLAW_DOWN_SOUND = "14658"
const ANIMAL_RIDDLES_SOLVED_SOUND = "14659"
const ANIMAL_RIDDLES_BUTTON_SOUND = "14660"
const ANIMAL_RIDDLES_RIGHT_SOUNDS = ["14661", "14662", "14663", "14664"]
const ANIMAL_RIDDLES_CLAW_UP_SOUND = "14665"
const ANIMAL_RIDDLES_EMPTY_FLAP_SOUND = "14666"
const ANIMAL_RIDDLES_REGIONS = [
	{"spot": "progress", "rect": Rect2i(119, 1, 36, 38), "cursor": 3},
	{"spot": "button_3", "rect": Rect2i(336, 408, 106, 74), "cursor": 3},
	{"spot": "button_2", "rect": Rect2i(228, 408, 106, 74), "cursor": 3},
	{"spot": "button_1", "rect": Rect2i(120, 408, 106, 74), "cursor": 3},
	{"spot": "button_0", "rect": Rect2i(12, 408, 106, 74), "cursor": 3},
	{"spot": "babs", "rect": Rect2i(0, 0, 120, 90), "cursor": 3},
	{"spot": "exit", "rect": Rect2i(460, 430, 180, 50), "cursor": CLOCK_EXIT_CURSOR},
	{"spot": "background", "rect": Rect2i(0, 0, 640, 480), "cursor": 2},
]
const ANIMAL_RIDDLES_TEXT_RECT = Rect2i(230, 0, 265, 45)
const ANIMAL_RIDDLES_TEXT_INK = 254
const ANIMAL_RIDDLES_GRID_STEP = Vector2i(108, 72)
const ANIMAL_RIDDLES_GRID_SLANT = 42
const ANIMAL_RIDDLES_BABS_LAYER = 0
const ANIMAL_RIDDLES_LOG_LAYER = 1
const ANIMAL_RIDDLES_LINE_LAYER = 10
const ANIMAL_RIDDLES_FLAP_LAYER = 11
const ANIMAL_RIDDLES_CLAW_BACK_LAYER = 37
const ANIMAL_RIDDLES_CLAWED_LAYER = 38
const ANIMAL_RIDDLES_CLAW_FRONT_LAYER = 39
const ANIMAL_RIDDLES_ANIMAL_LAYER = 42
const ANIMAL_RIDDLES_TUNNEL_LAYERS = [41, 45, 42, 45, 43, 45]
const ANIMAL_RIDDLES_TUNNEL_FRONT_LAYER = 45
const ANIMAL_RIDDLES_BUTTON_LAYER = 46
const ANIMAL_RIDDLES_CLAW_OFFSET = -16

static func movie_entry(movie_key: String) -> String:
	return movie_key + MOVIE_EXTENSION

static func cursor_key(cursor_number: int) -> String:
	return CURSOR_DIRECTORY + "/" + str(CURSOR_GROUP_BASE + cursor_number)

static func rounds_mark_frame(rounds_done: int) -> int:
	return rounds_done - 1

const TABLE_BOARD_MEASURE = "board_measure"
const BOARD_MEASURE_PALETTE = "3100"
const BOARD_MEASURE_BACKGROUND = "3101"
const BOARD_MEASURE_BLOCK_SHEETS = ["3102", "3103", "3104"]
const BOARD_MEASURE_WALL_SHEETS = ["3105", "3106", "3107"]
const BOARD_MEASURE_PROJECT_SHEETS = ["3108", "3111", "3114", "3117"]
const BOARD_MEASURE_LOOK_SHEETS = [["3110", "3109"], ["3113", "3112"], ["3116", "3115"], ["3119", "3118"]]
const BOARD_MEASURE_SPARK_SHEETS = ["3122", "3123", "3124"]
const BOARD_MEASURE_LAST_SPARK_SHEET = "3125"
const BOARD_MEASURE_CLOUD_CLOSE_SHEET = "3126"
const BOARD_MEASURE_CLOUD_OPEN_SHEET = "3127"
const BOARD_MEASURE_BABS_SHEET = "3128"
const BOARD_MEASURE_RABBIT_SHEET = "3129"
const BOARD_MEASURE_WORK_SOUNDS = ["14667", "14668", "14669"]
const BOARD_MEASURE_MUSIC = ["14670", "14671", "14672"]
const BOARD_MEASURE_PUSH_SOUND = "14673"
const BOARD_MEASURE_GONE_SOUND = "14674"
const BOARD_MEASURE_BOARD_DOWN_SOUND = "14675"
const BOARD_MEASURE_STACK_SOUND = "14676"
const BOARD_MEASURE_BOARD_TAKEN_SOUND = "14677"
const BOARD_MEASURE_BLOCK_TAKEN_SOUND = "14678"
const BOARD_MEASURE_BLOCK_BACK_SOUND = "14679"
const BOARD_MEASURE_REGIONS = [
	{"spot": "progress", "rect": Rect2i(36, 1, 67, 75), "cursor": CursorNumber.POINTING},
	{"spot": "rabbit", "rect": Rect2i(550, 300, 89, 179), "cursor": CursorNumber.POINTING},
	{"spot": "building", "rect": Rect2i(283, 100, 290, 240), "cursor": CursorNumber.POINTING},
	{"spot": "rack_2", "rect": Rect2i(210, 120, 70, 270), "cursor": CursorNumber.POINTING},
	{"spot": "rack_1", "rect": Rect2i(130, 120, 70, 270), "cursor": CursorNumber.POINTING},
	{"spot": "rack_0", "rect": Rect2i(50, 120, 70, 270), "cursor": CursorNumber.POINTING},
	{"spot": "block_2", "rect": Rect2i(268, 19, 62, 84), "cursor": CursorNumber.POINTING},
	{"spot": "block_1", "rect": Rect2i(203, 20, 64, 82), "cursor": CursorNumber.POINTING},
	{"spot": "block_0", "rect": Rect2i(137, 20, 67, 83), "cursor": CursorNumber.POINTING},
	{"spot": "exit", "rect": Rect2i(0, 430, 640, 50), "cursor": CLOCK_EXIT_CURSOR},
	{"spot": "background", "rect": Rect2i(0, 0, 640, 480), "cursor": CursorNumber.ARROW},
]
const BOARD_MEASURE_BOARD_SIZE = Vector2i(70, 270)
const BOARD_MEASURE_RACK_ORIGIN = Vector2i(50, 120)
const BOARD_MEASURE_RACK_STEP = 80
const BOARD_MEASURE_DELIVERED_POSITION = Vector2i(390, 90)
const BOARD_MEASURE_PROJECT_LAYER = 4
const BOARD_MEASURE_BUILT_LAYER = 5
const BOARD_MEASURE_CLOUD_LAYER = 6
const BOARD_MEASURE_BABS_LAYER = 8
const BOARD_MEASURE_RACK_LAYER = 14
const BOARD_MEASURE_SPARK_LAYER = 16
const BOARD_MEASURE_WALL_LAYER = 17
const BOARD_MEASURE_RABBIT_LAYER = 20
const BOARD_MEASURE_RABBIT_BEHIND_LAYER = 0
const BOARD_MEASURE_CARRIED_LAYER = 50
const BOARD_MEASURE_SPARK_COUNT = 8
const BOARD_MEASURE_LAST_SPARK = 6
const BOARD_MEASURE_TOUCH_DRAG_DISTANCE = 24

const FEELINGS_GREETING_PALETTE = "4020"
const FEELINGS_GREETING_BACKGROUND = "4021"
const FEELINGS_PALETTE = "4000"
const FEELINGS_BACKGROUND = "4001"
const FEELINGS_HAND_SHEET = "4002"
const FEELINGS_FIGURE_SHEETS = ["4003", "4004", "4005"]
const FEELINGS_PAINTING_SHEET = "4006"
const FEELINGS_PIERRE_SHEET = "4022"
const FEELINGS_RABBIT_SHEET = "4023"
const FEELINGS_SINGER_SHEET = "4024"
const FEELINGS_RESTING_BIRDS_SHEET = "4025"
const FEELINGS_EXIT_CURSOR = 8
const FEELINGS_REGIONS = [
	{"spot": "rabbit", "target": "rabbit", "rect": Rect2i(380, 280, 260, 200), "cursor": CursorNumber.ARROW},
	{"spot": "birds", "target": "singer", "rect": Rect2i(20, 55, 80, 70), "cursor": CursorNumber.POINTING},
	{"spot": "exit", "target": "exit", "rect": Rect2i(0, 430, 640, 50), "cursor": FEELINGS_EXIT_CURSOR},
	{"spot": "background", "target": "game", "rect": Rect2i(0, 0, 640, 480), "cursor": CursorNumber.ARROW},
]
const FEELINGS_ASKER_AREAS = [Rect2i(190, 0, 449, 346), Rect2i(319, 344, 320, 135)]
const FEELINGS_ASKER_GAPS = [Rect2i(0, 100, 310, 280), Rect2i(310, 60, 280, 260)]
const FEELINGS_SINGER_LAYER = 5
const FEELINGS_FIGURE_LAYER = 12
const FEELINGS_HAND_LAYER = 14
const FEELINGS_PIERRE_LAYER = 15
const FEELINGS_RABBIT_LAYER = 20
const FEELINGS_RESTING_BIRDS_LAYER = 20
const FEELINGS_PIERRE_REST_POSE = 1
const FEELINGS_RABBIT_REST_POSE = 1
const FEELINGS_SINGER_REST_PARTS = {0: 2}

const TABLE_MISSING_NOTES = "missing_notes"
const MISSING_NOTES_PALETTE = "4500"
const MISSING_NOTES_BACKGROUND = "4501"
const MISSING_NOTES_TILE_SHEET = "4502"
const MISSING_NOTES_PRESSED_SHEET = "4503"
const MISSING_NOTES_KEY_SHEET = "4504"
const MISSING_NOTES_PLACE_SHEET = "4505"
const MISSING_NOTES_LIT_SHEET = "4506"
const MISSING_NOTES_NOTE_SHEET = "4507"
const MISSING_NOTES_ARROW_SHEET = "4508"
const MISSING_NOTES_MAT_SHEET = "4509"
const MISSING_NOTES_PIERRE_SHEET = "4510"
const MISSING_NOTES_REGIONS = [
	{"spot": "progress", "rect": Rect2i(6, 3, 48, 59), "cursor": CursorNumber.POINTING},
	{"spot": "mat", "rect": Rect2i(310, 25, 64, 177), "cursor": CursorNumber.POINTING},
	{"spot": "pierre", "rect": Rect2i(10, 90, 87, 116), "cursor": CursorNumber.POINTING},
	{"spot": "keys", "rect": Rect2i(81, 297, 517, 100), "cursor": CursorNumber.POINTING},
	{"spot": "exit", "rect": Rect2i(0, 430, 640, 50), "cursor": CLOCK_EXIT_CURSOR},
]
const MISSING_NOTES_NOTE_LAYER = 1
const MISSING_NOTES_KEY_LAYER = 1
const MISSING_NOTES_ARROW_LAYER = 2
const MISSING_NOTES_PIERRE_LAYER = 3
const MISSING_NOTES_MAT_LAYER = 10
const MISSING_NOTES_ARROW_OFFSET = Vector2i(-1, -10)

const TABLE_PICTURE_PAINTING = "picture_painting"
const PICTURE_PAINTING_PALETTE = "4100"
const PICTURE_PAINTING_BACKGROUND = "4101"
const PICTURE_PAINTING_RACK_SHEET = "4102"
const PICTURE_PAINTING_WINDOW_SHEET = "4103"
const PICTURE_PAINTING_SLOT_SHEET = "4104"
const PICTURE_PAINTING_SLOT_LIT_SHEET = "4105"
const PICTURE_PAINTING_COLOR_RAISED_SHEET = "4106"
const PICTURE_PAINTING_COLOR_SHEET = "4107"
const PICTURE_PAINTING_TOOL_SHEETS = ["4114", "4113", "4109", "4108"]
const PICTURE_PAINTING_ARROW_SHEETS = ["4110", "4111"]
const PICTURE_PAINTING_MARK_SHEET = "4112"
const PICTURE_PAINTING_STAMP_SHEET = "4115"
const PICTURE_PAINTING_TIP_SHEET = "4116"
const PICTURE_PAINTING_PIERRE_SHEET = "4117"
const PICTURE_PAINTING_CANVAS_RECT = Rect2i(46, 102, 249, 185)
const PICTURE_PAINTING_WINDOW_POSITION = Vector2i(415, 345)
const PICTURE_PAINTING_PIERRE_LAYER = 2
const PICTURE_PAINTING_WINDOW_LAYER = 11
const PICTURE_PAINTING_RACK_LAYER = 12
const PICTURE_PAINTING_BUTTON_LAYER = 13
const PICTURE_PAINTING_MARK_LAYER = 14
const PICTURE_PAINTING_TOOL_LAYER = 15
const PICTURE_PAINTING_HAND_LAYER = 30
const PICTURE_PAINTING_REGIONS = [
	{"spot": "progress", "rect": Rect2i(2, 14, 35, 51), "cursor": CursorNumber.POINTING},
	{"spot": "window", "rect": Rect2i(420, 344, 140, 75), "cursor": CursorNumber.POINTING},
	{"spot": "rack", "rect": Rect2i(356, 231, 263, 93), "cursor": CursorNumber.ARROW},
	{"spot": "canvas", "rect": Rect2i(46, 102, 249, 185), "cursor": CursorNumber.ARROW},
	{"spot": "pierre", "rect": Rect2i(426, 57, 150, 200), "cursor": CursorNumber.POINTING},
	{"spot": "exit", "rect": Rect2i(0, 430, 640, 50), "cursor": CLOCK_EXIT_CURSOR},
]
