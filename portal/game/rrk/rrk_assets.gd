class_name RrkAssets
extends RefCounted

enum PathNumber { ONE = 1, TWO = 2, THREE = 3, FOUR = 4, FIVE = 5 }
enum FrameEventKind { SOUND = 0, POST = 1, DELAY = 2 }
enum PointerEvent { MOVE = 1, DOWN = 2, UP = 3, DOUBLE_CLICK = 4, KEY_DOWN = 5, KEY_UP = 6, CHARACTER = 7 }
enum CampsiteMode { NORMAL = 0, SIGN_IN = 12, DANCE_HALL = 13 }
enum IntroStage { LOGO = 1, MOVIE = 2, STORY_FIRST = 3, STORY_LAST = 7, SIGN_IN = 8, TOUR_FIRST = 9, TOUR_LAST = 13 }

const NATIVE_SIZE = Vector2i(640, 480)
const PATH_COUNT = 5
const SUPPLY_TOTAL = 65
const ACTIVITY_EVENT_POST = 0x11
const SEQUENCE_END_EVENT = 0x10

const LIBRARY_COMMON = "Common"
const LIBRARY_INTRO = "Intro"
const LIBRARY_SIGN_IN = "signin"
const LIBRARY_CAMPSITE = "mainmenu"
const LIBRARY_CLOSING = "Closing"
const LIBRARY_JUKEBOX = "JukeBox"
const PATH_LIBRARY_LETTERS = ["A", "B", "C", "D", "E"]
const PATH_FIVE_SKILL_LIBRARY = "path5d"
const PATH_LIBRARY_PREFIX = "Path"

const SEQUENCE_STAND_STILL = "StandStill"
const SEQUENCE_DEFAULT = "DefSeq"
const SEQUENCE_QUIT_YES = "Yes"
const SEQUENCE_QUIT_NO = "No"
const SEQUENCE_OWL_START = "Start"
const SEQUENCE_OWL_FINISH = "Finish"
const SEQUENCE_OWL_FROM = "FromOwl"
const SEQUENCE_EYES_REST = "Rest"
const SEQUENCE_EYES_BLINK = "Blink"
const SEQUENCE_EYES_SQUEEZE = "Squeeze"
const SEQUENCE_POP_PAGES = ["Page1", "Page2", "Page3", "Page4"]
const SEQUENCE_POP_PAGE_COUNTS = [1, 6, 2, 4]
const SEQUENCE_PRACTICE_SIGNS = ["Sign1", "Sign2", "Sign3", "Sign4", "Sign5"]
const SEQUENCE_ITEMS_POSITIONS = ["Pos1", "Pos2", "Pos3", "Pos4", "Pos5"]
const SEQUENCE_LEVEL_POSITIONS = ["Pos1", "Pos2", "Pos3", "Pos4"]
const SEQUENCE_SPIKE_SPEEDS = ["Asleep", "Slow", "Fast"]
const SEQUENCE_SPIKE_TALK = "Talk"

const TABLE_UI_STRINGS = "ui_strings"
const TABLE_CAMP_SUPPLIES = "camp_supplies"
const TABLE_EDUCATION_PAGES = "education_pages"
const TABLE_LOUDSPEAKER = "loudspeaker"
const TABLE_PROGRESS_REPORT = "progress_report"
const TABLE_CAMP_CLOCK = "camp_clock"
const UI_PROGRESS_PRINT_TITLE = "progress_print_title"

const PLACEHOLDER_BACKGROUND = "mainmenu:200001"
const PLACEHOLDER_PALETTE = "mainmenu:200001"

const INTRO_LOGO_BACKGROUND = "Intro:200005"
const INTRO_LOGO_PALETTE = "Intro:200005"
const INTRO_SPLIT_BACKGROUND = "Intro:200009"
const INTRO_SPLIT_PALETTE = "Intro:200009"
const INTRO_STORY_BACKGROUNDS = ["Intro:200003", "Intro:200004", "Intro:200008", "Intro:200002", "Intro:200006"]
const INTRO_TOUR_BACKGROUNDS = ["Intro:200001", "Intro:200007"]
const INTRO_LOGO = "Intro:21"
const INTRO_SPEAKER = "Intro:41"
const INTRO_LIST = "Intro:14"
const INTRO_JUKEBOX = "Intro:8"
const INTRO_LITTLE_POP = "Intro:20"
const INTRO_LABELS = ["Intro:9", "Intro:10", "Intro:11", "Intro:12", "Intro:13"]
const INTRO_LIST_ENTRIES = ["Intro:15", "Intro:16", "Intro:17", "Intro:18", "Intro:19"]
const INTRO_SIGNS = ["Intro:36", "Intro:37", "Intro:38", "Intro:39", "Intro:40"]
const INTRO_SPECS = ["Intro:42", "Intro:43", "Intro:44", "Intro:45", "Intro:46"]
const INTRO_CHARLIE_CLIPS = ["Intro:1", "Intro:2", "Intro:3", "Intro:4", "Intro:5"]
const INTRO_MATTIE_CLIPS = ["Intro:22", "Intro:23", "Intro:24", "Intro:25", "Intro:26", "Intro:27", "Intro:28"]
const INTRO_PHONE_CLIPS = ["Intro:30", "Intro:31", "Intro:32"]
const INTRO_PONY_CLIPS = ["Intro:33", "Intro:34", "Intro:35"]
const INTRO_MUSIC = "Intro:100001"
const INTRO_MOVIE_ENTRY = "movies/surf.ogv"
const INTRO_DUMMY = "Intro:7"
const INTRO_UNUSED_CLIP = "Intro:29"
const INTRO_LOGO_BACKGROUND_ID = 200005
const INTRO_OPENING_BACKGROUND_ID = 200008
const INTRO_SOUND_BASE = 100001
const INTRO_SOUND_COUNT = 51
const INTRO_LENNY_SOUND_FIRST = 100045
const INTRO_LENNY_SOUND_COUNT = 5

