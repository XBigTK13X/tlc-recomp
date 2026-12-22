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

const TABLE_TURTLE_GATE = "turtle_gate"
const TABLE_CAMP_LIBRARY = "camp_library"
const TABLE_UI_STRINGS = "ui_strings"
const TABLE_CAMP_SUPPLIES = "camp_supplies"
const TABLE_EDUCATION_PAGES = "education_pages"
const TABLE_LOUDSPEAKER = "loudspeaker"
const TABLE_PROGRESS_REPORT = "progress_report"
const TABLE_CAMP_CLOCK = "camp_clock"
const TABLE_CANOE_MATCH = "canoe_match"
const TABLE_DINER_LINEUP = "diner_lineup"
const TABLE_NUMBER_LUMBER = "number_lumber"
const TABLE_GET_YOUR_BEARINGS = "get_your_bearings"
const TABLE_BRIDGE_LAYOUTS = "bridge_layouts"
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

const DINER_LINEUP_LIBRARY = "Path2D"
const DINER_LINEUP_BACKGROUND = "Path2D:200001"
const DINER_LINEUP_BANJO = "Path2D:1"
const DINER_LINEUP_FRUIT1 = "Path2D:2"
const DINER_LINEUP_FRUIT2 = "Path2D:3"
const DINER_LINEUP_GOPHER = "Path2D:4"
const DINER_LINEUP_HEIGHT = "Path2D:8"
const DINER_LINEUP_LENGTH = "Path2D:10"
const DINER_LINEUP_LIST = "Path2D:11"
const DINER_LINEUP_MATTIE_PIERRE = "Path2D:12"
const DINER_LINEUP_OWL = "Path2D:14"
const DINER_LINEUP_ITEMS = "Path2D:15"
const DINER_LINEUP_PLACEMATS = "Path2D:16"
const DINER_LINEUP_SIGNS = "Path2D:17"
const DINER_LINEUP_SIZE = "Path2D:18"
const DINER_LINEUP_VOLUME = "Path2D:19"
const DINER_LINEUP_GOPHER_EXITS = ["Path2D:5", "Path2D:6", "Path2D:7"]
const DINER_LINEUP_MUSIC = "Path2D:100039"
const DINER_LINEUP_GIGGLE_SOUND = "Path2D:100007"
const DINER_LINEUP_GOPHER_UP_SOUND = "Path2D:100011"
const DINER_LINEUP_MATTIE_INTRO_SOUND = "Path2D:100014"
const DINER_LINEUP_MATTIE_CLICK_SOUND = "Path2D:100015"
const DINER_LINEUP_MATTIE_EXIT_SOUND = "Path2D:100019"
const DINER_LINEUP_PIERRE_INTRO_SOUND = "Path2D:100040"
const DINER_LINEUP_PIERRE_CLICK_SOUND = "Path2D:100041"
const DINER_LINEUP_PIERRE_AGAIN_SOUND = "Path2D:100042"
const DINER_LINEUP_PIERRE_ASK_SOUND = "Path2D:100070"
const DINER_LINEUP_PIERRE_WRONG_SOUND = "Path2D:100105"
const DINER_LINEUP_PIERRE_HINT_SOUND = "Path2D:100106"
const DINER_LINEUP_DELIVERY_SOUNDS = ["Path2D:100004", "Path2D:100005", "Path2D:100006"]
const DINER_LINEUP_GOPHER_EXIT_SOUNDS = ["Path2D:100008", "Path2D:100009", "Path2D:100010"]
const DINER_LINEUP_GOPHER_ZIP_SOUNDS = ["Path2D:100012", "Path2D:100013"]
const DINER_LINEUP_MATTIE_HINT_SOUNDS = ["Path2D:100029", "Path2D:100030", "Path2D:100031", "Path2D:100032", "Path2D:100033", "Path2D:100034", "Path2D:100035", "Path2D:100036", "Path2D:100037", "Path2D:100038"]
const DINER_LINEUP_AFTER_DELIVERY_SOUNDS = ["Path2D:100043", "Path2D:100044", "Path2D:100045"]
const DINER_LINEUP_PRAISE_SOUNDS = ["Path2D:100062", "Path2D:100063", "Path2D:100064"]
const DINER_LINEUP_OWL_SOUNDS = ["Path2D:100001", "Path2D:100002", "Path2D:100003"]
const DINER_LINEUP_ZIP_SOUNDS = ["Path2D:100148", "Path2D:100147"]
const DINER_LINEUP_CUT_BACKGROUND = "P2DCut:200001"
const DINER_LINEUP_CUT_MOUTH = "P2DCut:1"
const DINER_LINEUP_SIGN_POSITIONS = [Vector2i(166, 142), Vector2i(531, 143)]
const DINER_LINEUP_LIST_SEQUENCE = "Default"
const DINER_LINEUP_ITEMS_SEQUENCE = "DefSeq"
const DINER_LINEUP_PLACEMAT_SEQUENCES = ["Level1", "Level2&3", "Level2&3", "Level4"]
const DINER_LINEUP_BACK_REGION = Rect2i(0, 0, 95, 390)
const DINER_LINEUP_GIGGLE_REGION = Rect2i(378, 418, 38, 16)
const DINER_LINEUP_HELD_LAYER = 190
const DINER_LINEUP_COUNTER_ITEM_LAYER = 140
const DINER_LINEUP_MATTIE_LAYER = 130
const DINER_LINEUP_SIGN_LAYER = 121
const DINER_LINEUP_PIERRE_LAYER = 120
const DINER_LINEUP_SHELF_ITEM_LAYER = 110
const DINER_LINEUP_PROP_LAYER = 100
const DINER_LINEUP_DRAG_DISTANCE = 24
const DINER_LINEUP_IDLE_MILLISECONDS = 15000
const DINER_LINEUP_OWL_MILLISECONDS = 30000
const DINER_LINEUP_GOPHER_ITEM_FRAME = 15
const DINER_LINEUP_GOPHER_HIDE_FRAME = 7
const DINER_LINEUP_GOPHER_LAYER = 120
const DINER_LINEUP_OWL_LAYER = 150
const DINER_LINEUP_CUT_LAYER = 100
const DINER_LINEUP_CUT_MOUTH_POSITION = Vector2i(216, 111)
const GET_YOUR_BEARINGS_BACKGROUND = "Path4D:200002"
const GET_YOUR_BEARINGS_CUT_BACKGROUND = "Path4D:200001"
const GET_YOUR_BEARINGS_CLOCK = "Path4D:1"
const GET_YOUR_BEARINGS_BABY_BEAR = "Path4D:2"
const GET_YOUR_BEARINGS_COLUMNS = "Path4D:3"
const GET_YOUR_BEARINGS_EYES = "Path4D:4"
const GET_YOUR_BEARINGS_CELLS = "Path4D:5"
const GET_YOUR_BEARINGS_GOPHER = "Path4D:6"
const GET_YOUR_BEARINGS_LIST_SIGN = "Path4D:7"
const GET_YOUR_BEARINGS_MOUSE = "Path4D:8"
const GET_YOUR_BEARINGS_MOUTH = "Path4D:9"
const GET_YOUR_BEARINGS_OWL = "Path4D:10"
const GET_YOUR_BEARINGS_PAPA_BEAR = "Path4D:11"
const GET_YOUR_BEARINGS_PICTURES = "Path4D:12"
const GET_YOUR_BEARINGS_ROWS = "Path4D:13"
const GET_YOUR_BEARINGS_SPECIAL_ITEM = "Path4D:14"
const GET_YOUR_BEARINGS_MUSIC = "Path4D:100315"
const GET_YOUR_BEARINGS_CLOCK_SOUND = "Path4D:100288"
const GET_YOUR_BEARINGS_HIGHLIGHT_SOUND = "Path4D:100295"
const GET_YOUR_BEARINGS_CLUE_SOUND_BASE = 100067
const GET_YOUR_BEARINGS_CLUE_SOUND_PREFIX = "Path4D:"
const GET_YOUR_BEARINGS_BABY_SOUNDS = {"02": "Path4D:100002", "03": "Path4D:100003", "05": "Path4D:100005", "05A": "Path4D:100006", "05B": "Path4D:100007", "05C": "Path4D:100008", "05D": "Path4D:100009", "05E": "Path4D:100010", "06": "Path4D:100011", "06A": "Path4D:100012", "06B": "Path4D:100013", "06C": "Path4D:100014", "06D": "Path4D:100015", "06E": "Path4D:100016", "06F": "Path4D:100017", "07": "Path4D:100018", "08": "Path4D:100019", "09": "Path4D:100020", "10": "Path4D:100021", "11": "Path4D:100022", "12": "Path4D:100023", "13": "Path4D:100024", "27": "Path4D:100038", "28": "Path4D:100039", "29": "Path4D:100040", "30": "Path4D:100041", "31": "Path4D:100042", "32": "Path4D:100043", "33": "Path4D:100044", "36": "Path4D:100045", "37": "Path4D:100046", "38": "Path4D:100047", "43": "Path4D:100052", "44": "Path4D:100053", "45": "Path4D:100054", "46": "Path4D:100055", "52A": "Path4D:100060", "53": "Path4D:100062", "55": "Path4D:100064"}
const GET_YOUR_BEARINGS_MATTIE_SOUNDS = {"01": "Path4D:100297", "02": "Path4D:100298", "03": "Path4D:100299", "04": "Path4D:100300", "05": "Path4D:100301", "06": "Path4D:100302", "07": "Path4D:100303", "08": "Path4D:100304", "09": "Path4D:100305", "10": "Path4D:100306", "11": "Path4D:100307", "12": "Path4D:100308", "13": "Path4D:100309", "14": "Path4D:100310", "18": "Path4D:100314"}
const GET_YOUR_BEARINGS_MATTIE_COMPLETE_SOUND = "Path4D:100296"
const GET_YOUR_BEARINGS_PAPA_SOUNDS = {"01": "Path4D:100316", "02": "Path4D:100317", "03": "Path4D:100318", "04": "Path4D:100319", "05": "Path4D:100320", "06": "Path4D:100321", "07": "Path4D:100322", "08": "Path4D:100323", "09": "Path4D:100324", "10": "Path4D:100325", "11": "Path4D:100326", "12": "Path4D:100327", "13": "Path4D:100328", "14": "Path4D:100329", "17": "Path4D:100332"}
const GET_YOUR_BEARINGS_BACK_REGION = Rect2i(0, 70, 75, 320)
const GET_YOUR_BEARINGS_GIGGLE_REGION = Rect2i(585, 420, 40, 10)
const GET_YOUR_BEARINGS_BABY_BEAR_POSITION = Vector2i(264, 335)
const GET_YOUR_BEARINGS_PAPA_BEAR_POSITION = Vector2i(507, 203)
const GET_YOUR_BEARINGS_LIST_SIGN_POSITION = Vector2i(538, 33)
const GET_YOUR_BEARINGS_SPECIAL_ITEM_POSITION = Vector2i(608, 73)
const GET_YOUR_BEARINGS_COLUMN_LABEL_ORIGIN = Vector2i(152, 18)
const GET_YOUR_BEARINGS_ROW_LABEL_OFFSET = Vector2i(27, 10)
const GET_YOUR_BEARINGS_CONTAINER_LEFT = 5
const GET_YOUR_BEARINGS_CONTAINER_DROPS = [12, 12, 13, 8, 7, 7]
const GET_YOUR_BEARINGS_LANDMARK_CELS = {1: 101, 2: 102, 3: 103, 4: 104}
const GET_YOUR_BEARINGS_LANDMARK_OFFSETS = {1: Vector2i(117, 22), 2: Vector2i(220, 13), 3: Vector2i(112, 25), 4: Vector2i(228, 18)}
const GET_YOUR_BEARINGS_IDLE_MILLISECONDS = 13000
const GET_YOUR_BEARINGS_VISITED_INDEX = 11
const GET_YOUR_BEARINGS_SIGN_LAYER = 5
const GET_YOUR_BEARINGS_SPECIAL_ITEM_LAYER = 7
const GET_YOUR_BEARINGS_PAPA_LAYER = 8
const GET_YOUR_BEARINGS_TILE_LAYER = 9
const GET_YOUR_BEARINGS_PICTURE_LAYER = 9
const GET_YOUR_BEARINGS_CONTAINER_LAYER = 10
const GET_YOUR_BEARINGS_CHARACTER_LAYER = 11
const GET_YOUR_BEARINGS_CLOCK_LAYER = 12
const GET_YOUR_BEARINGS_GOPHER_LAYER = 12
const GET_YOUR_BEARINGS_OWL_LAYER = 13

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
const P2_TRAIL_WALK_SEQUENCE = "AwaySeq2A"
const TRAIL_LAYER = 1

