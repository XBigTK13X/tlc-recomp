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
const SIGN_IN_PROMPT_SOUNDS = ["signin:100020", "signin:100021", "signin:100022"]
const SIGN_IN_LETTER_SOUND = "signin:100023"
const SIGN_IN_REMOVE_DIALOG = "SigninDlg:1"
const SIGN_IN_REMOVE_YES_RECT = Rect2i(220, 264, 70, 34)
const SIGN_IN_REMOVE_NO_RECT = Rect2i(356, 264, 70, 34)
const SIGN_IN_REPLAY_AGAIN_RECT = Rect2i(194, 172, 120, 125)
const SIGN_IN_REPLAY_PARTY_RECT = Rect2i(328, 172, 120, 125)

const TEAM_BACKGROUND = "JukeBox:200002"
const TEAM_PALETTE = "JukeBox:200002"
const TEAM_EXIT_RECT = Rect2i(500, 440, 139, 39)

const PRACTICE_BACKGROUND = "Practice:200001"
const PRACTICE_PALETTE = "Practice:200001"
const PRACTICE_BUTTONS = "Practice:1"
const PRACTICE_SIGN_IN_BUTTON = "Practice:2"
const PRACTICE_SIGNS = "Practice:3"
const PRACTICE_INSTRUCTION_SOUNDS = ["Practice:100001", "Practice:100002", "Practice:100003", "Practice:100004", "Practice:100005"]
const PRACTICE_CHOOSER_SOUND = "Practice:100006"

const CAMPSITE_BACKGROUND = "mainmenu:200001"
const CAMPSITE_PALETTE = "mainmenu:200001"
const CAMPSITE_BUBBLE = "mainmenu:1"
const CAMPSITE_JUKEBOX = "mainmenu:11"
const CAMPSITE_LIST = "mainmenu:12"
const CAMPSITE_LITTLE_POP = "mainmenu:13"
const CAMPSITE_BIRD = "mainmenu:25"
const CAMPSITE_SPEAKER = "mainmenu:54"
const CAMPSITE_SIGNS = ["mainmenu:49", "mainmenu:50", "mainmenu:51", "mainmenu:52", "mainmenu:53"]
const CAMPSITE_CHARLIE_CLIPS = ["mainmenu:2", "mainmenu:3", "mainmenu:4", "mainmenu:5", "mainmenu:6", "mainmenu:7", "mainmenu:8", "mainmenu:9", "mainmenu:10"]
const CAMPSITE_MATTIE_CLIPS = ["mainmenu:14", "mainmenu:15", "mainmenu:16", "mainmenu:17", "mainmenu:18", "mainmenu:19", "mainmenu:20", "mainmenu:21", "mainmenu:22", "mainmenu:23", "mainmenu:24"]
const CAMPSITE_SUPPLY_STAGE_FIRST = 26
const CAMPSITE_SUPPLY_STAGE_LAST = 47
const CAMPSITE_CLICK_SOUND = "mainmenu:100032"
const CAMPSITE_DANCE_HALL_INTRO_SOUND = "mainmenu:100004"
const CAMPSITE_MUSIC = "mainmenu:100002"
const CAMPSITE_SIGN_NARRATION_FIRST = 100049
const CAMPSITE_SIGN_NARRATION_COUNT = 23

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
const CAMP_QUIT_HEAD = "Exit:1"
const CAMP_QUIT_BACK = "Exit:2"
const CAMP_QUIT_SOUND = "Exit:100001"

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

const TRAIL_SHEET_NUMBER = 1
const TRAIL_BACKGROUND_NUMBER = 200001
const TRAIL_MUSIC_NUMBER = 100001
const GATEWAY_MUSIC_NUMBERS = [100020, 100017, 100017, 100026, 100079]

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