const SIGN_IN_BACKGROUND = "signin:200001"
const SIGN_IN_PALETTE = "signin:200001"
const SIGN_IN_ARROWS = "signin:1"
const SIGN_IN_BUTTONS = "signin:3"
const SIGN_IN_EXIT = "signin:5"
const SIGN_IN_NEW = "signin:7"
const SIGN_IN_PRACTICE = "signin:8"
const SIGN_IN_REPLAY = "signin:9"
const SIGN_IN_START = "signin:10"
const SIGN_IN_PROMPT_SOUNDS = ["signin:100020", "signin:100021"]
const SIGN_IN_SPACE_SOUND = "signin:100023"
const SIGN_IN_LETTER_SOUND_FIRST = 100001
const SIGN_IN_LETTER_SOUND_SPLIT = 100020
const SIGN_IN_LETTER_SOUND_RESUME = 100024
const SIGN_IN_LETTER_COUNT = 26
const SIGN_IN_ROW_COUNT = 3
const SIGN_IN_ROW_TEXT_X = 95
const SIGN_IN_ROW_TOPS = [49, 74, 98]
const SIGN_IN_ROW_RECTS = [Rect2i(95, 49, 406, 25), Rect2i(95, 74, 406, 24), Rect2i(95, 98, 406, 24)]
const SIGN_IN_ROW_HEIGHT = 23
const SIGN_IN_ROW_WIDTH = 401
const SIGN_IN_FONT = "text"
const SIGN_IN_FONT_SIZE = 20
const SIGN_IN_INK_WHITE = 0
const SIGN_IN_INK_BLUE = 252
const SIGN_IN_ARROW_UP_POSITION = Vector2i(526, 54)
const SIGN_IN_ARROW_DOWN_POSITION = Vector2i(526, 92)
const SIGN_IN_ARROW_UP_CEL = 0
const SIGN_IN_ARROW_DOWN_CEL = 2
const SIGN_IN_BUTTON_Y = 350
const SIGN_IN_PRACTICE_POSITION = Vector2i(86, 350)
const SIGN_IN_NEW_POSITION = Vector2i(208, 350)
const SIGN_IN_START_POSITION = Vector2i(329, 350)
const SIGN_IN_EXIT_POSITION = Vector2i(451, 350)
const SIGN_IN_LETTER_X = 85
const SIGN_IN_LETTER_X_STEP = 54
const SIGN_IN_LETTER_ROW_LENGTH = 9
const SIGN_IN_LETTER_ROWS = [132, 186, 238]
const SIGN_IN_DELETE_POSITION = Vector2i(517, 238)
const SIGN_IN_DELETE_CEL = 52
const SIGN_IN_SPACE_POSITION = Vector2i(165, 291)
const SIGN_IN_SPACE_CEL = 54
const SIGN_IN_PANEL_POSITION = Vector2i(164, 87)
const SIGN_IN_BUTTON_LAYER = 15

const PRACTICE_BACKGROUND = "Practice:200001"
const PRACTICE_PALETTE = "Practice:200001"
const PRACTICE_BUTTONS = "Practice:1"
const PRACTICE_SIGN_IN = "Practice:2"
const PRACTICE_SIGNS = "Practice:3"
const PRACTICE_PROMPT_SOUND = "Practice:100006"
const PRACTICE_SITE_SOUNDS = ["Practice:100001", "Practice:100002", "Practice:100003", "Practice:100004", "Practice:100005"]
const PRACTICE_BUTTON_POSITIONS = [Vector2i(86, 14), Vector2i(497, 21), Vector2i(269, 134), Vector2i(78, 262), Vector2i(411, 299)]
const PRACTICE_BUTTON_SITES = [5, 4, 1, 2, 3]
const PRACTICE_SIGN_POSITIONS = [Vector2i(180, 53), Vector2i(433, 27), Vector2i(208, 164), Vector2i(171, 286), Vector2i(507, 261)]
const PRACTICE_SIGN_IN_POSITION = Vector2i(3, 391)
const PRACTICE_SIGN_LAYER = 14
const PRACTICE_BUTTON_LAYER = 15
const PRACTICE_CELS_PER_BUTTON = 3

static func sign_in_letter_position(letter_index: int) -> Vector2i:
	return Vector2i(SIGN_IN_LETTER_X + SIGN_IN_LETTER_X_STEP * (letter_index % SIGN_IN_LETTER_ROW_LENGTH), SIGN_IN_LETTER_ROWS[letter_index / SIGN_IN_LETTER_ROW_LENGTH])

static func sign_in_letter_sound(letter_index: int) -> String:
	var number = SIGN_IN_LETTER_SOUND_FIRST + letter_index
	if number >= SIGN_IN_LETTER_SOUND_SPLIT:
		number = SIGN_IN_LETTER_SOUND_RESUME + letter_index - (SIGN_IN_LETTER_SOUND_SPLIT - SIGN_IN_LETTER_SOUND_FIRST)
	return "signin:" + str(number)

const SIGN_IN_REMOVE_DIALOG = "SigninDlg:1"
const SIGN_IN_REMOVE_YES_RECT = Rect2i(220, 264, 70, 34)
const SIGN_IN_REMOVE_NO_RECT = Rect2i(356, 264, 70, 34)
const SIGN_IN_REPLAY_AGAIN_RECT = Rect2i(194, 172, 120, 125)
const SIGN_IN_REPLAY_PARTY_RECT = Rect2i(328, 172, 120, 125)

const TEAM_BACKGROUND = "JukeBox:200002"
const TEAM_PALETTE = "JukeBox:200002"
const TEAM_EXIT_RECT = Rect2i(500, 440, 139, 39)