const P2_GATEWAY_CROW = "Path2B:1"
const P2_GATEWAY_HAT = "Path2B:2"
const P2_GATEWAY_HAT_STILL = "Path2B:3"
const P2_GATEWAY_LANTERN = "Path2B:4"
const P2_GATEWAY_LANTERN_STILL = "Path2B:5"
const P2_GATEWAY_LENNY = "Path2B:6"
const P2_GATEWAY_MAT = "Path2B:7"
const P2_GATEWAY_PIE = "Path2B:8"
const P2_GATEWAY_PIE_STILL = "Path2B:9"
const P2_GATEWAY_ROCK = "Path2B:10"
const P2_GATEWAY_ROCK_STILL = "Path2B:11"
const P2_GATEWAY_SKUNK = "Path2B:12"
const P2_GATEWAY_STEPS = "Path2B:13"
const P2_GATEWAY_CROW_FIRST_SOUND = "Path2B:100001"
const P2_GATEWAY_CROW_AGAIN_SOUND = "Path2B:100002"
const P2_GATEWAY_CROW_RIGHT_SOUND = "Path2B:100003"
const P2_GATEWAY_CROW_TOO_TALL_SOUND = "Path2B:100004"
const P2_GATEWAY_CROW_TOO_SHORT_SOUND = "Path2B:100005"
const P2_GATEWAY_CROW_HELP_SOUND = "Path2B:100006"
const P2_GATEWAY_HAT_FRAME_SOUND = "Path2B:100007"
const P2_GATEWAY_JUMP_FRAME_SOUND = "Path2B:100008"
const P2_GATEWAY_MAT_GOAL_SOUND = "Path2B:100011"
const P2_GATEWAY_MAT_GO_ON_SOUND = "Path2B:100012"
const P2_GATEWAY_MAT_HINT_A_SOUND = "Path2B:100013"
const P2_GATEWAY_MAT_AFTER_SOUND = "Path2B:100014"
const P2_GATEWAY_MAT_HINT_B_SOUND = "Path2B:100016"
const P2_GATEWAY_PIE_FRAME_SOUND = "Path2B:100018"
const P2_GATEWAY_ROCK1_FRAME_SOUND = "Path2B:100019"
const P2_GATEWAY_ROCK2_FRAME_SOUND = "Path2B:100020"
const P2_GATEWAY_SKUNK_FRAME_SOUND = "Path2B:100021"
const P2_GATEWAY_MAT_HINT_SOUNDS = [P2_GATEWAY_MAT_HINT_A_SOUND, P2_GATEWAY_MAT_HINT_B_SOUND]
const P2_GATEWAY_MAT_POSITION = Vector2i(628, 251)
const P2_GATEWAY_CROW_POSITION = Vector2i(136, 33)
const P2_GATEWAY_LENNY_POSITION = Vector2i(572, 33)
const P2_GATEWAY_STAIR_X = [98, 133, 168, 203, 0]
const P2_GATEWAY_STEP_BASE = [194, 198, 203, 207, 193]
const P2_GATEWAY_CHOICE_OFFSET = [31, 58, 83, 109, 1]
const P2_GATEWAY_CHOICE_ORIGIN = Vector2i(325, 150)
const P2_GATEWAY_CHOICE_SPACING = 50
const P2_GATEWAY_PREVIEW_OFFSET = [[0, -5, -10, -15, 0], [5, 0, -5, -10, 5], [10, 5, 0, -5, 10], [15, 10, 5, 0, 15]]
const P2_GATEWAY_BACK_REGION = Rect2i(520, 325, 120, 135)
const P2_GATEWAY_SKUNK_REGION = Rect2i(44, 255, 32, 121)
const P2_GATEWAY_FORWARD_REGION = Rect2i(75, 240, 130, 105)
const P2_GATEWAY_MAT_SEQUENCES = {"enter": "MatEnterFrom2A", "start_talk": "", "talk": "MatTalk", "end_talk": "MRest", "rest": "MRest", "idle": "Tail", "back": "MatExit2B", "forward": "Mat2Bto2C"}
const P2_GATEWAY_CROW_SEQUENCES = {"talk": "CrowTalk2B", "rest": "CRest", "cheer": "CrowExcite2B", "leave": "CrowFlyAway2B"}
const P2_GATEWAY_PROPS = [
	{"name": "hat", "sheet": P2_GATEWAY_HAT, "still_sheet": P2_GATEWAY_HAT_STILL, "position": Vector2i(86, 52), "layer": 40, "sequences": ["Frisbee"], "alternates": false, "once": true},
	{"name": "lantern", "sheet": P2_GATEWAY_LANTERN, "still_sheet": P2_GATEWAY_LANTERN_STILL, "position": Vector2i(242, 35), "layer": 10, "sequences": ["LanternOn", "LanternOff"], "alternates": true, "once": true},
	{"name": "pie", "sheet": P2_GATEWAY_PIE, "still_sheet": P2_GATEWAY_PIE_STILL, "position": Vector2i(1, 215), "layer": 35, "sequences": ["PieAnim"], "alternates": false, "once": true},
	{"name": "rock", "sheet": P2_GATEWAY_ROCK, "still_sheet": P2_GATEWAY_ROCK_STILL, "position": Vector2i(311, 420), "layer": 10, "sequences": ["Rock", "Rock2"], "alternates": true, "once": true},
	{"name": "skunk", "sheet": P2_GATEWAY_SKUNK, "position": Vector2i(50, 245), "layer": 21, "sequences": ["Skunk"], "alternates": false, "once": true, "hides": true, "region": P2_GATEWAY_SKUNK_REGION},
]
const P2_GATEWAY_STAIR_LAYER = 10
const P2_GATEWAY_CHOICE_LAYER = 11
const P2_GATEWAY_LENNY_LAYER = 10
const P2_GATEWAY_CROW_LAYER = 55
const P2_GATEWAY_MAT_LAYER = 60

const P5_TRAIL_WALK_SEQUENCE = "DeqSeq"
const P5_GATEWAY_ANTS = "Path5B:1"
const P5_GATEWAY_BUTTERFLIES_A = "Path5B:2"
const P5_GATEWAY_BUTTERFLIES_B = "Path5B:3"
const P5_GATEWAY_BUOY = "Path5B:4"
const P5_GATEWAY_BUBBLE_FISH = "Path5B:5"
const P5_GATEWAY_BUBBLE_SNAKE = "Path5B:6"
const P5_GATEWAY_CROW = "Path5B:7"
const P5_GATEWAY_FISH = "Path5B:8"
const P5_GATEWAY_FROG = "Path5B:9"
const P5_GATEWAY_CORRECT_LEFT = "Path5B:10"
const P5_GATEWAY_LENNY = "Path5B:11"
const P5_GATEWAY_LETTERS = "Path5B:12"
const P5_GATEWAY_MAT = "Path5B:13"
const P5_GATEWAY_CORRECT_MIDDLE = "Path5B:14"
const P5_GATEWAY_CORRECT_RIGHT = "Path5B:15"
const P5_GATEWAY_SCRATCH = "Path5B:16"
const P5_GATEWAY_PICTURE = "Path5B:17"
const P5_GATEWAY_SNAKE = "Path5B:18"
const P5_GATEWAY_TURTLE = "Path5B:19"
const P5_GATEWAY_TURTLE_RIDE = "Path5B:20"
const P5_GATEWAY_WIGGLE = "Path5B:21"
const P5_GATEWAY_WIGGLE_RIGHT = "Path5B:22"
const P5_GATEWAY_LETTER_SOUND_FIRST = 100001
const P5_GATEWAY_LETTER_SOUND_COUNT = 26
const P5_GATEWAY_CROW_FIRST_SOUNDS = ["Path5B:100027", "Path5B:100028", "Path5B:100029", "Path5B:100030", "Path5B:100031"]
const P5_GATEWAY_CROW_AGAIN_SOUNDS = ["Path5B:100032", "Path5B:100033", "Path5B:100034", "Path5B:100035"]
const P5_GATEWAY_CROW_PROMPT_SOUND = "Path5B:100036"
const P5_GATEWAY_CROW_RIGHT_SOUNDS = ["Path5B:100037", "Path5B:100038"]
const P5_GATEWAY_CROW_WRONG_SOUNDS = ["Path5B:100039", "Path5B:100040"]
const P5_GATEWAY_WORD_SOUND_FIRST = 100041
const P5_GATEWAY_WORD_SOUND_COUNT = 30
const P5_GATEWAY_MAT_GOAL_SOUND = "Path5B:100071"
const P5_GATEWAY_MAT_GO_ON_SOUND = "Path5B:100072"
const P5_GATEWAY_MAT_HINT_SOUNDS = ["Path5B:100073", "Path5B:100074", "Path5B:100077"]
const P5_GATEWAY_MAT_SOLVED_SOUNDS = ["Path5B:100075", "Path5B:100076"]
const P5_GATEWAY_MAT_ANSWER_SOUND = "Path5B:100078"
const P5_GATEWAY_MAT_POSITION = Vector2i(116, 287)
const P5_GATEWAY_CROW_POSITION = Vector2i(501, 53)
const P5_GATEWAY_LENNY_POSITION = Vector2i(20, 32)
const P5_GATEWAY_BACK_REGION = Rect2i(0, 450, 450, 30)
const P5_GATEWAY_PICTURE_REGION = Rect2i(450, 140, 170, 150)
const P5_GATEWAY_BUTTERFLY_REGION = Rect2i(60, 305, 40, 60)
const P5_GATEWAY_MAT_SEQUENCES = {"enter": "Enter", "start_talk": "StartTalk", "talk": "Talk", "end_talk": "EndTalk", "rest": "EndTalk", "idle": "Tail", "back": "Leave", "forward": "Run"}
const P5_GATEWAY_CROW_SEQUENCES = {"talk": "Talk", "rest": "Rest", "cheer": "Excited", "scold": "FeedBack", "leave": "FlyAway"}
const P5_GATEWAY_LENNY_SEQUENCES = {"start": "StartTalk", "talk": "Talk", "rest": "Blink"}
const P5_GATEWAY_DEPTH_BASE = 111
const P5_GATEWAY_LAYERS = {"walker": 1, "lenny": 10, "mattie": 93, "butterflies": 94, "picture": 96, "letter": 96, "wiggle": 97, "scratch": 97, "turtle": 98, "correct": 98, "crow": 99, "fish": 99, "frog": 99, "ride": 100, "buoy": 101, "ants": 105, "snake": 105, "bubble": 110}
const P5_GATEWAY_VISITED_INDEX = 12
const P5_ENTRANCE_CANOE = "Path5C:1"
const P5_ENTRANCE_LENNY = "Path5C:2"
const P5_ENTRANCE_SNEEZE = "Path5C:3"
const P5_ENTRANCE_YAWN = "Path5C:4"
const P5_ENTRANCE_MAT = "Path5C:5"
const P5_ENTRANCE_MAT_CUT = "Path5C:6"
const P5_ENTRANCE_BARREL = "Path5C:7"
const P5_ENTRANCE_PLANT = "Path5C:8"
const P5_ENTRANCE_READER_ARRIVES = "Path5C:9"
const P5_ENTRANCE_READER_HOST = "Path5C:10"
const P5_ENTRANCE_READER_CLICKED = "Path5C:11"
const P5_ENTRANCE_READER_WAVES = "Path5C:12"
const P5_ENTRANCE_READER_CUT = "Path5C:13"
const P5_ENTRANCE_READER_IDLE = "Path5C:14"
const P5_ENTRANCE_READER_PADDLES = "Path5C:15"
const P5_ENTRANCE_SQUIRREL = "Path5C:16"
const P5_ENTRANCE_WATERFALL = "Path5C:17"
const P5_ENTRANCE_MAIN_BACKGROUND = "Path5C:200001"
const P5_ENTRANCE_CUT_MAT_BACKGROUND = "Path5C:200002"
const P5_ENTRANCE_CUT_READER_BACKGROUND = "Path5C:200003"
const P5_ENTRANCE_MUSIC_SOUND = "Path5C:100010"
const P5_ENTRANCE_MAT_WELCOME_SOUND = "Path5C:100001"
const P5_ENTRANCE_MAT_CUT_SOUND = "Path5C:100002"
const P5_ENTRANCE_MAT_AFTER_CUTS_SOUND = "Path5C:100003"
const P5_ENTRANCE_MAT_CLICK_FIRST_SOUND = "Path5C:100005"
const P5_ENTRANCE_MAT_CLICK_SOUND = "Path5C:100006"
const P5_ENTRANCE_MAT_CLICK_FAR_SOUND = "Path5C:100007"
const P5_ENTRANCE_MAT_LIBRARY_SOUND = "Path5C:100008"
const P5_ENTRANCE_MAT_GOODBYE_SOUND = "Path5C:100009"
const P5_ENTRANCE_READER_ARRIVES_SOUND = "Path5C:100011"
const P5_ENTRANCE_READER_CUT_ONE_SOUND = "Path5C:100012"
const P5_ENTRANCE_READER_CUT_TWO_SOUND = "Path5C:100013"
const P5_ENTRANCE_READER_LEAVING_SOUND = "Path5C:100014"
const P5_ENTRANCE_READER_GREETING_SOUND = "Path5C:100017"
const P5_ENTRANCE_READER_CLICK_SOUND = "Path5C:100019"
const P5_ENTRANCE_READER_PADDLES_SOUND = "Path5C:100020"
const P5_ENTRANCE_READER_WAVES_SOUND = "Path5C:100021"
const P5_ENTRANCE_YAWN_SOUND = "Path5C:100022"
const P5_ENTRANCE_SNEEZE_SOUND = "Path5C:100023"
const P5_ENTRANCE_BARREL_SOUND = "Path5C:100024"
const P5_ENTRANCE_PADDLING_SOUND = "Path5C:100025"
const P5_ENTRANCE_PLANT_SOUND = "Path5C:100026"
const P5_ENTRANCE_SQUIRREL_SOUND = "Path5C:100028"
const P5_ENTRANCE_CAMPSITE_REGION = Rect2i(0, 320, 130, 159)
const P5_ENTRANCE_SITE_REGION = Rect2i(400, 350, 239, 129)
const P5_ENTRANCE_LEARN_REGION = Rect2i(130, 70, 220, 230)
const P5_ENTRANCE_BARREL_REGION = Rect2i(540, 55, 99, 215)
const P5_ENTRANCE_SQUIRREL_REGION = Rect2i(442, 135, 37, 48)
const P5_ENTRANCE_DEPTH_BASE = 160
const P5_ENTRANCE_PLANT_LAYER = 40
const P5_ENTRANCE_MAT_LAYER = 50
const P5_ENTRANCE_READER_LAYER = 50
const P5_ENTRANCE_CANOE_TWO_LAYER = 99
const P5_ENTRANCE_DEFAULT_LAYER = 100
const P5_ENTRANCE_SQUIRREL_LAYER = 101
const P5_ENTRANCE_WATERFALL_LAYER = 150
const P5_ENTRANCE_PROPS = [
	{"name": "sneeze", "sheet": P5_ENTRANCE_SNEEZE, "layer": P5_ENTRANCE_DEPTH_BASE - P5_ENTRANCE_DEFAULT_LAYER, "sequence": "DefSeq"},
	{"name": "yawn", "sheet": P5_ENTRANCE_YAWN, "layer": P5_ENTRANCE_DEPTH_BASE - P5_ENTRANCE_DEFAULT_LAYER, "sequence": "DefSeq"},
	{"name": "plant", "sheet": P5_ENTRANCE_PLANT, "layer": P5_ENTRANCE_DEPTH_BASE - P5_ENTRANCE_PLANT_LAYER, "sequence": "DefSeq"},
]

const P4_TRAIL_WALK_SEQUENCE = "away"
const P4_GATEWAY_SPEAKER = "Path4B:1"
const P4_GATEWAY_TREES = "Path4B:2"
const P4_GATEWAY_BIRD = "Path4B:3"
const P4_GATEWAY_CROW = "Path4B:4"
const P4_GATEWAY_DOWN = "Path4B:5"
const P4_GATEWAY_FROG = "Path4B:6"
const P4_GATEWAY_GOAT = "Path4B:7"
const P4_GATEWAY_LADDER = "Path4B:8"
const P4_GATEWAY_LEFT = "Path4B:9"
const P4_GATEWAY_MOOSE = "Path4B:10"
const P4_GATEWAY_MAT = "Path4B:11"
const P4_GATEWAY_POLE = "Path4B:12"
const P4_GATEWAY_RIGHT = "Path4B:13"
const P4_GATEWAY_SQUIRREL = "Path4B:14"
const P4_GATEWAY_UP = "Path4B:15"
const P4_GATEWAY_CROW_FIRST_SOUND = "Path4B:100002"
const P4_GATEWAY_CROW_GOAL_ONE_SOUND = "Path4B:100003"
const P4_GATEWAY_CROW_GOAL_TWO_SOUND = "Path4B:100004"
const P4_GATEWAY_CROW_GOAL_TWO_B_SOUND = "Path4B:100005"
const P4_GATEWAY_CROW_RIGHT_SOUND = "Path4B:100006"
const P4_GATEWAY_CROW_TOO_LOW_SOUND = "Path4B:100007"
const P4_GATEWAY_CROW_POSITION_RIGHT_SOUND = "Path4B:100008"
const P4_GATEWAY_CROW_TOO_HIGH_SOUND = "Path4B:100009"
const P4_GATEWAY_CROW_PASSED_SOUND = "Path4B:100010"
const P4_GATEWAY_CROW_HEIGHT_RIGHT_SOUND = "Path4B:100011"
const P4_GATEWAY_CROW_CLOSER_SOUND = "Path4B:100012"
const P4_GATEWAY_CROW_HELP_ONE_SOUND = "Path4B:100013"
const P4_GATEWAY_CROW_HELP_TWO_SOUND = "Path4B:100014"
const P4_GATEWAY_MAT_GOAL_SOUND = "Path4B:100019"
const P4_GATEWAY_MAT_AFTER_SOUND = "Path4B:100022"
const P4_GATEWAY_MAT_HINT_SOUND = "Path4B:100024"
const P4_GATEWAY_BIRD_SOUND = "Path4B:100001"
const P4_GATEWAY_FROG_SOUND = "Path4B:100016"
const P4_GATEWAY_GOAT_SOUND = "Path4B:100017"
const P4_GATEWAY_MOOSE_SOUND = "Path4B:100025"
const P4_GATEWAY_SQUIRREL_SOUND = "Path4B:100027"
const P4_GATEWAY_MAT_POSITION = Vector2i(116, 287)
const P4_GATEWAY_CROW_POSITION = Vector2i(452, 189)
const P4_GATEWAY_LENNY_POSITION = Vector2i(35, 97)
const P4_GATEWAY_POLE_POSITION = Vector2i(461, 277)
const P4_GATEWAY_TREE_CELS = [{"cel": 0, "position": Vector2i(80, 0)}, {"cel": 1, "position": Vector2i(445, 0)}, {"cel": 2, "position": Vector2i(534, 262)}]
const P4_GATEWAY_ARROW_SHEETS = [P4_GATEWAY_UP, P4_GATEWAY_DOWN, P4_GATEWAY_LEFT, P4_GATEWAY_RIGHT]
const P4_GATEWAY_ARROW_POSITIONS = [Vector2i(466, 290), Vector2i(466, 356), Vector2i(435, 327), Vector2i(491, 327)]
const P4_GATEWAY_LADDER_X = [140, 220, 302, 380, 460]
const P4_GATEWAY_LADDER_BOTTOM = 321
const P4_GATEWAY_BACK_REGION = Rect2i(0, 380, 340, 80)
const P4_GATEWAY_FORWARD_REGION = Rect2i(250, 70, 200, 230)
const P4_GATEWAY_GOAT_LAYER = 1
const P4_GATEWAY_LADDER_LAYER = 2
const P4_GATEWAY_TREE_LAYER = 3
const P4_GATEWAY_POLE_LAYER = 4
const P4_GATEWAY_ARROW_LAYER = 5
const P4_GATEWAY_LENNY_LAYER = 6
const P4_GATEWAY_CROW_LAYER = 7
const P4_GATEWAY_MAT_LAYER = 8
const P4_GATEWAY_ANIMAL_LAYER = 9
const P4_GATEWAY_MAT_SEQUENCES = {"enter": "Enter", "start_talk": "StartTalk", "talk": "Talk", "end_talk": "TailWag", "rest": "TailWag", "idle": "TailWag", "back": "GoBack", "forward": "GoToCave"}
const P4_GATEWAY_CROW_SEQUENCES = {"talk": "talk", "rest": "Idle", "cheer": "Excited", "leave": "FlyAway"}
const P4_GATEWAY_CROW_EXCITE_SEQUENCE = "GetExcited"
const P4_GATEWAY_LENNY_SEQUENCES = {"start": "Blink", "talk": "Position", "rest": "Blink"}
const P4_GATEWAY_PROPS = [
	{"name": "frog", "sheet": P4_GATEWAY_FROG, "position": Vector2i(572, 417), "layer": P4_GATEWAY_ANIMAL_LAYER, "sequences": ["Animate"], "alternates": false, "once": true, "follows": true},
	{"name": "goat", "sheet": P4_GATEWAY_GOAT, "position": Vector2i(301, 29), "layer": P4_GATEWAY_GOAT_LAYER, "sequences": ["Animate"], "alternates": false, "once": true, "follows": true},
	{"name": "moose", "sheet": P4_GATEWAY_MOOSE, "position": Vector2i(67, 276), "layer": P4_GATEWAY_ANIMAL_LAYER, "sequences": ["Animate"], "alternates": false, "once": true, "follows": true},
	{"name": "bird", "sheet": P4_GATEWAY_BIRD, "position": Vector2i(0, 0), "layer": P4_GATEWAY_ANIMAL_LAYER, "sequences": ["bird"], "alternates": false, "once": true, "region": Rect2i(10, 270, 50, 50)},
	{"name": "squirrel", "sheet": P4_GATEWAY_SQUIRREL, "position": Vector2i(676, 333), "layer": P4_GATEWAY_ANIMAL_LAYER, "sequences": ["Animate"], "alternates": false, "once": true, "region": Rect2i(580, 200, 59, 80)},
]
const P3_GATEWAY_CROW = "Path3B:1"
const P3_GATEWAY_FROG = "Path3B:2"
const P3_GATEWAY_MAT = "Path3B:3"
const P3_GATEWAY_PILES = "Path3B:4"
const P3_GATEWAY_ROPE = "Path3B:5"
const P3_GATEWAY_SLATS = "Path3B:6"
const P3_GATEWAY_LENNY = "Path3B:7"
const P3_GATEWAY_SQUIRREL = "Path3B:8"
const P3_GATEWAY_TURTLE = "Path3B:9"
const P3_GATEWAY_CROW_FIRST_SOUND = "Path3B:100001"
const P3_GATEWAY_CROW_GOAL_SOUND = "Path3B:100002"
const P3_GATEWAY_CROW_RIGHT_SOUND = "Path3B:100003"
const P3_GATEWAY_CROW_TOO_MANY_SOUND = "Path3B:100004"
const P3_GATEWAY_CROW_TOO_FEW_SOUND = "Path3B:100005"
const P3_GATEWAY_CROW_HELP_SOUND = "Path3B:100006"
const P3_GATEWAY_MAT_GOAL_SOUND = "Path3B:100010"
const P3_GATEWAY_MAT_GO_ON_SOUND = "Path3B:100011"
const P3_GATEWAY_MAT_AFTER_SOUND = "Path3B:100013"
const P3_GATEWAY_MAT_HINT_SOUND = "Path3B:100016"
const P3_GATEWAY_FROG_SOUND = "Path3B:100009"
const P3_GATEWAY_ROPE_SOUND = "Path3B:100019"
const P3_GATEWAY_SQUIRREL_SOUNDS = ["Path3B:100020", "Path3B:100021", "Path3B:100022"]
const P3_GATEWAY_TURTLE_SOUND = "Path3B:100023"
const P3_GATEWAY_MAT_POSITION = Vector2i(602, 385)
const P3_GATEWAY_CROW_POSITION = Vector2i(132, 101)
const P3_GATEWAY_LENNY_POSITION = Vector2i(545, 13)
const P3_GATEWAY_PILE_POSITIONS = [Vector2i(-20, 240), Vector2i(-40, 310), Vector2i(-60, 380)]
const P3_GATEWAY_CARD_POSITIONS = [Vector2i(120, 254), Vector2i(110, 323), Vector2i(100, 390)]
const P3_GATEWAY_PILE_RAISED_Y = 150
const P3_GATEWAY_BACK_REGION = Rect2i(200, 410, 439, 50)
const P3_GATEWAY_FORWARD_REGION = Rect2i(400, 60, 170, 100)
const P3_GATEWAY_BOARD_LAYER = 10
const P3_GATEWAY_PILE_LAYER = 20
const P3_GATEWAY_CARD_LAYER = 23
const P3_GATEWAY_LENNY_LAYER = 30
const P3_GATEWAY_CROW_LAYER = 40
const P3_GATEWAY_MAT_LAYER = 50
const P3_GATEWAY_DUST_LAYER = 60
const P3_GATEWAY_DUST_SEQUENCE = "Dust2"
const P3_GATEWAY_MAT_SEQUENCES = {"enter": "Enter", "start_talk": "StartTalk", "talk": "Talk", "end_talk": "EndTalk", "rest": "EndTalk", "idle": "TailWag", "back": "GotoP3a", "forward": "GotoP3c"}
const P3_GATEWAY_CROW_SEQUENCES = {"talk": "Talk", "rest": "Idle", "look": "Look", "cheer": "Excited", "scold": "SayWrong", "leave": "FlyAway"}
const P3_GATEWAY_LENNY_SEQUENCES = {"start": "StartTalk", "talk": "Talk", "rest": "Idle"}
const P3_GATEWAY_PROPS = [
	{"name": "turtle", "sheet": P3_GATEWAY_TURTLE, "position": Vector2i(541, 205), "layer": 30, "sequences": ["Animate"], "alternates": false, "once": true, "follows": true},
	{"name": "rope", "sheet": P3_GATEWAY_ROPE, "position": Vector2i(399, 0), "layer": 30, "sequences": ["Animate"], "alternates": false, "once": true, "follows": true},
	{"name": "frog", "sheet": P3_GATEWAY_FROG, "position": Vector2i(100, 211), "layer": 30, "sequences": ["Animate"], "alternates": false, "once": true, "follows": true},
	{"name": "squirrel", "sheet": P3_GATEWAY_SQUIRREL, "position": Vector2i(614, 333), "layer": 30, "sequences": ["Click1", "Click2", "Click3"], "alternates": true, "once": true, "follows": true},
]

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
const P4_ENTRANCE_BABY_CUT = "Path4C:1"
const P4_ENTRANCE_BABY_LEAVES_EAST = "Path4C:2"
const P4_ENTRANCE_BABY_GREETS = "Path4C:3"
const P4_ENTRANCE_BABY_WALKS_OFF = "Path4C:4"
const P4_ENTRANCE_BABY_STANDS = "Path4C:5"
const P4_ENTRANCE_BEE_ONE = "Path4C:6"
const P4_ENTRANCE_BEE_TWO = "Path4C:7"
const P4_ENTRANCE_EASEL = "Path4C:10"
const P4_ENTRANCE_EGG = "Path4C:11"
const P4_ENTRANCE_FLOWERS_ONE = "Path4C:13"
const P4_ENTRANCE_FLOWERS_TWO = "Path4C:14"
const P4_ENTRANCE_MAILBOX = "Path4C:15"
const P4_ENTRANCE_MAT = "Path4C:16"
const P4_ENTRANCE_MAT_LEAVES = "Path4C:17"
const P4_ENTRANCE_MAT_CUT = "Path4C:18"
const P4_ENTRANCE_MAT_GREETS = "Path4C:19"
const P4_ENTRANCE_MAT_AFTER_CUTS = "Path4C:20"
const P4_ENTRANCE_MAT_STANDS = "Path4C:21"
const P4_ENTRANCE_LENNY = "Path4C:22"
const P4_ENTRANCE_CUT_ONE_BACKGROUND = "Path4C:200001"
const P4_ENTRANCE_CUT_TWO_BACKGROUND = "Path4C:200002"
const P4_ENTRANCE_MAIN_BACKGROUND = "Path4C:200003"
const P4_ENTRANCE_MUSIC_SOUND = "Path4C:100030"
const P4_ENTRANCE_MAT_GREETING_ONE_SOUND = "Path4C:100019"
const P4_ENTRANCE_MAT_GREETING_TWO_SOUND = "Path4C:100020"
const P4_ENTRANCE_MAT_CUT_SOUND = "Path4C:100021"
const P4_ENTRANCE_MAT_AFTER_CUTS_SOUND = "Path4C:100022"
const P4_ENTRANCE_MAT_LATER_SOUND = "Path4C:100023"
const P4_ENTRANCE_MAT_CLICK_SOUND = "Path4C:100025"
const P4_ENTRANCE_MAT_CLICK_FULL_SOUND = "Path4C:100026"
const P4_ENTRANCE_MAT_CLICK_SITE_SOUND = "Path4C:100028"
const P4_ENTRANCE_MAT_EASEL_SOUND = "Path4C:100029"
const P4_ENTRANCE_BABY_GREETING_ONE_SOUND = "Path4C:100004"
const P4_ENTRANCE_BABY_GREETING_TWO_SOUND = "Path4C:100005"
const P4_ENTRANCE_BABY_CUT_ONE_SOUND = "Path4C:100006"
const P4_ENTRANCE_BABY_CUT_TWO_SOUND = "Path4C:100007"
const P4_ENTRANCE_BABY_CUT_THREE_SOUND = "Path4C:100008"
const P4_ENTRANCE_BABY_WALKS_OFF_SOUND = "Path4C:100009"
const P4_ENTRANCE_BABY_LATER_SOUND = "Path4C:100010"
const P4_ENTRANCE_BABY_CLICK_SOUND = "Path4C:100012"
const P4_ENTRANCE_BABY_CLICK_FULL_SOUND = "Path4C:100013"
const P4_ENTRANCE_BABY_LEAVES_EAST_SOUND = "Path4C:100015"
const P4_ENTRANCE_BEE_SOUND = "Path4C:100001"
const P4_ENTRANCE_EGG_SOUND = "Path4C:100016"
const P4_ENTRANCE_FLOWERS_SOUND = "Path4C:100017"
const P4_ENTRANCE_MAILBOX_SOUND = "Path4C:100018"
const P4_ENTRANCE_CAMPSITE_REGION = Rect2i(30, 210, 170, 120)
const P4_ENTRANCE_SITE_REGION = Rect2i(505, 90, 134, 290)
const P4_ENTRANCE_PROPS = [
	{"name": "bee", "sheet": P4_ENTRANCE_BEE_ONE, "layer": 8, "sequence": "Animate", "alternates": [{"sheet": P4_ENTRANCE_BEE_TWO, "sequence": "Animate", "layer": 9}]},
	{"name": "egg", "sheet": P4_ENTRANCE_EGG, "layer": 10, "sequence": "Animate"},
	{"name": "flowers", "sheet": P4_ENTRANCE_FLOWERS_ONE, "layer": 10, "sequence": "Animate", "alternates": [{"sheet": P4_ENTRANCE_FLOWERS_TWO, "sequence": "Annimate"}]},
]
const P4_ENTRANCE_MAILBOX_STILL_SEQUENCE = "Posistion"
const P4_ENTRANCE_DEFAULT_LAYER = 10
const P4_ENTRANCE_MAILBOX_LAYER = 8
const P4_ENTRANCE_LEAVING_LAYER = 9
const P4_ENTRANCE_BABY_LAYER = 9
const P4_ENTRANCE_MAT_STANDS_LAYER = 11
const P4_ENTRANCE_FRONT_LAYER = 12
const P3_ENTRANCE_ANTS = "Path3C:1"
const P3_ENTRANCE_BABS_INTRO = "Path3C:2"
const P3_ENTRANCE_BABS_STANDS = "Path3C:4"
const P3_ENTRANCE_BABS_WALKS_OFF = "Path3C:5"
const P3_ENTRANCE_BABS_TALKS = "Path3C:6"
const P3_ENTRANCE_BABS_CUT = "Path3C:9"
const P3_ENTRANCE_BASKET = "Path3C:10"
const P3_ENTRANCE_BEETLES = "Path3C:11"
const P3_ENTRANCE_BOOK = "Path3C:12"
const P3_ENTRANCE_FROG = "Path3C:14"
const P3_ENTRANCE_MAT = "Path3C:15"
const P3_ENTRANCE_MAT_SPEAKS = "Path3C:16"
const P3_ENTRANCE_MAT_LEAVES = "Path3C:18"
const P3_ENTRANCE_MAT_STANDS = "Path3C:19"
const P3_ENTRANCE_MAT_CUT = "Path3C:22"
const P3_ENTRANCE_MUSHROOM = "Path3C:23"
const P3_ENTRANCE_NEST = "Path3C:24"
const P3_ENTRANCE_LENNY = "Path3C:25"
const P3_ENTRANCE_CUT_ONE_BACKGROUND = "Path3C:200001"
const P3_ENTRANCE_CUT_TWO_BACKGROUND = "Path3C:200002"
const P3_ENTRANCE_MAIN_BACKGROUND = "Path3C:200003"
const P3_ENTRANCE_MUSIC_SOUND = "Path3C:100024"
const P3_ENTRANCE_BABS_GREETING_SOUND = "Path3C:100003"
const P3_ENTRANCE_BABS_CUT_SOUND = "Path3C:100004"
const P3_ENTRANCE_BABS_GOODBYE_SOUND = "Path3C:100005"
const P3_ENTRANCE_BABS_WELCOME_SOUND = "Path3C:100008"
const P3_ENTRANCE_BABS_LATE_SOUND = "Path3C:100009"
const P3_ENTRANCE_BABS_CLICK_SOUND = "Path3C:100010"
const P3_ENTRANCE_BABS_WALKS_OFF_SOUND = "Path3C:100012"
const P3_ENTRANCE_MAT_GREETING_SOUND = "Path3C:100014"
const P3_ENTRANCE_MAT_CUT_SOUND = "Path3C:100015"
const P3_ENTRANCE_MAT_WELCOME_SOUND = "Path3C:100016"
const P3_ENTRANCE_MAT_YUP_SOUND = "Path3C:100017"
const P3_ENTRANCE_MAT_CLICK_SOUND = "Path3C:100019"
const P3_ENTRANCE_MAT_CLICK_SITE_SOUND = "Path3C:100021"
const P3_ENTRANCE_MAT_BOOK_SOUND = "Path3C:100022"
const P3_ENTRANCE_MAT_CLICK_FULL_SOUND = "Path3C:100023"
const P3_ENTRANCE_CAMPSITE_REGION = Rect2i(0, 220, 150, 150)
const P3_ENTRANCE_SITE_REGION = Rect2i(500, 330, 139, 105)
const P3_ENTRANCE_PROPS = [
	{"name": "frog", "sheet": P3_ENTRANCE_FROG, "layer": 12, "sequence": "Frog"},
	{"name": "ants", "sheet": P3_ENTRANCE_ANTS, "layer": 10, "sequence": "Ants"},
	{"name": "beetles", "sheet": P3_ENTRANCE_BEETLES, "layer": 10, "sequence": "Beetles"},
	{"name": "mushroom", "sheet": P3_ENTRANCE_MUSHROOM, "layer": 12, "sequence": "Mushroom"},
	{"name": "nest", "sheet": P3_ENTRANCE_NEST, "layer": 11, "sequence": "Nest"},
]
const P3_ENTRANCE_IDLE_PROPS = ["beetles", "ants", "frog", "mushroom"]
const P3_ENTRANCE_DEFAULT_LAYER = 10
const P3_ENTRANCE_BABS_LAYER = 11
const P3_ENTRANCE_LENNY_LAYER = 12
const P3_ENTRANCE_BABS4_BASKET_PLACEMENT = 25
const P3_ENTRANCE_BABS11_BASKET_PLACEMENT = 11
const P2_ENTRANCE_BROOM = "Path2C:1"
const P2_ENTRANCE_COATS = "Path2C:2"
const P2_ENTRANCE_LAMP = "Path2C:3"
const P2_ENTRANCE_LENNY = "Path2C:4"
const P2_ENTRANCE_MAT = "Path2C:5"
const P2_ENTRANCE_MAT_LEAVES = "Path2C:6"
const P2_ENTRANCE_MAT_CUT = "Path2C:7"
const P2_ENTRANCE_PICKLES = "Path2C:8"
const P2_ENTRANCE_PIERRE_GREETS = "Path2C:9"
const P2_ENTRANCE_PIERRE_WALKS_OFF = "Path2C:10"
const P2_ENTRANCE_PIERRE = "Path2C:11"
const P2_ENTRANCE_PIERRE_SITE_EXIT = "Path2C:13"
const P2_ENTRANCE_PIERRE_CUT = "Path2C:14"
const P2_ENTRANCE_PIERRE_IDLE = "Path2C:15"
const P2_ENTRANCE_RUG_ONE = "Path2C:16"
const P2_ENTRANCE_RUG_TWO = "Path2C:17"
const P2_ENTRANCE_SCREEN = "Path2C:18"
const P2_ENTRANCE_CUT_ONE_BACKGROUND = "Path2C:200001"
const P2_ENTRANCE_CUT_TWO_BACKGROUND = "Path2C:200002"
const P2_ENTRANCE_MAIN_BACKGROUND = "Path2C:200003"
const P2_ENTRANCE_MUSIC_SOUND = "Path2C:100012"
const P2_ENTRANCE_MAT_GREETING_SOUND = "Path2C:100005"
const P2_ENTRANCE_MAT_CUT_SOUND = "Path2C:100006"
const P2_ENTRANCE_MAT_CLICK_SOUND = "Path2C:100007"
const P2_ENTRANCE_MAT_CLICK_SITE_SOUND = "Path2C:100008"
const P2_ENTRANCE_MAT_BYE_SOUND = "Path2C:100009"
const P2_ENTRANCE_MAT_SCREEN_SOUND = "Path2C:100010"
const P2_ENTRANCE_MAT_CLICK_FULL_SOUND = "Path2C:100011"
const P2_ENTRANCE_PIERRE_GREETING_ONE_SOUND = "Path2C:100014"
const P2_ENTRANCE_PIERRE_GREETING_TWO_SOUND = "Path2C:100015"
const P2_ENTRANCE_PIERRE_CUT_SOUND = "Path2C:100016"
const P2_ENTRANCE_PIERRE_WELCOME_SOUND = "Path2C:100018"
const P2_ENTRANCE_PIERRE_CLICK_SOUND = "Path2C:100020"
const P2_ENTRANCE_PIERRE_BYE_SOUND = "Path2C:100021"
const P2_ENTRANCE_CAMPSITE_REGION = Rect2i(515, 50, 125, 260)
const P2_ENTRANCE_SITE_REGION = Rect2i(0, 70, 80, 215)
const P2_ENTRANCE_PROPS = [
	{"name": "broom", "sheet": P2_ENTRANCE_BROOM, "layer": 100, "sequence": "Sweep"},
	{"name": "coats", "sheet": P2_ENTRANCE_COATS, "layer": 100, "sequence": "Coats"},
	{"name": "lamp", "sheet": P2_ENTRANCE_LAMP, "layer": 100, "sequence": "Lamp"},
	{"name": "pickles", "sheet": P2_ENTRANCE_PICKLES, "layer": 80, "sequence": "Pickles"},
	{"name": "rug", "sheet": P2_ENTRANCE_RUG_ONE, "layer": 100, "sequence": "Rug1", "alternates": [{"sheet": P2_ENTRANCE_RUG_TWO, "sequence": "Rug2"}]},
]
const P2_ENTRANCE_IDLE_PROPS = ["lamp", "coats", "rug", "pickles", "broom"]
const P2_ENTRANCE_SCREEN_LAYER = 102
const P2_ENTRANCE_PIERRE_LAYER = 101
const P2_ENTRANCE_MAT_LAYER = 90
const P2_ENTRANCE_DEFAULT_LAYER = 100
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
const P2_REACTION_LIBRARY = "Path2E"
const P2_REACTION_BACKGROUND = "Path2E:200001"
const P2_REACTION_BUBBLES = "Path2E:1"
const P2_REACTION_EXIT = "Path2E:2"
const P2_REACTION_LIGHT = "Path2E:3"
const P2_REACTION_PIE = "Path2E:4"
const P2_REACTION_READER = "Path2E:5"
const P2_REACTION_SCREEN = "Path2E:6"
const P2_REACTION_STORY_SHEETS = [P2_REACTION_PIE, P2_REACTION_BUBBLES]
const P2_REACTION_MUSIC_SOUND = "Path2E:100001"
const P2_REACTION_INTRO_SOUND = "Path2E:100002"
const P2_REACTION_INTRO_AGAIN_SOUND = "Path2E:100003"
const P2_REACTION_PAGE_SOUND = "Path2E:100049"
const P2_REACTION_ENDING_RECTS = [Rect2i(128, 41, 140, 211), Rect2i(275, 41, 137, 211), Rect2i(421, 41, 152, 211)]
const P2_REACTION_NEXT_RECTS = [Rect2i(130, 46, 219, 225), Rect2i(358, 46, 219, 225)]
const P2_REACTION_PICTURE_POSITION = Vector2i(112, 33)
const P2_REACTION_READER_POSITION = Vector2i(4, 49)
const P2_REACTION_FLASH_MILLISECONDS = [10500, 12500, 13000, 15000]
const P2_REACTION_AUTO_MILLISECONDS = 500
const P2_REACTION_PICTURE_LAYER = 95
const P2_REACTION_SCREEN_LAYER = 100
const P2_REACTION_READER_LAYER = 90
const P2_REACTION_DEFAULT_LAYER = 100
const P2_REACTION_CLICK = 0
const P2_REACTION_AUTO = 1
const P2_REACTION_ENDINGS = 2
const P2_REACTION_NEXT = 3
const P2_REACTION_STORY_RECORDS = [
	[
		[[0, 100007, P2_REACTION_CLICK], [1, 100008, P2_REACTION_CLICK], [-1, 100009, P2_REACTION_AUTO], [2, 100010, P2_REACTION_AUTO], [3, 100011, P2_REACTION_AUTO], [4, 100012, P2_REACTION_AUTO], [4, 100013, P2_REACTION_ENDINGS]],
		[[1, 100014, P2_REACTION_CLICK], [5, 100015, P2_REACTION_CLICK], [6, 100016, P2_REACTION_CLICK], [7, 100017, P2_REACTION_CLICK], [-1, 100004, P2_REACTION_AUTO], [17, 100005, P2_REACTION_AUTO], [18, 100006, P2_REACTION_NEXT]],
		[[1, 100014, P2_REACTION_CLICK], [8, 100018, P2_REACTION_CLICK], [9, 100019, P2_REACTION_CLICK], [10, 100020, P2_REACTION_CLICK], [15, 100021, P2_REACTION_CLICK], [-1, 100004, P2_REACTION_AUTO], [17, 100005, P2_REACTION_AUTO], [18, 100006, P2_REACTION_NEXT]],
		[[1, 100014, P2_REACTION_CLICK], [11, 100022, P2_REACTION_CLICK], [12, 100023, P2_REACTION_CLICK], [13, 100024, P2_REACTION_CLICK], [14, 100025, P2_REACTION_CLICK], [16, 100026, P2_REACTION_CLICK], [-1, 100004, P2_REACTION_AUTO], [17, 100005, P2_REACTION_AUTO], [18, 100006, P2_REACTION_NEXT]],
	],
	[
		[[0, 100027, P2_REACTION_CLICK], [1, 100028, P2_REACTION_CLICK], [2, 100029, P2_REACTION_CLICK], [3, 100030, P2_REACTION_CLICK], [4, 100031, P2_REACTION_CLICK], [5, 100032, P2_REACTION_CLICK], [-1, 100009, P2_REACTION_AUTO], [6, 100033, P2_REACTION_AUTO], [7, 100034, P2_REACTION_AUTO], [8, 100035, P2_REACTION_AUTO], [8, 100013, P2_REACTION_ENDINGS]],
		[[5, 100036, P2_REACTION_CLICK], [9, 100037, P2_REACTION_CLICK], [10, 100038, P2_REACTION_CLICK], [-1, 100004, P2_REACTION_AUTO], [21, 100005, P2_REACTION_AUTO], [22, 100006, P2_REACTION_NEXT]],
		[[5, 100036, P2_REACTION_CLICK], [11, 100039, P2_REACTION_CLICK], [12, 100040, P2_REACTION_CLICK], [13, 100041, P2_REACTION_CLICK], [14, 100042, P2_REACTION_CLICK], [-1, 100004, P2_REACTION_AUTO], [21, 100005, P2_REACTION_AUTO], [22, 100006, P2_REACTION_NEXT]],
		[[5, 100036, P2_REACTION_CLICK], [15, 100043, P2_REACTION_CLICK], [16, 100044, P2_REACTION_CLICK], [17, 100045, P2_REACTION_CLICK], [18, 100046, P2_REACTION_CLICK], [19, 100047, P2_REACTION_CLICK], [20, 100048, P2_REACTION_CLICK], [-1, 100004, P2_REACTION_AUTO], [21, 100005, P2_REACTION_AUTO], [22, 100006, P2_REACTION_NEXT]],
	],
]