const CAMPSITE_BACKGROUND = "mainmenu:200001"
const CAMPSITE_PALETTE = "mainmenu:200001"
const CAMPSITE_BUBBLE = "mainmenu:1"
const CAMPSITE_JUKEBOX = "mainmenu:11"
const CAMPSITE_LIST = "mainmenu:12"
const CAMPSITE_LITTLE_POP = "mainmenu:13"
const CAMPSITE_BIRD = "mainmenu:25"
const CAMPSITE_SPEAKER = "mainmenu:54"
const CAMPSITE_SIGN_SHEET_FIRST = 49
const CAMPSITE_SUPPLY_STAGE_FIRST = 26
const CAMPSITE_SUPPLY_STAGE_LAST = 47
const CAMPSITE_MUSIC = "mainmenu:100032"
const CAMPSITE_RADIO_SOUND = "mainmenu:100004"
const CAMPSITE_CHARLIE_SOUND = "mainmenu:100027"
const CAMPSITE_MATTIE_GOAL_SOUNDS = ["mainmenu:100044", "mainmenu:100045", "mainmenu:100046"]
const CAMPSITE_SIGN_NARRATION_FIRST = 100007
const CAMPSITE_SIGN_NARRATION_COUNT = 5
const CAMPSITE_SIGN_REGIONS = [Rect2i(344, 140, 133, 116), Rect2i(18, 182, 111, 141), Rect2i(94, 311, 168, 148), Rect2i(505, 225, 135, 158), Rect2i(140, 105, 111, 141)]
const CAMPSITE_SIGN_CURSORS = ["arrow_ne", "arrow_w", "arrow_sw", "arrow_se", "arrow_nw"]
const CAMPSITE_SIGN_Z = [40, 35, 25, 25, 40]
const CAMPSITE_WALK_Z = [35, 34, 20, 20, 35]
const CAMPSITE_ITEM_Z = [45, 20, 25, 25, 45]
const CAMPSITE_PATH_FOUR_ITEM_Z = [40, 25, 25, 25, 40, 25]
const CAMPSITE_ITEM_SHEET_FIRST = [26, 30, 34, 38, 44]
const CAMPSITE_ITEM_COUNTS = [4, 4, 4, 6, 4]
const CAMPSITE_MATTIE_SHEET_NUMBERS = [24, 14, 16, 17, 18, 19, 20, 21, 23, 22, 15]
const CAMPSITE_CHARLIE_SHEET_NUMBERS = [3, 4, 5, 6, 7, 8, 9, 10, 0, 0, 2]
const CAMPSITE_MATTIE_LAYER = 35
const CAMPSITE_CHARLIE_LAYER = 30
const CAMPSITE_OWL_LAYER = 30
const CAMPSITE_FIXTURE_LAYER = 20
const CAMPSITE_BUBBLE_LAYER = 2

const CAMP_COMMON_STORY_SOUND_FIRST = 100011
const CAMP_COMMON_STORY_SOUND_COUNT = 24
const CAMP_COMMON_TRIVIA_SOUND_FIRST = 100036
const CAMP_COMMON_TRIVIA_SOUND_COUNT = 41
const CAMP_COMMON_INSTRUCTION_SOUND = "Common:100035"
const CAMP_COMMON_READER_SOUND_FIRST = 100077
const CAMP_COMMON_READER_SOUND_COUNT = 22
const CAMP_COMMON_BIRD_SOUNDS = ["Common:100001", "Common:100002", "Common:100003"]
const CAMP_COMMON_GIGGLE_SOUNDS = ["Common:100005", "Common:100006"]
const CAMP_COMMON_CURSOR_FIRST = 250001
const CAMP_COMMON_CURSOR_COUNT = 10
const CAMP_COMMON_BUTTON = "Common:1"
const CAMP_COMMON_SUPPLY_SHEET = "Common:2"
const CAMP_COMMON_SPIKE_SHEET = "Common:3"
const CAMP_COMMON_BACKGROUND = "Common:200001"
const CAMP_COMMON_PALETTE = "Common:200001"
const CAMP_SUPPLY_COUNTER = "Items:1"
const CAMP_SUPPLY_LIST = "Items:2"
const CAMP_SUPPLY_BACKGROUND = "Items:200001"
const CAMP_SUPPLY_PALETTE = "Items:200001"
const CAMP_SUPPLY_SOUND = "Items:100001"
const CAMP_LEVEL_SET_SHEETS = ["LevelSet:1", "LevelSet:2", "LevelSet:3", "LevelSet:4", "LevelSet:5", "LevelSet:6", "LevelSet:7", "LevelSet:8", "LevelSet:9"]
const CAMP_LEVEL_SET_SOUNDS = ["LevelSet:100001", "LevelSet:100002"]
const CAMP_OWL = "BirdRide:1"
const CAMP_OWL_BACKGROUNDS = ["BirdRide:200001", "BirdRide:200002"]
const CAMP_OWL_PALETTES = ["BirdRide:200001", "BirdRide:200002"]
const ITEMS_SITE_FIRST_FRAMES = [0, 13, 26, 39, 62]
const ITEMS_BONUS_FRAMES = [52, 56, 58, 54, 60]
const ITEMS_COUNTER_FIRST_CEL = 5
const ITEMS_PICTURE_LAYER = 12
const ITEMS_COUNTER_LAYER = 9
const ITEMS_EDGE_REGIONS = [Rect2i(0, 0, 40, 480), Rect2i(40, 0, 560, 40), Rect2i(600, 0, 40, 480), Rect2i(40, 420, 560, 60)]
const ITEMS_EDGE_CURSORS = ["arrow_w", "arrow_n", "arrow_e", "arrow_s"]
const LEVEL_SET_ARROW = 0
const LEVEL_SET_DONE = 1
const LEVEL_SET_BUTTONS = [5, 8, 6, 2]
const LEVEL_SET_PANEL = 3
const LEVEL_SET_TITLE = 7
const LEVEL_SET_LINE = 4
const LEVEL_SET_PANEL_LAYER = 1
const LEVEL_SET_DECOR_LAYER = 2
const LEVEL_SET_ARROW_LAYER = 3
const LEVEL_SET_BUTTON_LAYER = 4
const LEVEL_SET_CURSOR = "hand"
const OWL_RIDE_START = "Start"
const OWL_RIDE_FINISH = "Finish"
const OWL_RIDE_CAMPSITE_OFFSET = 6
const QUIT_BOX = "Exit:2"
const QUIT_BOX_POSITION = Vector2i(164, 87)
const QUIT_BOX_LAYER = 2
const QUIT_HEADS = "Exit:1"
const QUIT_HEAD_LAYER = 1
const QUIT_YES_SEQUENCE = "Yes"
const QUIT_NO_SEQUENCE = "No"
const QUIT_YES_POSITION = Vector2i(241, 147)
const QUIT_NO_POSITION = Vector2i(369, 137)
const QUIT_YES_RECT = Rect2i(222, 152, 78, 158)
const QUIT_NO_RECT = Rect2i(347, 152, 79, 158)
const QUIT_QUESTION_SOUND = "Exit:100001"