const CANOE_MATCH_BACKGROUND = "Path1D:200001"
const CANOE_MATCH_REWARD_BACKGROUND = "Path1D:200002"
const CANOE_MATCH_TARPS = "Path1D:22"
const CANOE_MATCH_MATTIE = "Path1D:11"
const CANOE_MATCH_READER = "Path1D:18"
const CANOE_MATCH_LIST = "Path1D:10"
const CANOE_MATCH_ITEMS = "Path1D:9"
const CANOE_MATCH_POEM = "Path1D:16"
const CANOE_MATCH_GOPHER = "Path1D:4"
const CANOE_MATCH_GOPHER_EXITS = ["Path1D:5", "Path1D:6", "Path1D:7"]
const CANOE_MATCH_OWL = "Path1D:15"
const CANOE_MATCH_MOUTH = "Path1D:12"
const CANOE_MATCH_SHAPES = "Path1D:21"
const CANOE_MATCH_OBJECTS = "Path1D:13"
const CANOE_MATCH_LETTERS = ["Path1D:19", "Path1D:1", "Path1D:23"]
const CANOE_MATCH_WORDS = ["Path1D:20", "Path1D:2", "Path1D:24"]
const CANOE_MATCH_NUMBERS = ["Path1D:14", "Path1D:8", "Path1D:17"]
const CANOE_MATCH_MUSIC = "Path1D:100274"
const CANOE_MATCH_TARP_SOUND = "Path1D:100319"
const CANOE_MATCH_CORRECT_SOUNDS = ["Path1D:100275", "Path1D:100276", "Path1D:100277"]
const CANOE_MATCH_EFFECT_SOUND = "Path1D:100318"
const CANOE_MATCH_ROUND_SOUNDS = ["Path1D:100288", "Path1D:100289", "Path1D:100290"]
const CANOE_MATCH_EXCITED_SOUNDS = ["Path1D:100283", "Path1D:100284", "Path1D:100285"]
const CANOE_MATCH_SHAPE_HINT_SOUND = "Path1D:100282"
const CANOE_MATCH_OBJECT_HINT_SOUND = "Path1D:100281"
const CANOE_MATCH_MATTIE_CLICK_SOUNDS = ["Path1D:100255", "Path1D:100257"]
const CANOE_MATCH_READER_CLICK_SOUND = "Path1D:100280"
const CANOE_MATCH_INTRO_MATTIE_SOUND = "Path1D:100254"
const CANOE_MATCH_INTRO_READER_SOUNDS = ["Path1D:100278", "Path1D:100279"]
const CANOE_MATCH_SUPPLY_FIRST_READER_SOUNDS = ["Path1D:100291", "Path1D:100292", "Path1D:100293"]
const CANOE_MATCH_SUPPLY_FIRST_MATTIE_SOUNDS = ["Path1D:100260", "Path1D:100261"]
const CANOE_MATCH_SUPPLY_READER_SOUNDS = ["Path1D:100302", "Path1D:100303", "Path1D:100304", "Path1D:100305", "Path1D:100306", "Path1D:100307", "Path1D:100308", "Path1D:100309", "Path1D:100315", "Path1D:100316", "Path1D:100317"]
const CANOE_MATCH_SUPPLY_MATTIE_SOUNDS = ["Path1D:100262", "Path1D:100263", "Path1D:100265", "Path1D:100266", "Path1D:100267", "Path1D:100268", "Path1D:100269", "Path1D:100270", "Path1D:100271", "Path1D:100272", "Path1D:100273"]
const CANOE_MATCH_LEVEL_EXIT_SOUND = "Path1D:100264"
const CANOE_MATCH_LIBRARY = "Path1D"
const CANOE_MATCH_ACT_SOUND_SHAPES = 100001
const CANOE_MATCH_ACT_SOUND_LETTERS = 100049
const CANOE_MATCH_ACT_SOUND_LOUD_LETTERS = 100075
const CANOE_MATCH_ACT_SOUND_WORDS = 100101
const CANOE_MATCH_ACT_SOUND_NUMBERS = 100126
const CANOE_MATCH_ACT_SOUND_OBJECTS = 100225
const CANOE_MATCH_LIST_POSITION = Vector2i(54, 89)
const CANOE_MATCH_POEM_POSITION = Vector2i(545, 403)
const CANOE_MATCH_BACK_REGION = Rect2i(0, 420, 175, 40)
const CANOE_MATCH_GIGGLE_REGION = Rect2i(486, 412, 39, 19)
const CANOE_MATCH_NUMBER_DROP = 7
const CANOE_MATCH_TARP_LAYER = 20
const CANOE_MATCH_CHARACTER_LAYER = 10
const CANOE_MATCH_PROP_LAYER = 6
const CANOE_MATCH_REWARD_LAYER = 30
const CANOE_MATCH_GOPHER_ITEM_FRAME = 19
const CANOE_MATCH_OWL_MILLISECONDS = 30000
const CANOE_MATCH_BACK_PICTURE_LAYER = 2
const CANOE_MATCH_FRONT_PICTURE_LAYER = 3
const CANOE_MATCH_IDLE_MILLISECONDS = 13000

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
const CLOSING_INDEXED_BACKGROUNDS = ["Closing:200018", "Closing:200016", "Closing:200022", "Closing:200001", "Closing:200020", "Closing:200019", "Closing:200002", "Closing:200017", "Closing:200021", "Closing:200003"]
const CLOSING_BACKDROP_NIGHT = 0
const CLOSING_BACKDROP_FAR = 1
const CLOSING_BACKDROP_SPOT = 2
const CLOSING_BACKDROP_BABS = 3
const CLOSING_BACKDROP_READER = 4
const CLOSING_BACKDROP_PIERRE = 5
const CLOSING_BACKDROP_BABY_BEAR = 6
const CLOSING_BACKDROP_MATTIE = 7
const CLOSING_BACKDROP_SPIKE = 8
const CLOSING_BACKDROP_CERTIFICATE = 9
const CLOSING_CRICKETS_INDEX = 7
const CLOSING_CERT_INDEX = 6
const CLOSING_OPENING_CLIP_EVEN = 19
const CLOSING_OPENING_CLIP_ODD = 20
const CLOSING_KID_REPLY_INDEXES = [32, 37, 46, 31]
const CLOSING_SPIKE_CLIP_INDEXES = [34, 40, 35, 41, 47]
const CLOSING_CREDIT_PAGE_MS = 5000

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

static func reaction_stories() -> Array:
	return P2_REACTION_STORY_RECORDS.map(func(story): return story.map(func(chain): return chain.map(func(record): return [record[0], key(P2_REACTION_LIBRARY, record[1]), record[2]])))

static func path_library(path_number: int, letter_index: int) -> String:
	return PATH_LIBRARY_PREFIX + str(path_number) + PATH_LIBRARY_LETTERS[letter_index]

static func trail_background(path_number: int) -> String:
	return key(path_library(path_number, 0), TRAIL_BACKGROUND_NUMBER)

static func trail_sheet(path_number: int) -> String:
	return key(path_library(path_number, 0), TRAIL_SHEET_NUMBER)

static func trail_music(path_number: int) -> String:
	return key(path_library(path_number, 0), TRAIL_MUSIC_NUMBER)

static func trail_walk_sequence(path_number: int) -> String:
	match path_number:
		PathNumber.TWO:
			return P2_TRAIL_WALK_SEQUENCE
		PathNumber.FOUR:
			return P4_TRAIL_WALK_SEQUENCE
		PathNumber.FIVE:
			return P5_TRAIL_WALK_SEQUENCE
	return TRAIL_WALK_SEQUENCE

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

const SCRAPBOOK_LIBRARY = "Path3E"
const SCRAPBOOK_CLIPART = "Path3E:1"
const SCRAPBOOK_EXIT = "Path3E:2"
const SCRAPBOOK_HIGHLIGHTS = "Path3E:4"
const SCRAPBOOK_LEAVES = "Path3E:5"
const SCRAPBOOK_PRINT = "Path3E:6"
const SCRAPBOOK_READER = "Path3E:7"
const SCRAPBOOK_SQUIRREL = "Path3E:9"
const SCRAPBOOK_SUN = "Path3E:11"
const SCRAPBOOK_WATER = "Path3E:12"
const SCRAPBOOK_BACKGROUNDS = ["Path3E:200003", "Path3E:200001", "Path3E:200004", "Path3E:200002"]
const SCRAPBOOK_ANIMATIONS = ["Path3E:10", "Path3E:3", "Path3E:13", "Path3E:8"]
const SCRAPBOOK_SEASON_SOUNDS = ["Path3E:100005", "Path3E:100008", "Path3E:100006", "Path3E:100007"]
const SCRAPBOOK_MUSIC = "Path3E:100010"
const SCRAPBOOK_INTRO_SOUNDS = ["Path3E:100001", "Path3E:100002", "Path3E:100003", "Path3E:100004"]
const SCRAPBOOK_INTRO_SEQUENCES = ["Unhighlight", "SeasonHighlight", "ItemsHighlight", "ExitHighlight"]
const SCRAPBOOK_HIGHLIGHT_REST_SEQUENCE = "Unhighlight"
const SCRAPBOOK_ANIMATE_SEQUENCE = "Animate"
const SCRAPBOOK_READER_SEQUENCES = ["Summer", "Fall", "Winter", "Spring"]
const SCRAPBOOK_READER_POSITIONS = [Vector2i(32, 95), Vector2i(32, 95), Vector2i(31, 95), Vector2i(32, 95)]
const SCRAPBOOK_EXIT_POSITION = Vector2i(525, 389)
const SCRAPBOOK_PRINT_POSITION = Vector2i(525, 318)
const SCRAPBOOK_SEASON_RECTS = [Rect2i(496, 154, 143, 78), Rect2i(496, 232, 143, 78), Rect2i(496, 0, 143, 76), Rect2i(496, 76, 143, 78)]
const SCRAPBOOK_TRAY_POSITIONS = [
	[Vector2i(2, 330), Vector2i(113, 397), Vector2i(134, 319), Vector2i(209, 333), Vector2i(246, 327), Vector2i(289, 323), Vector2i(218, 378), Vector2i(321, 392), Vector2i(353, 326), Vector2i(421, 315)],
	[Vector2i(3, 328), Vector2i(97, 318), Vector2i(117, 342), Vector2i(208, 337), Vector2i(241, 315), Vector2i(280, 313), Vector2i(231, 378), Vector2i(317, 372), Vector2i(356, 321)],
	[Vector2i(8, 335), Vector2i(140, 380), Vector2i(121, 319), Vector2i(234, 323), Vector2i(191, 373), Vector2i(307, 380), Vector2i(299, 348), Vector2i(323, 318), Vector2i(360, 320), Vector2i(408, 331)],
	[Vector2i(12, 331), Vector2i(92, 322), Vector2i(171, 316), Vector2i(217, 319), Vector2i(249, 317), Vector2i(184, 390), Vector2i(258, 376), Vector2i(299, 318), Vector2i(361, 346), Vector2i(438, 317)],
]
const SCRAPBOOK_FIRST_CELS = [20, 30, 0, 10]
const SCRAPBOOK_CEL_COUNTS = [10, 9, 10, 10]
const SCRAPBOOK_MONTH_BASES = [3, 6, 9, 0]
const SCRAPBOOK_MONTH_SOUND_BASE = 100010
const SCRAPBOOK_DROP_SOUND_BASE = 100032
const SCRAPBOOK_TITLE_KEYS = ["scrapbook_season_summer", "scrapbook_season_autumn", "scrapbook_season_winter", "scrapbook_season_spring"]
const UI_SCRAPBOOK_PRINT_TITLE = "scrapbook_print_title"
const SCRAPBOOK_PRINT_RECT = Rect2i(0, 0, 495, 309)
const SCRAPBOOK_IDLE_MILLISECONDS = 10000
const SCRAPBOOK_DRAG_DISTANCE = 24
const SCRAPBOOK_LAYER = 10
const SCRAPBOOK_BUTTON_LAYER = 11
const SCRAPBOOK_HIGHLIGHT_LAYER = 15
const SCRAPBOOK_HELD_LAYER = 14