const POP_BACK = "Pop:11"
const POP_EYES = "Pop:6"
const POP_MENU = "Pop:8"
const POP_SIGN_IN = "Pop:16"
const POP_PROGRESS = "Pop:14"
const POP_STOP = "Pop:18"
const POP_EDUCATION = "Pop:4"
const POP_PRINT = "Pop:13"
const POP_MUSIC_BUTTON = "Pop:9"
const POP_SPEECH = "Pop:17"
const POP_PAGES = "Pop:12"
const POP_ABOUT_SCHOOL = "Pop:1"
const POP_PAGE_BACK = "Pop:2"
const POP_PAGE_DONE = "Pop:3"
const POP_KNOW = "Pop:7"
const POP_NEXT = "Pop:10"
const POP_SERIES = "Pop:15"
const POP_BUTTON_SOUND_FIRST = 100001
const POP_BUTTON_SOUND_COUNT = 10
const POP_PAD_LAYER = 1
const POP_BUTTON_LAYER = 2
const POP_PAGE_ART_LAYER = 3
const POP_PAGE_BUTTON_LAYER = 4
const POP_BUTTON_ORDER = ["sign_in", "progress", "education", "menu", "print", "music", "stop"]
const POP_BUTTON_SHEETS = {"sign_in": POP_SIGN_IN, "progress": POP_PROGRESS, "education": POP_EDUCATION, "menu": POP_MENU, "print": POP_PRINT, "music": POP_MUSIC_BUTTON, "stop": POP_STOP}
const POP_BUTTON_POSITIONS = {"sign_in": Vector2i(221, 65), "progress": Vector2i(317, 65), "education": Vector2i(169, 167), "menu": Vector2i(264, 167), "print": Vector2i(169, 271), "music": Vector2i(264, 271), "stop": Vector2i(359, 271)}
const POP_TOGGLES = ["print", "music"]
const POP_TOGGLE_OFF_OFFSET = 2
const POP_EYES_POSITION = Vector2i(443, 42)
const POP_PAD_POSITION = Vector2i(126, 40)
const POP_CLIP_EDUCATION = 0
const POP_CLIP_MENU = 1
const POP_CLIP_MUSIC_OFF = 2
const POP_CLIP_MUSIC_ON = 3
const POP_CLIP_PRINT_OFF = 4
const POP_CLIP_PRINT_ON = 5
const POP_CLIP_PROGRESS = 6
const POP_CLIP_SIGN_IN = 7
const POP_PAGE_BUTTONS = {"know": POP_KNOW, "about_school": POP_ABOUT_SCHOOL, "series": POP_SERIES, "done": POP_PAGE_DONE, "next": POP_NEXT, "back": POP_PAGE_BACK}
const POP_PAGE_BUTTON_POSITIONS = {"know": Vector2i(150, 290), "about_school": Vector2i(230, 290), "series": Vector2i(310, 290), "done": Vector2i(390, 290), "next": Vector2i(230, 290), "back": Vector2i(150, 290)}
const POP_TOPIC_BUTTONS = ["know", "about_school", "series"]
const POP_BOOK_PAGES = [6, 2, 4]
const POP_TOPICS_PAGE_FIRST_CEL = 0
const PROGRESS_SITE_BUTTON_POSITIONS = [Vector2i(25, 110), Vector2i(25, 150), Vector2i(25, 190), Vector2i(25, 230), Vector2i(25, 270)]
const PROGRESS_BAR_POSITIONS = [Vector2i(230, 114), Vector2i(230, 154), Vector2i(230, 194), Vector2i(230, 234), Vector2i(230, 274)]
const PROGRESS_SMALL_BUTTON_POSITIONS = {"print": Vector2i(300, 350), "chart": Vector2i(400, 350), "back": Vector2i(500, 350)}
const PROGRESS_SMALL_BUTTON_CELS = {"print": 10, "chart": 12, "back": 14}
const PROGRESS_DONE_POSITION = Vector2i(560, 388)
const PROGRESS_GO_BACK_POSITION = Vector2i(520, 350)
const PROGRESS_BANNER_TOP = 30
const PROGRESS_NAME_CENTER_HUB = 388
const PROGRESS_NAME_CENTER_PAGE = 320
const PROGRESS_NAME_TOP = 40
const PROGRESS_NAME_HEIGHT = 19
const PROGRESS_NAME_INK_HUB = 17
const PROGRESS_NAME_INK_PAGE = 15
const PROGRESS_BODY_INK = 9
const PROGRESS_BODY_RECT = Rect2i(40, 110, 520, 190)
const PROGRESS_HUB_LAYER = 8
const PROGRESS_PAGE_LAYER = 10
const PROGRESS_TEXT_LAYER = 12
const PROGRESS_SITE_COUNT = 5
const PROGRESS_BAR_DIVISOR = 3
const PROGRESS_TEXT_FONT_SIZE = 20
const PRINT_DIRECTORY = "print"
const PRINT_IMAGE_FILES = {"hub": "progress.png", "report": "progress_report.png", "scrapbook": "scrapbook.png", "painting": "painting.png", "library": "library_page.png", "certificate": "certificate.png"}
const PRINT_TEXT_FILES = {"report": "progress_report.txt", "library": "library_page.txt"}
const PRINT_HUB_RECT = Rect2i(0, 0, 640, 460)
const PRINT_PAGE_RECT = Rect2i(0, 0, 640, 480)
const PRINT_MARGIN = 48
const PRINT_SUBTITLE_STRING = "print_subtitle"
const PRINT_SAVE_LABEL = "Save"
const PRINT_CANCEL_LABEL = "Cancel"
const PRINT_SAVED_MESSAGE = "Saved"
const PRINT_PREVIEW_PAGE_RECT = Rect2i(120, 20, 400, 360)
const PRINT_PREVIEW_SAVE_RECT = Rect2i(150, 410, 140, 36)
const PRINT_PREVIEW_CANCEL_RECT = Rect2i(350, 410, 140, 36)
const PRINT_PREVIEW_BACKDROP = Color(0.25, 0.25, 0.25)
const PRINT_PREVIEW_BUTTON = Color(1, 1, 1)
const PRINT_PREVIEW_BORDER = Color(0, 0, 0)
const POP_PROGRESS_BACKGROUND = "Progress:200002"
const POP_PROGRESS_PALETTE = "Progress:200002"
const POP_PROGRESS_SKILLS_BACKGROUND = "Progress:200003"
const POP_PROGRESS_SKILLS_PALETTE = "Progress:200003"
const POP_PROGRESS_CHART_BACKGROUND = "Progress:200001"
const POP_PROGRESS_CHART_PALETTE = "Progress:200001"
const POP_PROGRESS_BANNERS = "Progress:1"
const POP_PROGRESS_BUTTONS = "Progress:2"
const POP_PROGRESS_DONE = "Progress:3"
const POP_PROGRESS_GO_BACK = "Progress:4"
const POP_PROGRESS_BAR = "Progress:5"
const POP_PROGRESS_SOUND = "Progress:100001"
const POP_PROGRESS_TEXT_FIRST = 340001
const POP_PROGRESS_TEXT_COUNT = 30