const NUMBER_LUMBER_BACKGROUND = "Path3D:200002"
const NUMBER_LUMBER_CUT_BACKGROUND = "Path3D:200001"
const NUMBER_LUMBER_BASKET = "Path3D:1"
const NUMBER_LUMBER_BEAVER = "Path3D:2"
const NUMBER_LUMBER_BEAVER_JUMP = "Path3D:3"
const NUMBER_LUMBER_BEAVER_LOG = "Path3D:4"
const NUMBER_LUMBER_EYES = "Path3D:5"
const NUMBER_LUMBER_GOPHER = "Path3D:6"
const NUMBER_LUMBER_GRASS = "Path3D:7"
const NUMBER_LUMBER_GRID = "Path3D:8"
const NUMBER_LUMBER_ITEMS = "Path3D:9"
const NUMBER_LUMBER_JETSKI = "Path3D:10"
const NUMBER_LUMBER_LEVEL_SIGN = "Path3D:11"
const NUMBER_LUMBER_LOGS = "Path3D:12"
const NUMBER_LUMBER_MATTIE = "Path3D:13"
const NUMBER_LUMBER_MOUTH = "Path3D:14"
const NUMBER_LUMBER_OWL = "Path3D:15"
const NUMBER_LUMBER_RIPPLES = "Path3D:16"
const NUMBER_LUMBER_ROCKS = "Path3D:17"
const NUMBER_LUMBER_SPECIAL_ITEM = "Path3D:18"
const NUMBER_LUMBER_SPINNER = "Path3D:19"
const NUMBER_LUMBER_TURTLE = "Path3D:20"
const NUMBER_LUMBER_MUSIC = "Path3D:100092"
const NUMBER_LUMBER_BUBBLES_SOUND = "Path3D:100004"
const NUMBER_LUMBER_BABS_FIRST_SOUNDS = ["Path3D:100005", "Path3D:100007"]
const NUMBER_LUMBER_BABS_WADE_SOUND = "Path3D:100008"
const NUMBER_LUMBER_COUNT_SOUNDS = ["Path3D:100010", "Path3D:100011", "Path3D:100012", "Path3D:100013", "Path3D:100014", "Path3D:100015"]
const NUMBER_LUMBER_REWARD_SOUNDS = ["Path3D:100029", "Path3D:100030", "Path3D:100031", "Path3D:100032", "Path3D:100033", "Path3D:100034", "Path3D:100035", "Path3D:100036", "Path3D:100037", "Path3D:100038", "Path3D:100039", "Path3D:100040"]
const NUMBER_LUMBER_CUT_SOUNDS = ["Path3D:100043", "Path3D:100044", "Path3D:100045"]
const NUMBER_LUMBER_MATTIE_FIRST_SOUNDS = ["Path3D:100059", "Path3D:100060"]
const NUMBER_LUMBER_MATTIE_LEVEL_SOUNDS = ["Path3D:100062", "Path3D:100063", "Path3D:100064"]
const NUMBER_LUMBER_MATTIE_CLICK_SOUND = "Path3D:100067"
const NUMBER_LUMBER_NUMBER_SOUNDS = ["Path3D:100068", "Path3D:100069", "Path3D:100070", "Path3D:100071", "Path3D:100072", "Path3D:100073"]
const NUMBER_LUMBER_MATTIE_REWARD_SOUNDS = ["Path3D:100076", "Path3D:100077", "Path3D:100078", "Path3D:100079", "Path3D:100080", "Path3D:100081", "Path3D:100082", "Path3D:100083", "Path3D:100084", "Path3D:100085", "Path3D:100086", "Path3D:100087", "Path3D:100088"]
const NUMBER_LUMBER_BACK_REGION = Rect2i(0, 370, 130, 90)
const NUMBER_LUMBER_GIGGLE_REGION = Rect2i(155, 415, 45, 15)
const NUMBER_LUMBER_GRID_POSITIONS = [Vector2i(122, 186), Vector2i(146, 125), Vector2i(161, 82)]
const NUMBER_LUMBER_GRID_SEQUENCES = ["Grid1", "Grid2", "Grid3"]
const NUMBER_LUMBER_RIPPLE_SEQUENCES = ["Animate", "Ripples2"]
const NUMBER_LUMBER_LEVEL_SIGN_POSITION = Vector2i(1, 97)
const NUMBER_LUMBER_DISC_POSITION = Vector2i(531, 310)
const NUMBER_LUMBER_DISC_FRAMES = [0, 5, 0, 16]
const NUMBER_LUMBER_SLICES = [
	{1: {"position": Vector2i(583, 311), "frame": 1}, 2: {"position": Vector2i(583, 362), "frame": 2}, 3: {"position": Vector2i(532, 362), "frame": 3}, 4: {"position": Vector2i(532, 311), "frame": 4}},
	{1: {"position": Vector2i(557, 311), "frame": 6}, 2: {"position": Vector2i(584, 319), "frame": 7}, 3: {"position": Vector2i(584, 362), "frame": 8}, 4: {"position": Vector2i(557, 362), "frame": 9}, 5: {"position": Vector2i(532, 362), "frame": 10}, 6: {"position": Vector2i(532, 319), "frame": 11}},
	{1: {"position": Vector2i(583, 311), "frame": 1}, 2: {"position": Vector2i(583, 362), "frame": 2}, 3: {"position": Vector2i(583, 362), "frame": 12}, 4: {"position": Vector2i(532, 362), "frame": 13}, 5: {"position": Vector2i(532, 311), "frame": 14}, 6: {"position": Vector2i(532, 311), "frame": 15}},
	{1: {"position": Vector2i(583, 311), "frame": 17}, 2: {"position": Vector2i(539, 362), "frame": 18}, 3: {"position": Vector2i(539, 362), "frame": 19}, 5: {"position": Vector2i(532, 311), "frame": 20}, 6: {"position": Vector2i(532, 311), "frame": 21}},
]
const NUMBER_LUMBER_RIDE_OFFSETS = {9: -2, 10: 10, 11: -2, 12: -2, 13: -8}
const NUMBER_LUMBER_RIDE_OFFSET_ROW_3 = -8
const NUMBER_LUMBER_RIDE_OFFSET_ROW_4 = -4
const NUMBER_LUMBER_RUN_ORIGINS_ROW_1 = [166, 160, 166, 162, 158]
const NUMBER_LUMBER_RIDE_HIDE_CELS = [79, 54]
const NUMBER_LUMBER_GRID_LAYERS = [4, 5, 6]
const NUMBER_LUMBER_RIPPLE_LAYER = 5
const NUMBER_LUMBER_SIGN_LAYER = 5
const NUMBER_LUMBER_PIECE_LAYER = 6
const NUMBER_LUMBER_GRASS_LAYER = 7
const NUMBER_LUMBER_BABS_LAYER = 8
const NUMBER_LUMBER_MATTIE_LAYER = 9
const NUMBER_LUMBER_BUTTON_LAYER = 10
const NUMBER_LUMBER_MOVING_LAYER = 10
const NUMBER_LUMBER_OWL_LAYER = 11
const NUMBER_LUMBER_ITEM_POSITIONS = [Vector2i(396, 322), Vector2i(396, 322), Vector2i(361, 322), Vector2i(375, 397), Vector2i(355, 363), Vector2i(355, 355), Vector2i(375, 384), Vector2i(375, 370), Vector2i(375, 370), Vector2i(358, 384), Vector2i(358, 367), Vector2i(358, 367), Vector2i(403, 340)]
const NUMBER_LUMBER_BONUS_FRAME = 12
const NUMBER_LUMBER_SPECIAL_ITEM_POSITION = Vector2i(0, 309)
const NUMBER_LUMBER_GOPHER_ITEM_CEL = 23
const NUMBER_LUMBER_GOPHER_HIDE_CEL = 32
const NUMBER_LUMBER_REWARD_ORDER = [0, 1, 2, 4, 5, 3, 6, 7, 8, 9, 10, 11]
const NUMBER_LUMBER_MATTIE_REWARD_ORDER = [0, 1, 2, 6, 5, 4, 7, 8, 9, 10, 11, 12]
const NUMBER_LUMBER_LEVEL_EXIT_SOUND = "Path3D:100079"
const NUMBER_LUMBER_MOUTH_POSITION = Vector2i(151, 165)
const NUMBER_LUMBER_EYES_POSITION = Vector2i(111, 88)

const PAINT_COLOR_NUMBERS = [1, 11, 12, 13, 14, 15, 16, 17, 18, 2, 3, 4, 5, 6, 7, 8, 9, 10]
const PAINT_FIRST_PICTURE_NUMBER = 22
const PAINT_ERASER = "Path4E:19"
const PAINT_EXIT = "Path4E:20"
const PAINT_LEFT = "Path4E:21"
const PAINT_PRINT = "Path4E:32"
const PAINT_RIGHT = "Path4E:33"
const PAINT_BACKGROUND = "Path4E:200001"
const PAINT_PALETTE = "Path4E:200001"
const PAINT_MUSIC = "Path4E:100007"
const PAINT_INTRO_SOUND_NUMBERS = [100001, 100002, 100003, 100004, 100005, 100006]
const PAINT_LIBRARY = "Path4E"
const PAINT_EFFECT_SOUND_BASE = 100007
const PAINT_COLOR_INDICES = [215, 216, 217, 218, 219, 220, 221, 222, 223, 224, 225, 226, 227, 228, 229, 10, 230, 214]
const PAINT_COLOR_COLUMNS = [450, 509, 568]
const PAINT_COLOR_ROWS = [16, 62, 108, 154, 200, 246]
const PAINT_PICTURE_POSITION = Vector2i(11, 7)
const PAINT_ERASER_POSITION = Vector2i(490, 315)
const PAINT_EXIT_POSITION = Vector2i(538, 389)
const PAINT_PRINT_POSITION = Vector2i(445, 389)
const PAINT_LEFT_POSITION = Vector2i(11, 385)
const PAINT_RIGHT_POSITION = Vector2i(392, 385)
const PAINT_PRINT_RECT = Rect2i(11, 7, 424, 426)
const PAINT_PICTURE_LAYER = 10
const PAINT_BUTTON_LAYER = 11
const UI_PAINT_PRINT_TITLE = "paint_print_title"
const PAINT_PICTURE_KEYS = ["paint_picture_0", "paint_picture_1", "paint_picture_2", "paint_picture_3", "paint_picture_4", "paint_picture_5", "paint_picture_6", "paint_picture_7", "paint_picture_8", "paint_picture_9"]

static func paint_key(number: int) -> String:
	return key(PAINT_LIBRARY, number)

const LIBRARY_PACK = "Path5E"
const LIBRARY_BOOK_CHARACTER_BACKGROUND = "Path5E:200001"
const LIBRARY_BOOK_STORY_BACKGROUND = "Path5E:200002"
const LIBRARY_SHELF_BACKGROUND = "Path5E:200003"
const LIBRARY_MUSIC = "Path5E:100201"
const LIBRARY_SPACER_SOUND = "Path5E:100214"
const LIBRARY_CHIME_SOUND = "Path5E:100204"
const LIBRARY_INTRO_SOUNDS = ["Path5E:100002", "Path5E:100003", "Path5E:100005", "Path5E:100006"]
const LIBRARY_BOOK_HIGHLIGHT_AFTER = 1
const LIBRARY_SHELF_HIGHLIGHT_AFTER = 3
const LIBRARY_RETURN_EMPTY_SOUND = "Path5E:100007"
const LIBRARY_RETURN_SOUND = "Path5E:100008"
const LIBRARY_TITLE_SOUND = "Path5E:100012"
const LIBRARY_CHOOSE_CHARACTER_SOUND = "Path5E:100015"
const LIBRARY_MATTIE = "Path5E:36"
const LIBRARY_BOOKS = "Path5E:26"
const LIBRARY_BOOK_HIGHLIGHT = "Path5E:25"
const LIBRARY_SHELF_HIGHLIGHT = "Path5E:41"
const LIBRARY_SELECT_CHARACTER = "Path5E:40"
const LIBRARY_PAGE_TURN = "Path5E:37"
const LIBRARY_LEFT_ENABLED = "Path5E:22"
const LIBRARY_LEFT_DISABLED = "Path5E:21"
const LIBRARY_RIGHT_ENABLED = "Path5E:24"
const LIBRARY_RIGHT_DISABLED = "Path5E:23"
const LIBRARY_FRAME = "Path5E:30"
const LIBRARY_PLACE = "Path5E:35"
const LIBRARY_MATTIE_ENTER = "Enter"
const LIBRARY_MATTIE_LEAVE = "Leave"
const LIBRARY_MATTIE_TAIL = "Tail"
const LIBRARY_ICON_SEQUENCE = "IconSelect"
const LIBRARY_PICTURE_SEQUENCE = "DefSeq"
const LIBRARY_PAGE_TURN_FORWARD = "DefSeq"
const LIBRARY_PAGE_TURN_BACKWARD = "Reverse"
const LIBRARY_PLACE_SEQUENCES = ["Farm", "Lake", "Park", "Forest"]
const LIBRARY_BOOK_SEQUENCES = ["Reader", "Pierre", "Baby", "Babs"]
const LIBRARY_BOOK_ROW_SIZE = 8
const LIBRARY_CHARACTER_ORDER = [3, 2, 1, 0]
const LIBRARY_PLACE_ORDER = [0, 2, 3, 1]
const LIBRARY_ACTION_SHEET_FIRST = 1
const LIBRARY_ANIMAL_SHEET_FIRST = 17
const LIBRARY_WEATHER_SHEET_FIRST = 42
const LIBRARY_FRAME_FIRST_SEQUENCE = ["Loc0", "Loc1", "Loc2", "Loc3"]
const LIBRARY_FRAME_THREE_SEQUENCE = ["Loc4", "Loc5", "Loc6"]
const LIBRARY_BOOK_RECT = Rect2i(340, 285, 70, 65)
const LIBRARY_CHIME_RECT = Rect2i(305, 0, 95, 100)
const LIBRARY_LEAVE_RECT = Rect2i(0, 430, 640, 50)
const LIBRARY_NORTH_RECT = Rect2i(0, 0, 551, 36)
const LIBRARY_SENTENCE_CLICK_RECT = Rect2i(320, 100, 280, 75)
const LIBRARY_TEXT_RECT = Rect2i(320, 100, 280, 250)
const LIBRARY_FONT_SIZE = 18
const LIBRARY_INK_BLACK = 255
const LIBRARY_INK_HIGHLIGHT = 191
const LIBRARY_IDLE_MS = 13000
const LIBRARY_HOVER_MS = 3000
const LIBRARY_HINT_MS = 6000
const LIBRARY_HINT_SECOND_MS = 10000
const LIBRARY_HINT_SHELF_MS = 5000
const LIBRARY_LAYER_MATTIE = 5
const LIBRARY_LAYER_BOOKS = 20
const LIBRARY_LAYER_HIGHLIGHT = 40
const LIBRARY_LAYER_PICTURE_FIRST = 10
const LIBRARY_LAYER_ICON = 14
const LIBRARY_LAYER_FRAME = 15
const LIBRARY_LAYER_CHOICE = 15
const LIBRARY_LAYER_ARROW = 16
const LIBRARY_LAYER_TEXT = 17
const LIBRARY_LAYER_TURN = 30
const LIBRARY_ARROW_LEFT_POSITION = Vector2i(2, 396)
const LIBRARY_ARROW_RIGHT_POSITION = Vector2i(594, 398)