const JUKEBOX_BACKGROUND = "JukeBox:200001"
const JUKEBOX_PALETTE = "JukeBox:200001"
const JUKEBOX_BACK = "JukeBox:1"
const JUKEBOX_BUG = "JukeBox:2"
const JUKEBOX_BUTTONS = "JukeBox:3"
const JUKEBOX_CORNET = "JukeBox:4"
const JUKEBOX_FIDDLE = "JukeBox:5"
const JUKEBOX_LEFT_BUBBLE = "JukeBox:6"
const JUKEBOX_NOTE = "JukeBox:7"
const JUKEBOX_RIGHT_BUBBLE = "JukeBox:8"
const JUKEBOX_TABLE = "JukeBox:9"
const JUKEBOX_INTRO_SOUND = "JukeBox:100006"
const JUKEBOX_SONG_FIRST = 100001
const JUKEBOX_SONG_COUNT = 14
const JUKEBOX_EFFECT_FIRST = 100015
const JUKEBOX_EFFECT_COUNT = 3

const DANCE_HALL_BACKGROUND = "JukeBox:200001"
const DANCE_HALL_PALETTE = "JukeBox:200001"
const DANCE_HALL_DANCER = "JukeBox:2"
const DANCE_HALL_TABLE = "JukeBox:9"
const DANCE_HALL_BUTTONS = "JukeBox:3"
const DANCE_HALL_BACK = "JukeBox:1"
const DANCE_HALL_INTRO_SOUND = "JukeBox:100006"
const DANCE_HALL_BUTTON_ORIGIN = Vector2i(226, 181)
const DANCE_HALL_BACK_POSITION = Vector2i(527, 389)
const DANCE_HALL_DANCER_POSITION = Vector2i(284, 69)
const DANCE_HALL_DANCER_REST_CEL = 3
const DANCE_HALL_TABLE_SEQUENCE = "Go"
const DANCE_HALL_INSTRUMENT_SEQUENCE = "Dance"
const DANCE_HALL_BUBBLE_SEQUENCES = ["RightBubble", "LeftBubble"]
const DANCE_HALL_BUBBLES = ["JukeBox:8", "JukeBox:6"]
const DANCE_HALL_INSTRUMENTS = ["JukeBox:7", "JukeBox:4", "JukeBox:5"]
const DANCE_HALL_REST_DANCE = "Dance1"
const DANCE_HALL_BUTTON_RECTS = [
	Rect2i(226, 183, 61, 25), Rect2i(287, 181, 66, 23), Rect2i(353, 183, 61, 25), Rect2i(228, 205, 60, 23),
	Rect2i(288, 203, 64, 21), Rect2i(352, 205, 60, 23), Rect2i(290, 223, 60, 21),
]
const DANCE_HALL_SONGS = [
	{"button": 0, "clip": "JukeBox:100020", "dance": "Dance4"},
	{"button": 1, "clip": "JukeBox:100002", "dance": "Dance2"},
	{"button": 2, "clip": "JukeBox:100014", "dance": "Dance5"},
	{"button": 3, "clip": "JukeBox:100001", "dance": "Dance1"},
	{"button": 4, "clip": "JukeBox:100018", "dance": "Dance6"},
	{"button": 5, "clip": "JukeBox:100010", "dance": "Dance3"},
	{"button": 6, "clip": "JukeBox:100012", "dance": "Dance7"},
]
const DANCE_HALL_INSTRUMENT_POSITIONS = [Vector2i(510, 197), Vector2i(6, 38), Vector2i(25, 296)]
const DANCE_HALL_BACK_LAYER = 12
const DANCE_HALL_BUTTON_LAYER = 11
const DANCE_HALL_INSTRUMENT_LAYER = 3
const DANCE_HALL_BUBBLE_LAYER = 4
const DANCE_HALL_TABLE_LAYER = 2
const DANCE_HALL_DANCER_LAYER = 1

const TRAIL_SHEET_NUMBER = 1
const TRAIL_BACKGROUND_NUMBER = 200001
const TRAIL_MUSIC_NUMBER = 100001
const GATEWAY_MUSIC_NUMBERS = [100020, 100017, 100017, 100026, 100079]
const TRAIL_WALK_SEQUENCE = "Away"
const TRAIL_LAYER = 1