static func library_key(number: int) -> String:
	return key(LIBRARY_PACK, number)

static func library_action_sheet(character: int, place: int) -> String:
	return library_key(LIBRARY_ACTION_SHEET_FIRST + LIBRARY_CHARACTER_ORDER[character] * 4 + LIBRARY_PLACE_ORDER[place])

static func library_animal_sheet(place: int) -> String:
	return library_key(LIBRARY_ANIMAL_SHEET_FIRST + LIBRARY_PLACE_ORDER[place])

static func library_weather_sheet(place: int) -> String:
	return library_key(LIBRARY_WEATHER_SHEET_FIRST + LIBRARY_PLACE_ORDER[place])

static func library_book_sequence(slot: int, character: int) -> String:
	return LIBRARY_BOOK_SEQUENCES[character] + ("Bottom" if slot >= LIBRARY_BOOK_ROW_SIZE else "Top")

const COUNTING_LAKE_BACKGROUND = "path5d:200002"
const COUNTING_LAKE_CUT_BACKGROUND = "path5d:200003"
const COUNTING_LAKE_MATTIE = "path5d:28"
const COUNTING_LAKE_BOAT = "path5d:31"
const COUNTING_LAKE_SPLASH = "path5d:41"
const COUNTING_LAKE_ITEMS = ["path5d:24", "path5d:25", "path5d:26"]
const COUNTING_LAKE_FISH = "path5d:22"
const COUNTING_LAKE_GOPHER = "path5d:23"
const COUNTING_LAKE_SPIKE = "path5d:39"
const COUNTING_LAKE_SPIKE_ICON = "path5d:40"
const COUNTING_LAKE_BUOY = "path5d:8"
const COUNTING_LAKE_WAVELETS = "path5d:43"
const COUNTING_LAKE_WAVE = "path5d:42"
const COUNTING_LAKE_CANOE_WAVE = "path5d:12"
const COUNTING_LAKE_SPECIAL_ITEM = "path5d:27"
const COUNTING_LAKE_OWL = "path5d:30"
const COUNTING_LAKE_MOUTH = "path5d:29"
const COUNTING_LAKE_BUBBLE = "path5d:7"
const COUNTING_LAKE_RINGS = "path5d:38"
const COUNTING_LAKE_PIECES = [["path5d:9", "path5d:10", "path5d:11"], ["path5d:4", "path5d:5", "path5d:6"], ["path5d:1", "path5d:2", "path5d:3"]]
const COUNTING_LAKE_VARIANT_RINGS = [["path5d:36", "path5d:37"], ["path5d:34", "path5d:35"], ["path5d:32", "path5d:33"]]
const COUNTING_LAKE_COMBS = {2: "path5d:14", 3: "path5d:15", 4: "path5d:16", 5: "path5d:17", 6: "path5d:18", 7: "path5d:19", 8: "path5d:20", 9: "path5d:21", 10: "path5d:13"}
const COUNTING_LAKE_RING_OFFSETS = [Vector2i(0, -4), Vector2i(0, -6), Vector2i(2, 4)]
const COUNTING_LAKE_VARIANT_RING_OFFSETS = [Vector2i(0, 0), Vector2i(-1, 3), Vector2i(0, 4)]
const COUNTING_LAKE_COMB_RING_OFFSET = Vector2i(0, -8)
const COUNTING_LAKE_DEPTH_BASE = 160
const COUNTING_LAKE_MATTIE_LAYER = 11
const COUNTING_LAKE_BOAT_LAYER = 43
const COUNTING_LAKE_SPLASH_LAYER = 41
const COUNTING_LAKE_ITEM_LAYERS = [13, 12, 12]
const COUNTING_LAKE_FISH_LAYER = 10
const COUNTING_LAKE_LIST_LAYER = 12
const COUNTING_LAKE_GOPHER_LAYER = 11
const COUNTING_LAKE_SPIKE_ICON_LAYER = 11
const COUNTING_LAKE_WATER_LAYER = 43
const COUNTING_LAKE_CANOE_WAVE_LAYER = 42
const COUNTING_LAKE_SPECIAL_ITEM_LAYER = 12
const COUNTING_LAKE_PIECE_FIRST_LAYER = 10
const COUNTING_LAKE_BUBBLE_LAYER = 4
const COUNTING_LAKE_OUTLINE_LAYER = 2
const COUNTING_LAKE_OUTLINE_INK = 0xed
const COUNTING_LAKE_BUOY_POSITIONS = [Vector2i(410, 240), Vector2i(410, 310)]
const COUNTING_LAKE_WAVELET_SEQUENCES = ["Wave1", "Wave2"]
const COUNTING_LAKE_WAVE_POSITION = Vector2i(34, 99)
const COUNTING_LAKE_SPECIAL_ITEM_POSITION = Vector2i(405, 403)
const COUNTING_LAKE_LIST_SEQUENCE = "Path5D"
const COUNTING_LAKE_MOUTH_POSITION = Vector2i(213, 235)
const COUNTING_LAKE_SPIKE_LAYER = 12
const COUNTING_LAKE_SPIKE_COVER_LAYER = 11
const COUNTING_LAKE_OWL_LAYER = 10
const COUNTING_LAKE_OWL_MILLISECONDS = 30000
const COUNTING_LAKE_GOPHER_ITEM_PLACEMENT = 17
const COUNTING_LAKE_GOPHER_HIDE_PLACEMENT = 6
const COUNTING_LAKE_SPEED_TITLE_POSITION = Vector2i(224, 140)
const COUNTING_LAKE_SPEED_HIGHLIGHT_INK = 0xe9
const COUNTING_LAKE_SPEED_HIGHLIGHT_GROW = 3
const COUNTING_LAKE_SPEED_TITLE_WIDTH = 260
const COUNTING_LAKE_SPEED_LAYERS = {"backdrop": 9, "bar": 8, "done": 8, "pointer": 7, "button": 7, "title": 7, "highlight": 8}
const COUNTING_LAKE_LEAVE_REGION = Rect2i(0, 420, 141, 60)
const COUNTING_LAKE_SUBMIT_REGION = Rect2i(540, 150, 100, 101)
const COUNTING_LAKE_GIGGLE_REGION = Rect2i(143, 438, 53, 23)
const COUNTING_LAKE_ANIMAL_REGION = Rect2i(440, 57, 133, 34)
const COUNTING_LAKE_THUNDER_REGION = Rect2i(360, 0, 126, 21)
const COUNTING_LAKE_REVEILLE_REGION = Rect2i(567, 0, 59, 29)
const COUNTING_LAKE_IDLE_MILLISECONDS = 10000
const COUNTING_LAKE_BOB_MILLISECONDS = 200
const COUNTING_LAKE_BOB_STEPS = [16, 24]
const COUNTING_LAKE_BOB_AMPLITUDE = 4
const COUNTING_LAKE_ANIMAL_SOUND_COUNT = 12
const COUNTING_LAKE_TRASH_CLICK_COUNT = 4
const COUNTING_LAKE_SOUND_FIRST = 100001
const COUNTING_LAKE_SOUND_NAMES = [
	"ARCADEFAST", "ARCADESLOW", "BACKGROUND", "DUMPTRASH", "FULLDUMP", "FXANIMAL1", "FXANIMAL10", "FXANIMAL11", "FXANIMAL12", "FXANIMAL2", "FXANIMAL3",
	"FXANIMAL4", "FXANIMAL5", "FXANIMAL6", "FXANIMAL7", "FXANIMAL8", "FXANIMAL9", "FXHORN", "FXREVILLE", "FXTHUNDER", "GOPHZIP1", "GOPHZIP2", "JACOB",
	"KEVIN", "KIDSMUSIC", "MAT10", "MAT10BOTTLES", "MAT10BOXES", "MAT10CANS", "MAT1BOTTLE", "MAT1BOX", "MAT1CAN", "MAT2", "MAT2BOTTLES", "MAT2BOXES",
	"MAT2CANS", "MAT3", "MAT3BOTTLES", "MAT3BOXES", "MAT3CANS", "MAT4", "MAT4BOTTLES", "MAT4BOXES", "MAT4CANS", "MAT5", "MAT5BOTTLES", "MAT5BOXES",
	"MAT5CANS", "MAT6", "MAT6BOTTLES", "MAT6BOXES", "MAT6CANS", "MAT7", "MAT7BOTTLES", "MAT7BOXES", "MAT7CANS", "MAT8", "MAT8BOTTLES", "MAT8BOXES",
	"MAT8CANS", "MAT9", "MAT9BOTTLES", "MAT9BOXES", "MAT9CANS", "MATBYE", "MATCLICK", "MATCORRECT1", "MATCORRECT2", "MATFIND", "MATFINDGROUPS",
	"MATGLADTOHELP", "MATGOPHERTAKE", "MATGOPHERTAKERAFT", "MATGOPHERTAKESNORKLE", "MATGREAT", "MATHELPBOTTLES", "MATHELPBOXES", "MATHELPCANS",
	"MATHELPGROUP1", "MATHELPGROUP2", "MATHELPGROUPBOTTLES", "MATHELPGROUPBOXES", "MATHELPGROUPCANS", "MATINSCLICKONNET", "MATINSFINDGROUPS",
	"MATINSFINDGROUPSEX", "MATINSHURRY", "MATINSMAKEOWNGROUP", "MATINSMAKEOWNGROUPEX", "MATINSPICKUP", "MATINSPICKUPGROUP", "MATINSPICKUPGROUPEX",
	"MATLETSMAKEGROUP", "MATNEEDGROUP", "MATOK", "MATPUTBACKGROUP", "MATPUTBACKTRASH", "MATREWARDBOOK", "MATREWARDFITONE", "MATREWARDNEEDONE",
	"MATREWARDNEEDPADDLES", "MATREWARDNEEDTHAT", "MATREWARDRAIN", "MATREWARDSNORKLE", "MATREWARDSWIM", "MATREWARDUSE", "MATSEEYA", "MATTHANKS",
	"MATTHANKSREADER", "MATWRONGGROUP", "MATWRONGGROUPBIG", "MATWRONGGROUPSMALL", "MATWRONGMOREGROUPS1", "MATWRONGMOREGROUPS2", "MATWRONGNOTCLOSE",
	"MATWRONGNOTENOUGH", "MATWRONGNUMBER", "MATWRONGTOOMANY", "ROW", "RR10A", "RR10B", "RR1A", "RR1B", "RR2A", "RR2B", "RR3A", "RR3B", "RR4A", "RR4B",
	"RR5A", "RR5B", "RR6A", "RR6B", "RR7A", "RR7B", "RR8A", "RR8B", "RR9A", "RR9B", "RRAND", "RRBOTTLE", "RRBOTTLES", "RRBOX", "RRBOXES", "RRBYE",
	"RRCAN", "RRCANS", "RRCLICK", "RRDOAGAIN1", "RRDOAGAIN2", "RRDOAGAIN3", "RRDOAGAINSPIKE", "RRHURRY1", "RRHURRY2", "RRMAKESGROUPOF", "RRMESS",
	"RRPICKUP", "RRRACESPIKE", "RRRACESPIKESTOP", "RRREADY", "RRRECYCLE1", "RRRECYCLE2", "RRRECYCLE3", "RRRECYCLESORT", "RRREWARDCOMPASS",
	"RRREWARDFIND", "RRREWARDFINS", "RRREWARDLIFESAVER", "RRREWARDMASK", "RRREWARDPADDLES", "RRREWARDPONCHO", "RRREWARDRAFT", "RRREWARDRAFTLIST",
	"RRREWARDSNORKLE", "RRREWARDSUNSCREEN", "RRREWARDSWIMSUIT", "RRREWARDTOWELS", "RRREWARDWHISTLE", "RRSINGSONG", "SORT", "SPLASH", "SPLASH2",
	"THANKYOU", "TRASHBUBBLEUP", "TRASHCLICK1", "TRASHCLICK2", "TRASHCLICK3", "TRASHCLICK4"
]

static func counting_lake_sound(sound_name: String) -> String:
	var index = COUNTING_LAKE_SOUND_NAMES.find(sound_name)
	if index < 0:
		return ""
	return key(PATH_FIVE_SKILL_LIBRARY, COUNTING_LAKE_SOUND_FIRST + index)