const P1_GATEWAY_CROW = "Path1B:1"
const P1_GATEWAY_FISH = "Path1B:2"
const P1_GATEWAY_GATE = "Path1B:3"
const P1_GATEWAY_LOCKKEY = "Path1B:4"
const P1_GATEWAY_MAT = "Path1B:5"
const P1_GATEWAY_OWL = "Path1B:6"
const P1_GATEWAY_POST = "Path1B:7"
const P1_GATEWAY_SPEAKER = "Path1B:8"
const P1_GATEWAY_SPIDER = "Path1B:9"
const P1_GATEWAY_WOOD = "Path1B:10"
const P1_GATEWAY_CROW_FIRST_A_SOUND = "Path1B:100001"
const P1_GATEWAY_CROW_FIRST_B_SOUND = "Path1B:100002"
const P1_GATEWAY_CROW_FOUR_KEYS_SOUND = "Path1B:100003"
const P1_GATEWAY_CROW_RIGHT_SOUND = "Path1B:100004"
const P1_GATEWAY_CROW_SHAPE_WRONG_SOUND = "Path1B:100005"
const P1_GATEWAY_CROW_COLOR_WRONG_SOUND = "Path1B:100006"
const P1_GATEWAY_CROW_BOTH_WRONG_SOUND = "Path1B:100007"
const P1_GATEWAY_CROW_HELP_THREE_SOUND = "Path1B:100008"
const P1_GATEWAY_CROW_HELP_FOUR_SOUND = "Path1B:100009"
const P1_GATEWAY_MAT_GOAL_SOUND = "Path1B:100013"
const P1_GATEWAY_MAT_GO_ON_SOUND = "Path1B:100014"
const P1_GATEWAY_MAT_HINT_A_SOUND = "Path1B:100015"
const P1_GATEWAY_MAT_GO_ON_B_SOUND = "Path1B:100016"
const P1_GATEWAY_MAT_GO_ON_C_SOUND = "Path1B:100017"
const P1_GATEWAY_MAT_HINT_B_SOUND = "Path1B:100018"
const P1_GATEWAY_MAT_GO_ON_D_SOUND = "Path1B:100019"
const P1_GATEWAY_MAT_BEFORE_SOUNDS = [P1_GATEWAY_MAT_HINT_A_SOUND, P1_GATEWAY_MAT_HINT_B_SOUND]
const P1_GATEWAY_MAT_AFTER_SOUNDS = [P1_GATEWAY_MAT_GO_ON_SOUND, P1_GATEWAY_MAT_GO_ON_B_SOUND, P1_GATEWAY_MAT_GO_ON_C_SOUND, P1_GATEWAY_MAT_GO_ON_D_SOUND]
const P1_GATEWAY_MAT_POSITION = Vector2i(0, 330)
const P1_GATEWAY_CROW_POSITION = Vector2i(432, 103)
const P1_GATEWAY_LENNY_POSITION = Vector2i(10, 15)
const P1_GATEWAY_GATE_POSITION = Vector2i(245, 202)
const P1_GATEWAY_LOCK_POSITION = Vector2i(385, 214)
const P1_GATEWAY_KEY_POSITIONS = [Vector2i(424, 281), Vector2i(462, 283), Vector2i(500, 289), Vector2i(538, 293)]
const P1_GATEWAY_KEY_LIFT = 75
const P1_GATEWAY_GATE_SEQUENCE = "Open"
const P1_GATEWAY_LOCK_SEQUENCES = ["Diamond", "Triangle", "Square", "Circle"]
const P1_GATEWAY_KEY_CEL_FIRST = [36, 42, 48, 54]
const P1_GATEWAY_LOCK_PALETTE_FIRST = 211
const P1_GATEWAY_LOCK_PALETTE_COUNT = 3
const P1_GATEWAY_LOCK_PALETTE_SOURCES = [214, 220, 217, 223, 226, 229]
const P1_GATEWAY_BACK_REGION = Rect2i(0, 390, 230, 70)
const P1_GATEWAY_FORWARD_REGION = Rect2i(320, 190, 170, 110)
const P1_GATEWAY_MAT_SEQUENCES = {"enter": "Enter", "start_talk": "StartTalk", "talk": "Talk", "end_talk": "EndTalk", "rest": "Rest", "idle": "TailWag", "back": "GoPath1A", "forward": "GoPath1C"}
const P1_GATEWAY_CROW_SEQUENCES = {"talk": "Talk", "rest": "Rest", "look": "Look", "cheer": "Excited", "leave": "FlyAway"}
const P1_GATEWAY_PROPS = [
	{"name": "post", "sheet": P1_GATEWAY_POST, "position": Vector2i(0, 191), "layer": 2, "sequences": ["Grow", "Shrink"], "alternates": true},
	{"name": "owl", "sheet": P1_GATEWAY_OWL, "position": Vector2i(0, 67), "layer": 3, "sequences": ["Default"], "alternates": false},
	{"name": "wood", "sheet": P1_GATEWAY_WOOD, "position": Vector2i(522, 69), "layer": 3, "sequences": ["One", "Two"], "alternates": false},
	{"name": "spider", "sheet": P1_GATEWAY_SPIDER, "position": Vector2i(57, 213), "layer": 3, "sequences": ["One", "Two"], "alternates": true},
	{"name": "fish", "sheet": P1_GATEWAY_FISH, "position": Vector2i(330, 381), "layer": 5, "sequences": ["Jump"], "alternates": false},
]
const P1_GATEWAY_GATE_LAYER = 1
const P1_GATEWAY_LOCK_LAYER = 4
const P1_GATEWAY_KEY_LAYER = 5
const P1_GATEWAY_LENNY_LAYER = 3
const P1_GATEWAY_CROW_LAYER = 6
const P1_GATEWAY_MAT_LAYER = 7
const P1_ENTRANCE_BUCKET = "Path1C:1"
const P1_ENTRANCE_CANTEEN = "Path1C:2"
const P1_ENTRANCE_CLOCK = "Path1C:3"
const P1_ENTRANCE_FENCE = "Path1C:4"
const P1_ENTRANCE_MAT = "Path1C:5"
const P1_ENTRANCE_MAT_TALK_ONE = "Path1C:6"
const P1_ENTRANCE_MAT_NEAR = "Path1C:7"
const P1_ENTRANCE_MAT_CUT = "Path1C:9"
const P1_ENTRANCE_READER_CUT_ONE = "Path1C:10"
const P1_ENTRANCE_READER_CUT_THREE = "Path1C:11"
const P1_ENTRANCE_READER_FIRST = "Path1C:12"
const P1_ENTRANCE_READER_LEAVES_TALK = "Path1C:13"
const P1_ENTRANCE_READER_RETURN = "Path1C:14"
const P1_ENTRANCE_READER_CLICKED = "Path1C:15"
const P1_ENTRANCE_READER_GOODBYE = "Path1C:17"
const P1_ENTRANCE_READER_IDLE = "Path1C:18"
const P1_ENTRANCE_ROCK = "Path1C:19"
const P1_ENTRANCE_LENNY = "Path1C:20"
const P1_ENTRANCE_SQUIRREL = "Path1C:21"
const P1_ENTRANCE_TREE = "Path1C:22"
const P1_ENTRANCE_CUT_ONE_BACKGROUND = "Path1C:200001"
const P1_ENTRANCE_CUT_TWO_BACKGROUND = "Path1C:200002"
const P1_ENTRANCE_CUT_THREE_BACKGROUND = "Path1C:200003"
const P1_ENTRANCE_MAIN_BACKGROUND = "Path1C:200004"
const P1_ENTRANCE_MUSIC_SOUND = "Path1C:100012"
const P1_ENTRANCE_MAT_BACK_SOUND = "Path1C:100006"
const P1_ENTRANCE_MAT_CLICK_SOUND = "Path1C:100007"
const P1_ENTRANCE_MAT_CLICK_FULL_SOUND = "Path1C:100008"
const P1_ENTRANCE_MAT_CLICK_SITE_SOUND = "Path1C:100010"
const P1_ENTRANCE_MAT_CLOCK_SOUND = "Path1C:100011"
const P1_ENTRANCE_WEST_REGION = Rect2i(0, 210, 170, 110)
const P1_ENTRANCE_SOUTHEAST_REGION = Rect2i(250, 395, 389, 65)
const P1_ENTRANCE_PROPS = [
	{"name": "fence", "sheet": P1_ENTRANCE_FENCE, "layer": 11, "sequence": "Go"},
	{"name": "tree", "sheet": P1_ENTRANCE_TREE, "layer": 15, "sequence": "Shake"},
	{"name": "rock", "sheet": P1_ENTRANCE_ROCK, "layer": 12, "sequence": "Go"},
	{"name": "canteen", "sheet": P1_ENTRANCE_CANTEEN, "layer": 12, "sequence": "Go"},
	{"name": "bucket", "sheet": P1_ENTRANCE_BUCKET, "layer": 12, "sequence": "Go"},
	{"name": "squirrel", "sheet": P1_ENTRANCE_SQUIRREL, "layer": 12, "sequence": "Go"},
]
const P1_ENTRANCE_IDLE_PROPS = ["rock", "fence", "squirrel", "canteen", "bucket", "tree"]
const P1_ENTRANCE_CLOCK_LAYER = 11
const P1_ENTRANCE_MAT_LAYER = 9
const P1_ENTRANCE_DEFAULT_LAYER = 10
const P1_CLOCK_LIBRARY = "Path1E"
const P1_CLOCK_BACK = "Path1E:1"
const P1_CLOCK_DIAL = "Path1E:2"
const P1_CLOCK_SPEAKER = "Path1E:18"
const P1_CLOCK_PICTURE_NUMBERS = [3, 10, 11, 12, 13, 14, 15, 16, 17, 4, 5, 6, 7, 8, 9]
const P1_CLOCK_BACKGROUND = "Path1E:200001"
const P1_CLOCK_INTRO_SOUND = "Path1E:100093"
const P1_CLOCK_INTRO_AGAIN_SOUND = "Path1E:100001"
const P1_CLOCK_HOUR_QUESTION_NUMBERS = {
	7: [100002, 100003],
	8: [100011, 100012],
	10: [100016, 100017],
	11: [100023, 100024],
	14: [100028, 100029],
	16: [100033, 100034],
	18: [100040, 100041],
	20: [100045, 100046],
	21: [100052, 100053],
}
const P1_CLOCK_RECAP_START_SOUND = "Path1E:100066"
const P1_CLOCK_RECAP_FIRST_NUMBER = 100076
const P1_CLOCK_CHEER_SOUNDS = ["Path1E:100070", "Path1E:100071", "Path1E:100072"]

const CLOSING_BACKGROUNDS = ["Closing:200001", "Closing:200002", "Closing:200016", "Closing:200017", "Closing:200018", "Closing:200019", "Closing:200020", "Closing:200021", "Closing:200022"]
const CLOSING_CERTIFICATE_BACKGROUND = "Closing:200003"
const CLOSING_CERTIFICATE_PALETTE = "Closing:200003"
const CLOSING_CREDITS_BACKGROUNDS = ["Closing:200004", "Closing:200005", "Closing:200008", "Closing:200009", "Closing:200010", "Closing:200011", "Closing:200012", "Closing:200013", "Closing:200014", "Closing:200015", "Closing:200006", "Closing:200007"]
const CLOSING_BABS = ["Closing:1", "Closing:2", "Closing:3", "Closing:4"]
const CLOSING_BABY_BEAR = ["Closing:5", "Closing:6", "Closing:7"]
const CLOSING_CHARLIE = ["Closing:9", "Closing:10", "Closing:11"]
const CLOSING_MATTIE = ["Closing:18", "Closing:19", "Closing:20"]
const CLOSING_PIERRE = ["Closing:21", "Closing:22"]
const CLOSING_READER = "Closing:25"
const CLOSING_READER_STORIES = ["Closing:26", "Closing:27"]
const CLOSING_KIDS = ["Closing:14", "Closing:15", "Closing:16", "Closing:17"]
const CLOSING_FIRE = "Closing:13"
const CLOSING_FAR_FIRE = "Closing:12"
const CLOSING_CERTIFICATE_STOP = "Closing:8"
const CLOSING_PRINT = "Closing:23"
const CLOSING_RACCOON = "Closing:24"
const CLOSING_SMORE = "Closing:28"
const CLOSING_SONG = "Closing:29"
const CLOSING_SPEAKER = "Closing:30"
const CLOSING_SPIKE = "Closing:31"
const CLOSING_STAR = "Closing:32"
const CLOSING_STOP = "Closing:33"
const CLOSING_MUSIC = "Closing:100025"
const CLOSING_SOUND_FIRST = 100001
const CLOSING_SOUND_COUNT = 51

const SITE_CUT_BACKGROUND = "P2DCut:200001"
const SITE_CUT_PALETTE = "P2DCut:200001"
const SITE_CUT_MOUTH = "P2DCut:1"
const SITE_CUT_SOUNDS = ["P2DCut:100001", "P2DCut:100002", "P2DCut:100003"]

const SPIKE_SPEED_BACKDROP = "SpikeArcade:1"
const SPIKE_SPEED_BAR = "SpikeArcade:2"
const SPIKE_SPEED_DONE = "SpikeArcade:3"
const SPIKE_SPEED_POINTER = "SpikeArcade:4"
const SPIKE_SPEED_BUTTON = "SpikeArcade:5"
const SPIKE_SPEED_SOUNDS = ["SpikeArcade:100001", "SpikeArcade:100002"]
const SPIKE_SPEED_TEXT = "SpikeArcade:340001"

const KIDS_BACKGROUND = "path5d:200001"
const KIDS_PALETTE = "path5d:200001"
const KIDS_SOUNDS = ["path5d:100023", "path5d:100024", "path5d:100025"]

static func key(library: String, number: int) -> String:
	return library + ":" + str(number)

static func clock_picture_sheet(set_number: int) -> String:
	return key(P1_CLOCK_LIBRARY, P1_CLOCK_PICTURE_NUMBERS[set_number - 1])

static func clock_recap_sound(set_number: int) -> String:
	return key(P1_CLOCK_LIBRARY, P1_CLOCK_RECAP_FIRST_NUMBER + set_number - 1)

static func clock_hour_questions(hour_of_day: int) -> Array:
	return P1_CLOCK_HOUR_QUESTION_NUMBERS[hour_of_day].map(func(number): return key(P1_CLOCK_LIBRARY, number))

static func path_library(path_number: int, letter_index: int) -> String:
	return PATH_LIBRARY_PREFIX + str(path_number) + PATH_LIBRARY_LETTERS[letter_index]

static func trail_background(path_number: int) -> String:
	return key(path_library(path_number, 0), TRAIL_BACKGROUND_NUMBER)

static func trail_sheet(path_number: int) -> String:
	return key(path_library(path_number, 0), TRAIL_SHEET_NUMBER)

static func trail_music(path_number: int) -> String:
	return key(path_library(path_number, 0), TRAIL_MUSIC_NUMBER)

static func gateway_background(path_number: int) -> String:
	return key(path_library(path_number, 1), TRAIL_BACKGROUND_NUMBER)

static func gateway_music(path_number: int) -> String:
	return key(path_library(path_number, 1), GATEWAY_MUSIC_NUMBERS[path_number - 1])

static func campsite_sign_sheet(path_number: int) -> String:
	return key(LIBRARY_CAMPSITE, CAMPSITE_SIGN_SHEET_FIRST + path_number - 1)

static func campsite_item_sheet(path_number: int, index: int) -> String:
	return key(LIBRARY_CAMPSITE, CAMPSITE_ITEM_SHEET_FIRST[path_number - 1] + index)

static func campsite_mattie_sheet(index: int) -> String:
	return key(LIBRARY_CAMPSITE, CAMPSITE_MATTIE_SHEET_NUMBERS[index])

static func campsite_charlie_sheet(index: int) -> String:
	var number = CAMPSITE_CHARLIE_SHEET_NUMBERS[index]
	return "" if number == 0 else key(LIBRARY_CAMPSITE, number)

static func campsite_supply_stage(stage_index: int) -> String:
	return key(LIBRARY_CAMPSITE, CAMPSITE_SUPPLY_STAGE_FIRST + stage_index)

static func lenny_story_sound(index: int) -> String:
	return key(LIBRARY_COMMON, CAMP_COMMON_STORY_SOUND_FIRST + index)

static func lenny_trivia_sound(index: int) -> String:
	return key(LIBRARY_COMMON, CAMP_COMMON_TRIVIA_SOUND_FIRST + index)

static func reader_sound(index: int) -> String:
	return key(LIBRARY_COMMON, CAMP_COMMON_READER_SOUND_FIRST + index)

static func common_cursor(index: int) -> String:
	return key(LIBRARY_COMMON, CAMP_COMMON_CURSOR_FIRST + index)

static func intro_background(stage: int) -> String:
	match stage:
		1:
			return INTRO_LOGO_BACKGROUND
		2:
			return key(LIBRARY_INTRO, INTRO_OPENING_BACKGROUND_ID)
		3:
			return INTRO_STORY_BACKGROUNDS[0]
		4:
			return INTRO_SPLIT_BACKGROUND
		5:
			return INTRO_STORY_BACKGROUNDS[1]
		6:
			return INTRO_STORY_BACKGROUNDS[4]
		7, 9:
			return INTRO_STORY_BACKGROUNDS[3]
		10, 12:
			return INTRO_TOUR_BACKGROUNDS[1]
		11:
			return INTRO_TOUR_BACKGROUNDS[0]
	return ""

static func intro_sound(index: int) -> String:
	return key(LIBRARY_INTRO, INTRO_SOUND_BASE + index)

static func campsite_sign_narration(index: int) -> String:
	return key(LIBRARY_CAMPSITE, CAMPSITE_SIGN_NARRATION_FIRST + index)

static func pop_button_sound(index: int) -> String:
	return key("Pop", POP_BUTTON_SOUND_FIRST + index)

static func progress_text(index: int) -> String:
	return key("Progress", POP_PROGRESS_TEXT_FIRST + index)

static func jukebox_song(index: int) -> String:
	return key(LIBRARY_JUKEBOX, JUKEBOX_SONG_FIRST + index)

static func jukebox_effect(index: int) -> String:
	return key(LIBRARY_JUKEBOX, JUKEBOX_EFFECT_FIRST + index)

static func closing_sound(index: int) -> String:
	return key(LIBRARY_CLOSING, CLOSING_SOUND_FIRST + index)
