class_name Rr3Assets
extends RefCounted

enum Activity { SCOOP = 0, CLUE_HOUNDS = 1, SNEAK_PEEK = 2, ED_WORDS = 3, PRINTING_PRESS = 4 }
enum SheetTrack { FIRST = 0 }
enum OpeningSegment { LOGO = 0, SECOND = 1, TITLES = 2, CONTINUE = 3 }
enum OpeningTitleTrack { FIRST = 0, SECOND = 1, THIRD = 2, FOURTH = 3, FIFTH = 4, LAST = 5 }

const STORY_ACTIVITY_COUNT = 4
const ACTIVITY_LEVEL_COUNT = 4

const EVENT_SOUND_START = -500
const EVENT_SOUND_STOP = -501

const FONT = "RR300:2"
const TABLE_UI_STRINGS = "ui_strings"
const TABLE_SENTENCE_PART_PREFIX = "sentence_part_"
const UI_OPENING_CONTINUE = "opening_continue"
const UI_QUIT_PROMPT = "quit_prompt"
const UI_SIGN_IN_CANCEL = "sign_in_cancel"
const UI_SIGN_IN_NEW = "sign_in_new"
const UI_SIGN_IN_START = "sign_in_start"
const UI_SIGN_IN_DUPLICATE = "sign_in_duplicate"
const UI_SIGN_IN_FULL = "sign_in_full"
const UI_SIGN_IN_REMOVE = "sign_in_remove"
const UI_SAVE_AND_EXIT = "save_and_exit"
const UI_PRESS_NOT_READY_INTRO = "press_not_ready_intro"
const UI_PRESS_NOT_READY_ACTIVITIES = ["press_not_ready_scoop", "press_not_ready_clue_hounds", "press_not_ready_sneak_peek", "press_not_ready_ed_words"]
const UI_NEW_PLAYER = "new_player"
const UI_RETURN_TO_MENU = "return_to_menu"
const UI_LEAVE_PRESS = "leave_press"
const UI_PRESS_BYLINE = "press_byline"
const UI_PRESS_COPYRIGHT = "press_copyright"
const UI_PRESS_DATE_FORMAT = "press_date_format"
const UI_PRESS_EXPORT_FORMAT = "press_export_format"
const UI_PRESS_WEEKDAY_PREFIX = "press_weekday_"
const UI_PRESS_MONTH_PREFIX = "press_month_"
const UI_PRESS_WEEKDAY_COUNT = 7
const UI_PRESS_MONTH_COUNT = 12
const UI_SOUND = "sound"
const UI_VOICE = "voice"
const UI_GO_ON = "go_on"
const UI_HELP_NEXT = "help_next"
const UI_HELP_BACK = "help_back"
const UI_HELP_DONE = "help_done"
const UI_ACTIVITY_LABELS = ["activity_scoop", "activity_clue_hounds", "activity_sneak_peek", "activity_ed_words"]
const UI_LEVEL_DESCRIPTIONS = ["level_description_1", "level_description_2", "level_description_3", "level_description_4"]
const UI_LEVEL_INSTRUCTION_PREFIX = "level_instruction_"
const UI_SECOND_INSTRUCTIONS = ["", "second_instruction_story", "second_instruction_mystery", "second_instruction_cartoon"]
const TABLE_HELP_TOPICS = "help_topics"
const HELP_TOPICS_SIGN_IN = [10080, 10130, 10140, 10090, 10100, 10260, 10250, 10240]
const HELP_TOPICS_MAIN_MENU = [10080, 10130, 10140, 10090, 10120, 10110, 10100]
const HELP_TOPICS_ACTIVITIES = [
	[10200, 10230, 10220, 10210, 10190],
	[10050, 10230, 10070, 10060, 10040],
	[10280, 10230, 10300, 10290, 10270],
	[10010, 10230, 10030, 10020, 10000],
]
const HELP_TOPICS_PRINTING_PRESS = [10180, 10170, 10160, 10150]
const UI_TITLE_SUFFIX = "_title"
const UI_BODY_SUFFIX = "_body"
const SOUND_EFFECT_CONTAINER = "SOUNDFX"

const OPENING_LOGO_PALETTE = "RR300:3"
const OPENING_LOGO_BACKGROUND = "RR300:4"
const OPENING_LOGO = "RR300:5"
const OPENING_LOGO_MUSIC = "SOUNDFX:237"
const OPENING_LOGO_BANK = "SOUNDFX:1"
const OPENING_SECOND_PALETTE = "RR300:6"
const OPENING_SECOND_BACKGROUND = "RR300:7"
const OPENING_SECOND_SOUND = "OPENING:1030"
const OPENING_SECOND_MUSIC = "MUSIC:BINTRO2"
const OPENING_TITLE_PALETTE = "RR300:8"
const OPENING_TITLE_BACKGROUND = "RR300:9"
const OPENING_TITLE_SCRIPT = "RR300:12"
const OPENING_TITLE_CEL_SHEETS = ["RR300:10", "RR300:11"]
const OPENING_TITLE_NARRATION_SOUNDS = ["OPENING:1025", "OPENING:1026", "OPENING:1027", "OPENING:1028", "OPENING:1029"]
const OPENING_TITLE_CUE_SOUNDS = ["", "SCOOPWHO:2070", "SCOOPWHO:2069", "OPENING:1031", "HNDSPK2:8309"]
const OPENING_TITLE_CUE_TICKS = [0, 5, 10, 10, 10]
const OPENING_CONTINUE_PALETTE = "RR300:13"
const OPENING_CONTINUE_BACKGROUND = "RR300:14"
const OPENING_CONTINUE_ANIMATION = "RR300:15"
const OPENING_ACTOR_LAYER = 10
const OPENING_TITLE_HIGHLIGHT_RECTS = {1: Rect2i(41, 6, 97, 29), 2: Rect2i(155, 6, 301, 28), 3: Rect2i(42, 36, 171, 21), 4: Rect2i(222, 35, 256, 26)}
const OPENING_TITLE_HIGHLIGHT_INDICES = [10, 106]
const OPENING_TITLE_PAUSE_MILLISECONDS = 2000
const OPENING_CONTINUE_TIMEOUT_MILLISECONDS = 30000
const OPENING_CONTINUE_TEXT_CENTER = Vector2i(256, 384)
const OPENING_DISSOLVE_MILLISECONDS = 300
const OPENING_DISSOLVE_TILE = 32

const SIGN_IN_PALETTE = "RR300:16"
const SIGN_IN_BACKGROUND = "RR300:17"
const SIGN_IN_CONTROLS = "RR300:19"
const SIGN_IN_PROMPT_SOUND = "OPENING:1032"
const SIGN_IN_BANK = "SOUNDFX:6"
const SIGN_IN_KEY_BANK_INDEX = 3
const SIGN_IN_ROSTER_SCROLL_RECT = Rect2i(292, 77, 22, 168)
const SIGN_IN_EXIT_RECT = Rect2i(346, 361, 64, 19)
const SIGN_IN_SOUND_TOGGLE_RECT = Rect2i(230, 326, 48, 46)
const SIGN_IN_BANNER_POSITION = Vector2i(176, 33)
const SIGN_IN_BANNER_CEL = 0
const SIGN_IN_EXIT_CEL = 1
const SIGN_IN_EXIT_PRESSED_CEL = 2
const SIGN_IN_SOUND_ON_CEL = 3
const SIGN_IN_SOUND_OFF_CEL = 4
const SIGN_IN_EXIT_POSITION = Vector2i(338, 361)
const SIGN_IN_SOUND_POSITION = Vector2i(224, 324)
const SIGN_IN_LIST_FRAME_RECT = Rect2i(68, 75, 247, 172)
const SIGN_IN_ROW_COUNT = 8
const SIGN_IN_ROW_BAR_RECT = Rect2i(70, 77, 222, 21)
const SIGN_IN_ROW_TEXT_ORIGIN = Vector2i(73, 78)
const SIGN_IN_ROW_HIT_RECT = Rect2i(64, 77, 228, 168)
const SIGN_IN_ROW_STRIDE = 21
const SIGN_IN_BUTTON_RECTS = [Rect2i(352, 109, 96, 21), Rect2i(352, 150, 96, 21), Rect2i(352, 190, 96, 21)]
const SIGN_IN_BUTTON_HIT_ORIGIN = Vector2i(-2, -2)
const SIGN_IN_BUTTON_HIT_GROWTH = Vector2i(3, 4)
const SIGN_IN_FRAME_INK = 96
const SIGN_IN_BUTTON_FILL_INK = 2
const SIGN_IN_BUTTON_INK = 0
const SIGN_IN_DISABLED_INK = 47
const SIGN_IN_ROW_INK = 2
const SIGN_IN_ROW_BAR_INK = 0
const SIGN_IN_TYPED_INK = 25
const SIGN_IN_COMPLETION_INK = 52
const SIGN_IN_NAME_LIMIT = 15
const SIGN_IN_SOUND_LOCK_MILLISECONDS = 600
const SIGN_IN_LEAVE_MILLISECONDS = 750
const SIGN_IN_LONG_PRESS_MILLISECONDS = 600

const MAIN_MENU_PALETTE = "RR300:20"
const MAIN_MENU_BACKGROUND = "RR300:21"
const MAIN_MENU_ACTIVITY_CELS = "RR300:22"
const MAIN_MENU_ANIMATION = "RR300:23"
const MAIN_MENU_PROMPT_SOUND = "OPENING:1033"
const MAIN_MENU_MUSIC = "MUSIC:BMENU2"
const MAIN_MENU_BANK = "SOUNDFX:6"
const MAIN_MENU_PICK_BANK_INDEX = 2
const MAIN_MENU_REST_CEL = 0
const MAIN_MENU_PICKED_CEL = 5
const MAIN_MENU_PICKED_MILLISECONDS = 500
const MAIN_MENU_CEL_POSITIONS = [Vector2i(40, 56), Vector2i(99, 223), Vector2i(198, 88), Vector2i(380, 85), Vector2i(334, 219)]
const MAIN_MENU_ACTIVITY_RECTS = [Rect2i(40, 58, 142, 75), Rect2i(99, 146, 158, 119), Rect2i(198, 29, 107, 109), Rect2i(330, 46, 134, 88), Rect2i(331, 157, 125, 102)]
const MAIN_MENU_EXIT_RECT = Rect2i(346, 361, 64, 19)
const MAIN_MENU_SOUND_TOGGLE_RECT = Rect2i(230, 326, 48, 46)

const MAIN_MENU_FINISHED_CEL = 10
const MAIN_MENU_FINISHED_POSITIONS = [Vector2i(33, 56), Vector2i(99, 208), Vector2i(186, 82), Vector2i(374, 80)]
const MAIN_MENU_EXIT_CEL = 14
const MAIN_MENU_EXIT_PRESSED_CEL = 15
const MAIN_MENU_SOUND_ON_CEL = 16
const MAIN_MENU_SOUND_OFF_CEL = 17
const MAIN_MENU_EXIT_POSITION = Vector2i(338, 361)
const MAIN_MENU_SOUND_POSITION = Vector2i(224, 324)
const OPTIONS_BUTTON_RECT = Rect2i(322, 328, 120, 28)
const MAIN_MENU_LEAVE_MILLISECONDS = 250
const MAIN_MENU_PRESS_DELAY_MILLISECONDS = 5750
const MAIN_MENU_PRESS_STEP_MILLISECONDS = 250
const PRESS_NOT_READY_PALETTE = "RR300:16"
const PRESS_NOT_READY_BACKGROUND = "RR300:17"
const PRESS_NOT_READY_BUTTON = "RR300:18"
const PRESS_NOT_READY_INTRO_SOUND = "OPENING:1034"
const PRESS_NOT_READY_MISSING_SOUNDS = ["OPENING:1035", "OPENING:1036", "OPENING:1037", "OPENING:1038"]
const PRESS_NOT_READY_MESSAGE_RECT = Rect2i(19, 25, 475, 253)
const PRESS_NOT_READY_BUTTON_RECT = Rect2i(59, 332, 150, 23)
const PRESS_PALETTE = "RR300:210"
const PRESS_BUTTONS = "RR300:211"
const PRESS_PRINT_CEL = 0
const PRESS_EXIT_CEL = 2
const PRESS_LEFT_MASTHEAD = "RR300:212"
const PRESS_RIGHT_MASTHEAD = "RR300:213"
const PRESS_PICTURES = "RR300:214"
const PRESS_HEADLINE_CELS = [0, 1, 2, 3]
const PRESS_END_STRIP_CEL = 5
const PRESS_SCREEN_RECT = Rect2i(0, 0, 512, 384)
const PRESS_LEFT_OUTLINE_RECT = Rect2i(0, 5, 376, 379)
const PRESS_LEFT_OUTLINE_COUNT = 4
const PRESS_LEFT_FRAME_RECT = Rect2i(4, 9, 368, 371)
const PRESS_RIGHT_OUTLINE_RECT = Rect2i(372, 5, 141, 379)
const PRESS_RIGHT_OUTLINE_COUNT = 9
const PRESS_PANEL_OUTLINE_RECT = Rect2i(381, 14, 123, 361)
const PRESS_PANEL_RECT = Rect2i(382, 15, 121, 359)
const PRESS_PAGE_RECT = Rect2i(5, 10, 342, 369)
const PRESS_SCROLL_RECT = Rect2i(349, 10, 22, 369)
const PRESS_PRINT_RECT = Rect2i(398, 132, 91, 65)
const PRESS_EXIT_RECT = Rect2i(398, 288, 91, 65)
const PRESS_OPTIONS_BUTTON_RECT = Rect2i(389, 229, 109, 28)
const PRESS_SCREEN_INK = 223
const PRESS_OUTLINE_INK = 223
const PRESS_FRAME_INK = 142
const PRESS_PANEL_INK = 201
const PRESS_PAPER_INK = 2
const PRESS_TEXT_INK = 0
const PRESS_SCROLL_INK = 0
const PRESS_SCROLL_TRACK_INK = 2
const PRESS_SCROLL_DISABLED_INK = 47
const PRESS_SCROLL_PAGE = 18
const PRESS_TEXT_BASELINE = 16
const PRESS_UNDERLINE_CODE = 2
const PRESS_PREVIEW_PAGE_RECT = Rect2i(40, 10, 238, 364)
const PRESS_PREVIEW_SAVE_RECT = Rect2i(360, 130, 109, 40)
const PRESS_PREVIEW_CANCEL_RECT = Rect2i(360, 200, 109, 40)
const PRESS_MOVIE_PALETTE = "RR300:215"
const PRESS_MOVIE_BACKGROUND = "RR300:216"
const PRESS_MOVIE_SHEETS = ["RR300:217", "RR300:218"]
const PRESS_MOVIE_BANK = "SOUNDFX:12"
const PRESS_MOVIE_BANK_ENTRY = 0

const ACTIVITY_PROMPTS_TEXT = "RR300:35"
const ACTIVITY_BAR = "RR300:24"
const ACTIVITY_AWARD_SHEETS = ["RR300:25", "RR300:26"]
const ACTIVITY_AWARD_STAMPS = ["RR300:27", "RR300:28", "RR300:29", "RR300:30"]
const ACTIVITY_METER_PIECES = ["RR300:31", "RR300:32", "RR300:33", "RR300:34"]
const ACTIVITY_BACK_RECT = Rect2i(434, 300, 66, 81)

const LEVEL_INSTRUCTION_SOUNDS = [
	["OPENING:1052", "OPENING:1080", "OPENING:1081", "OPENING:1082"],
	["OPENING:1083", "OPENING:1084"],
	["OPENING:1076", "OPENING:1087"],
	["OPENING:1078", "OPENING:1088"],
	["OPENING:1052", "OPENING:1039", "OPENING:1040", "OPENING:1041"],
	["OPENING:1042", "OPENING:1043", "OPENING:1044", "OPENING:1045"],
	["OPENING:1046", "OPENING:1047", "OPENING:1048"],
	["OPENING:1049", "OPENING:1050", "OPENING:1051"],
	["OPENING:1052", "OPENING:1069", "OPENING:1070", "OPENING:1071", "OPENING:1072"],
	["OPENING:1073", "OPENING:1074", "OPENING:1075"],
	["OPENING:1076", "OPENING:1077"],
	["OPENING:1078", "OPENING:1079"],
	["OPENING:1052", "OPENING:1053", "OPENING:1054", "OPENING:1055", "OPENING:1056"],
	["OPENING:1057", "OPENING:1058", "OPENING:1056"],
	["OPENING:1059", "OPENING:1060"],
	["OPENING:1061", "OPENING:1062"],
]
const SECOND_INSTRUCTION_SOUNDS = ["", "OPENING:1063", "OPENING:1064", "OPENING:1065"]

const ACTIVITY_OPTIONS_BUTTON_RECT = Rect2i(390, 2, 108, 25)
const ACTIVITY_BAR_POSITION = Vector2i(0, 293)
const ACTIVITY_TOKEN_CEL = 1
const ACTIVITY_TOKEN_FIRST_POSITION = Vector2i(32, 303)
const ACTIVITY_TOKEN_STEP = 8
const ACTIVITY_TOKEN_SLIDE_START_X = 88
const ACTIVITY_PROMPT_ICON_CEL = 2
const ACTIVITY_PROMPT_ICON_POSITION = Vector2i(408, 300)
const ACTIVITY_PROMPT_RECT = Rect2i(171, 301, 250, 77)
const ACTIVITY_PROMPT_FILL_INK = 13
const ACTIVITY_PROMPT_INK = 0
const ACTIVITY_LEVEL_DIGIT_FIRST_CEL = 3
const ACTIVITY_LEVEL_DIGIT_POSITION = Vector2i(82, 357)
const ACTIVITY_FRAME_FILL_INK = 144
const ACTIVITY_FRAME_FILL_RECTS = [Rect2i(0, 0, 512, 29), Rect2i(0, 29, 11, 265), Rect2i(501, 29, 11, 265)]
const ACTIVITY_METER_RECTS = [
	Rect2i(170, 300, 48, 48), Rect2i(269, 332, 64, 46), Rect2i(320, 300, 48, 48), Rect2i(368, 332, 53, 46), Rect2i(218, 332, 64, 46),
	Rect2i(170, 340, 56, 38), Rect2i(355, 300, 66, 40), Rect2i(256, 300, 77, 40), Rect2i(320, 340, 61, 38), Rect2i(205, 300, 64, 40),
]
const ACTIVITY_PROMPT_CHOOSE = 0
const ACTIVITY_PROMPT_TRY_AGAIN = 1
const ACTIVITY_PROMPT_GO_ON = 7
const ACTIVITY_AWARD_STRIP_SOUND_BASE = 0
const ACTIVITY_AWARD_STAMP_SOUND_BASE = 3
const ACTIVITY_AWARD_TOKEN_BANK_INDEX = 2
const ACTIVITY_POINT_BANK_INDEX = 5
const ACTIVITY_POINT_MILLISECONDS = 500
const SCOOP_INTRO_FIRST_PALETTE = OPENING_CONTINUE_PALETTE
const SCOOP_INTRO_FIRST_BACKGROUND = OPENING_CONTINUE_BACKGROUND
const SCOOP_INTRO_FIRST_MOVIE = "RR301:1164"
const SCOOP_INTRO_FIRST_SOUND_BASE = 18
const SCOOP_MOVIE_PALETTE = "RR301:1165"
const SCOOP_MOVIE_BACKGROUND = "RR301:1166"
const SCOOP_MOVIE_FRAME = "RR301:1167"
const SCOOP_MOVIE_VARIANTS = ["RR301:1168", "RR301:1169", "RR301:1170", "RR301:1171", "RR301:1172", "RR301:1173"]
const SCOOP_MOVIE_SHIFTED_SOUND_BASE = 2
const SCOOP_MOVIE_BANK = "SOUNDFX:50"
const SCOOP_BOARD_BANK = "SOUNDFX:17"
const SCOOP_MUSIC = "MUSIC:BELESONG"
const SCOOP_TYPING_MUSIC = "MUSIC:BTYPING"
const SCOOP_BOARD_PALETTES = ["RR300:60", "RR300:61", "RR300:62", "RR300:63"]
const SCOOP_BOARD_PICTURES = ["RR300:64", "RR300:65", "RR300:66", "RR300:67"]
const SCOOP_BOARD_PICTURE_POSITION = Vector2i(13, 31)
const SCOOP_LABELS = "RR300:68"
const SCOOP_LABEL_PLATE_CEL = 6
const SCOOP_LABEL_RECTS = [Rect2i(22, 228, 93, 44), Rect2i(133, 248, 93, 44), Rect2i(282, 248, 93, 44), Rect2i(406, 230, 93, 44)]
const SCOOP_LABEL_PART_OFFSET_Y = 19
const SCOOP_HIGHLIGHT_REMAP = {0: 191, 10: 191, 191: 10}
const SCOOP_HIGHLIGHT_INK = 191
const SCOOP_DESK_RECTS = [Rect2i(22, 173, 93, 100), Rect2i(133, 186, 93, 106), Rect2i(269, 186, 106, 106), Rect2i(390, 171, 109, 102)]
const SCOOP_REPORTER_RECTS = [Rect2i(70, 127, 56, 46), Rect2i(174, 142, 61, 44), Rect2i(266, 140, 56, 46), Rect2i(384, 127, 61, 46)]
const SCOOP_PHRASE_REGION = Rect2i(160, 100, 230, 40)
const SCOOP_PHRASE_RECT = Rect2i(186, 100, 186, 40)
const SCOOP_PHRASE_SINGLE_LINE_OFFSET = 9
const SCOOP_PHRASE_SINGLE_LINE_LIMIT = 23
const SCOOP_PHRASE_PLATE = "RR300:75"
const SCOOP_PHRASE_ARRIVAL = "RR300:74"
const SCOOP_PHRASE_DEPARTURE = "RR300:76"
const SCOOP_REVEAL = "RR300:83"
const SCOOP_DESK_IDLES = ["RR300:84", "RR300:85", "RR300:86", "RR300:87"]
const SCOOP_RIGHT_REACTIONS = ["RR300:77", "RR300:78", "RR300:79", "RR300:81"]
const SCOOP_RIGHT_REACTION_EXTRA_CELS = {2: "RR300:80", 3: "RR300:82"}
const SCOOP_WRONG_REACTIONS = ["RR300:88", "RR300:89", "RR300:90", "RR300:91"]
const SCOOP_FOREGROUND_PIECES = "RR300:69"
const SCOOP_FOREGROUND_POSITIONS = [Vector2i(120, 186), Vector2i(318, 186), Vector2i(438, 173)]
const SCOOP_DESK_EDGE = "RR300:72"
const SCOOP_DESK_EDGE_POSITION = Vector2i(120, 117)
const SCOOP_DEMO = "RR300:73"
const SCOOP_DEMO_REGION = Rect2i(13, 31, 486, 261)
const SCOOP_DIALOG_OPEN = "RR300:92"
const SCOOP_DIALOG_TALK = "RR300:93"
const SCOOP_DIALOG_CLOSE_FIRST = "RR300:95"
const SCOOP_DIALOG_CLOSE_LATER = "RR300:94"
const SCOOP_DIALOG_BOX = "RR300:96"
const SCOOP_DIALOG_BOX_POSITION = Vector2i(75, 31)
const SCOOP_DIALOG_TEXT_RECT = Rect2i(114, 36, 346, 58)
const SCOOP_DIALOG_CLOSE_RECTS = [Rect2i(0, 31, 512, 269), Rect2i(0, 300, 434, 84)]
const SCOOP_PHRASE_INK = 181
const SCOOP_TEXT_INK = 0
const SCOOP_DEMO_SOUND_BASE = 7
const SCOOP_ARRIVAL_SOUND_BASE = 12
const SCOOP_DEPARTURE_SOUND_BASE = 13
const SCOOP_RIGHT_SOUND_BASE = 14
const SCOOP_WRONG_SOUND_BASE = 16
const SCOOP_IDLE_SOUND_BASE = 18
const SCOOP_DIALOG_SOUND_BASE = 24
const SCOOP_TYPING_BANK_INDEX = 6
const SCOOP_VOICE_CONTAINER = "SCOOPWHO"
const SCOOP_VOICE_NO = "SCOOPWHO:2049"
const SCOOP_VOICE_SORRY = "SCOOPWHO:2058"
const SCOOP_VOICE_PART_IS = "SCOOPWHO:2056"
const SCOOP_VOICE_PART_END = "SCOOPWHO:2057"
const SCOOP_WRONG_VOICE_BASE = 2077
const SCOOP_RIGHT_VOICE_BASE = 2078
const SCOOP_DESK_VOICE_STEP = 5
const SCOOP_RIGHT_VOICE_DELAY_TICKS = [10, 10, 30, 25]
const CLUE_HOUNDS_PALETTE = "RR301:1025"
const CLUE_HOUNDS_ROOM = "RR301:1026"
const CLUE_HOUNDS_BUTTONS = "RR301:1027"
const CLUE_HOUNDS_BUBBLES = "RR301:1028"
const CLUE_HOUNDS_PRAISE_WORDS = "RR301:1029"
const CLUE_HOUNDS_HOSTS = "RR301:1030"
const CLUE_HOUNDS_LEFT_TALK = "RR301:1031"
const CLUE_HOUNDS_RIGHT_TALK = "RR301:1032"
const CLUE_HOUNDS_NEW_STORY = "RR301:1033"
const CLUE_HOUNDS_NEW_STORY_CARD = "RR302:2053"
const CLUE_HOUNDS_PICTURE_FIRST = 1124
const CLUE_HOUNDS_MOVIE_BANK = "SOUNDFX:94"
const CLUE_HOUNDS_BOARD_BANK = "SOUNDFX:73"
const CLUE_HOUNDS_POINT_EFFECT = 5
const CLUE_HOUNDS_TOGGLE_EFFECT = 6
const CLUE_HOUNDS_SENTENCE_EFFECT = 7
const CLUE_HOUNDS_PRESS_EFFECT = 8
const CLUE_HOUNDS_BUTTON_EFFECT = 9
const CLUE_HOUNDS_SOLVED_EFFECT = 10
const CLUE_HOUNDS_BUBBLE_EFFECT = 11
const CLUE_HOUNDS_HOST_EFFECT = 12
const CLUE_HOUNDS_CARD_EFFECT = 16
const CLUE_HOUNDS_NEW_STORY_SOUND_BASE = 14
const CLUE_HOUNDS_ROOM_POSITION = Vector2i(13, 31)
const CLUE_HOUNDS_PAPER_RECT = Rect2i(101, 61, 371, 196)
const CLUE_HOUNDS_PAPER_INK = 3
const CLUE_HOUNDS_TEXT_INK = 0
const CLUE_HOUNDS_TEXT_ORIGIN = Vector2i(109, 156)
const CLUE_HOUNDS_TEXT_WRAP_X = 466
const CLUE_HOUNDS_HIGHLIGHT_REMAP = {0: 3, 3: 0}
const CLUE_HOUNDS_HIGHLIGHT_SHIFT = 3
const CLUE_HOUNDS_LEFT_HIDDEN_POSITION = Vector2i(-10, 33)
const CLUE_HOUNDS_LEFT_POSITION = Vector2i(13, 33)
const CLUE_HOUNDS_RIGHT_HIDDEN_POSITION = Vector2i(507, 123)
const CLUE_HOUNDS_RIGHT_POSITION = Vector2i(384, 123)
const CLUE_HOUNDS_LEFT_CEL = 0
const CLUE_HOUNDS_RIGHT_CEL = 1
const CLUE_HOUNDS_LEFT_APPEAR_TRACK = 0
const CLUE_HOUNDS_LEFT_LEAVE_TRACK = 1
const CLUE_HOUNDS_RIGHT_APPEAR_TRACK = 2
const CLUE_HOUNDS_RIGHT_LEAVE_TRACK = 3
const CLUE_HOUNDS_CARD_POSITION = Vector2i(110, 67)
const CLUE_HOUNDS_CARD_RISE_TICKS = 16
const CLUE_HOUNDS_CARD_WAIT_TICKS = 20
const CLUE_HOUNDS_SIGN_CEL = 0
const CLUE_HOUNDS_QUESTION_CEL = 1
const CLUE_HOUNDS_FEEDBACK_CEL = 2
const CLUE_HOUNDS_SIGN_POSITION = Vector2i(131, 63)
const CLUE_HOUNDS_SIGN_REGION = Rect2i(131, 63, 339, 48)
const CLUE_HOUNDS_SIGN_TEXT_RECT = Rect2i(147, 77, 309, 19)
const CLUE_HOUNDS_QUESTION_POSITION = Vector2i(130, 31)
const CLUE_HOUNDS_QUESTION_TEXT_RECT = Rect2i(154, 44, 331, 19)
const CLUE_HOUNDS_FEEDBACK_POSITION = Vector2i(22, 190)
const CLUE_HOUNDS_FEEDBACK_TEXT_RECT = Rect2i(59, 204, 282, 77)
const CLUE_HOUNDS_FEEDBACK_CLOSE_RECTS = [Rect2i(0, 31, 512, 269), Rect2i(0, 300, 434, 84)]
const CLUE_HOUNDS_DONE_BUTTON = 0
const CLUE_HOUNDS_STORY_BUTTON = 1
const CLUE_HOUNDS_SPEAKER_BUTTON = 2
const CLUE_HOUNDS_BUTTON_RECTS = [Rect2i(338, 267, 78, 25), Rect2i(146, 267, 83, 25), Rect2i(242, 267, 78, 25)]
const CLUE_HOUNDS_BUTTON_FIRST_CELS = [0, 5, 10]
const CLUE_HOUNDS_BUTTON_APPEAR_CELS = 4
const CLUE_HOUNDS_PRESSED_OFFSET = Vector2i(10, 2)
const CLUE_HOUNDS_PICTURE_RECTS = [Rect2i(101, 79, 92, 131), Rect2i(193, 79, 92, 131), Rect2i(285, 79, 92, 131), Rect2i(377, 79, 92, 131)]
const CLUE_HOUNDS_CAPTION_RECT = Rect2i(109, 210, 356, 47)
const CLUE_HOUNDS_FOCUS_INK = 185
const CLUE_HOUNDS_FOCUS_THICKNESS = 2
const CLUE_HOUNDS_PROMPT_MYSTERY = 2
const CLUE_HOUNDS_PROMPT_REREAD = 3
const CLUE_HOUNDS_PROMPT_FIND_PHRASE = 5
const CLUE_HOUNDS_PROMPT_FIND_WORDS = 6
const CLUE_HOUNDS_FIND_STRING = "clue_find_part"
const CLUE_HOUNDS_FEEDBACK_STRINGS = ["", "clue_wrong_first", "clue_wrong_second", "clue_reveal_phrase", "clue_reveal_words", "clue_no_phrase", "clue_no_word", "clue_one_word_other", "clue_one_word_others", "clue_many_words_other", "clue_many_words_others", "clue_need_many"]
const CLUE_HOUNDS_PART_KEYS = ["who_what", "did_what", "where", "when", "how", "why", "does_what", "do_what"]
const CLUE_HOUNDS_FIRST_OWN_LABEL_PART = 6
const CLUE_HOUNDS_PART_LABEL_PREFIX = "clue_part_label_"
const CLUE_HOUNDS_PART_MEANING_PREFIX = "clue_part_meaning_"
const CLUE_HOUNDS_HOST_VOICES = "HNDSPK1"
const CLUE_HOUNDS_FEEDBACK_VOICES = "HNDSPK2"
const CLUE_HOUNDS_SENTENCE_VOICES = ["HNDSPK3", "HNDSPK3", "HNDSPK4", "HNDSPK4"]
const CLUE_HOUNDS_SENTENCE_VOICE_BASES = [9217, 9307, 10241, 10371]
const CLUE_HOUNDS_QUESTION_VOICE_BASES = [7177, 7195, 7225, 7251]
const CLUE_HOUNDS_FIND_VOICE_IDS = [7267, 7268, 7271, 7272, 7273, 7274, 7269, 7270]
const CLUE_HOUNDS_PART_VOICE_IDS = [8308, 8309, 8312, 8313, 8314, 8315, 8310, 8311]
const CLUE_HOUNDS_MEANING_VOICE_IDS = [8260, 8261, 8263, 8264, 0, 0, 8262, 8262]
const CLUE_HOUNDS_COUNT_VOICE_BASE = 8314
const CLUE_HOUNDS_CAPTION_VOICE_BASE = 8196
const CLUE_HOUNDS_ANSWER_VOICE_BASE = 8288
const CLUE_HOUNDS_PRAISE_VOICE_IDS = [8279, 8277, 8278, 8280]
const CLUE_HOUNDS_RARE_PRAISE_VOICE_BASE = 8193
const CLUE_HOUNDS_PICTURE_CONTAINER = "RR301"
const CLUE_HOUNDS_PICTURE_SPACING = 92
const CLUE_HOUNDS_STORY_TEXT_POSITION = Vector2i(109, 61)
const CLUE_HOUNDS_STORY_TEXT_WIDTH = 356
const CLUE_HOUNDS_STORY_TEXT_INK = 255
const CLUE_HOUNDS_CAPTION_POSITION = Vector2i(109, 212)
const CLUE_HOUNDS_REREAD_GAP_TICKS = 3
const CLUE_HOUNDS_SOLVED_VOICE_ID = 8279
const CLUE_HOUNDS_TRY_AGAIN_VOICE_ID = 8275
const CLUE_HOUNDS_ANSWER_LINE_VOICE_ID = 8276
const CLUE_HOUNDS_NO_PICTURE_VOICE_ID = 8284
const CLUE_HOUNDS_TRY_AGAIN_STRING = "clue_try_again"
const CLUE_HOUNDS_ANSWER_STRING = "clue_answer"
const CLUE_HOUNDS_NO_PICTURE_STRING = "clue_no_picture"
const CLUE_HOUNDS_CUE_STOP = 0x8000
const CLUE_HOUNDS_INTRO_MOVIES = [
	{"palette": "RR305:5121", "background": "RR305:5122", "sheet": "RR305:5123", "voices": [7169, 7170], "cues": [[0, 0], [51, 0x8000], [51, 1]]},
	{"palette": "RR305:5124", "background": "RR305:5125", "sheet": "RR305:5126", "voices": [7171, 7172], "cues": [[0, 0], [33, 0x8000], [33, 1]]},
	{"palette": "RR304:4097", "background": "RR304:4098", "sheet": "RR304:4099", "voices": [7173, 7174], "cues": [[0, 2], [33, 0x8002], [33, 3]]},
	{"palette": "RR304:4100", "background": "RR304:4101", "sheet": "RR304:4102", "voices": [7175, 7176], "cues": [[0, 5], [23, 0x8005], [23, 6], [25, 0x8006], [25, 7], [35, 8]]},
]
const CLUE_HOUNDS_DEADLINE_MOVIES = [
	{"palette": "RR303:3073", "background": "RR303:3074", "sheet": "RR303:3075", "voices": [], "cues": [[0, 0], [23, 9], [24, 10], [27, 9], [29, 10], [31, 0x8000], [32, 13], [38, 0], [68, 0x8000]]},
	{"palette": "RR303:3076", "background": "RR303:3077", "sheet": "RR303:3078", "voices": [], "cues": [[0, 0], [19, 9], [20, 10], [21, 9], [22, 10], [25, 9], [27, 10], [29, 0x8000], [30, 13], [38, 4], [64, 0x8004]]},
	{"palette": "RR303:3079", "background": "RR303:3080", "sheet": "RR303:3081", "voices": [], "cues": [[0, 4], [18, 0x8004], [19, 13], [27, 9], [30, 10], [31, 9], [32, 10], [33, 9], [34, 10], [36, 9], [39, 10], [41, 11], [41, 9], [41, 12], [43, 10]]},
]

static func clue_host_voice(sound_id: int) -> String:
	return CLUE_HOUNDS_HOST_VOICES + ":" + str(sound_id)

static func clue_picture_sheet(picture: int) -> String:
	return CLUE_HOUNDS_PICTURE_CONTAINER + ":" + str(CLUE_HOUNDS_PICTURE_FIRST + picture)

static func clue_find_voice(part: int) -> String:
	return CLUE_HOUNDS_HOST_VOICES + ":" + str(CLUE_HOUNDS_FIND_VOICE_IDS[part])

static func clue_sentence_voice(level: int, story: int, sentence: int) -> String:
	return CLUE_HOUNDS_SENTENCE_VOICES[level] + ":" + str(CLUE_HOUNDS_SENTENCE_VOICE_BASES[level] + 5 * story + sentence)

static func clue_question_voice(level: int, story: int) -> String:
	return CLUE_HOUNDS_HOST_VOICES + ":" + str(CLUE_HOUNDS_QUESTION_VOICE_BASES[level] + story)

static func clue_feedback_voice(sound_id: int) -> String:
	return CLUE_HOUNDS_FEEDBACK_VOICES + ":" + str(sound_id)

static func clue_part_voice(part: int) -> String:
	return clue_feedback_voice(CLUE_HOUNDS_PART_VOICE_IDS[part])

static func clue_meaning_voice(part: int) -> String:
	var sound_id: int = CLUE_HOUNDS_MEANING_VOICE_IDS[part]
	return clue_feedback_voice(sound_id) if sound_id > 0 else ""

static func clue_count_voice(count: int) -> String:
	return clue_feedback_voice(CLUE_HOUNDS_COUNT_VOICE_BASE + count)

static func clue_caption_voice(picture: int, variant: int) -> String:
	return clue_feedback_voice(CLUE_HOUNDS_CAPTION_VOICE_BASE + 3 * picture + variant)

static func clue_answer_voice(picture: int) -> String:
	return clue_feedback_voice(CLUE_HOUNDS_ANSWER_VOICE_BASE + picture)

static func clue_feedback_voices(feedback: Rr3ClueHoundsRules.Feedback, part: int, count: int) -> Array[String]:
	var voices: Array[String] = []
	match feedback:
		Rr3ClueHoundsRules.Feedback.WRONG_FIRST:
			voices = [clue_feedback_voice(8256), clue_part_voice(part), clue_feedback_voice(8257)]
		Rr3ClueHoundsRules.Feedback.WRONG_SECOND:
			voices = [clue_feedback_voice(8258), clue_part_voice(part), clue_feedback_voice(8259), clue_meaning_voice(part)]
		Rr3ClueHoundsRules.Feedback.REVEAL_PHRASE, Rr3ClueHoundsRules.Feedback.REVEAL_WORDS:
			voices = [clue_feedback_voice(8273), clue_part_voice(part), clue_feedback_voice(8274)]
		Rr3ClueHoundsRules.Feedback.NO_PHRASE:
			voices = [clue_feedback_voice(8265)]
		Rr3ClueHoundsRules.Feedback.NO_WORD:
			voices = [clue_feedback_voice(8282)]
		Rr3ClueHoundsRules.Feedback.ONE_WORD_OTHER, Rr3ClueHoundsRules.Feedback.ONE_WORD_OTHERS:
			voices = [clue_feedback_voice(8266), clue_feedback_voice(8269)]
		Rr3ClueHoundsRules.Feedback.MANY_WORDS_OTHER:
			voices = [clue_feedback_voice(8267), clue_count_voice(count), clue_feedback_voice(8268), clue_feedback_voice(8269)]
		Rr3ClueHoundsRules.Feedback.MANY_WORDS_OTHERS:
			voices = [clue_feedback_voice(8267), clue_count_voice(count), clue_feedback_voice(8268), clue_feedback_voice(8270)]
		Rr3ClueHoundsRules.Feedback.NEED_MANY:
			voices = [clue_feedback_voice(8271), clue_count_voice(count), clue_feedback_voice(8272)]
	voices = voices.filter(func(voice): return voice != "")
	return voices

static func level_instruction_sounds(activity: Activity, level: int) -> Array:
	return LEVEL_INSTRUCTION_SOUNDS[activity * ACTIVITY_LEVEL_COUNT + level]

static func sentence_part_string_name(part: String) -> String:
	return TABLE_SENTENCE_PART_PREFIX + part

static func scoop_desk_voice(desk: int, right: bool, variant: int = 0) -> String:
	var base = SCOOP_RIGHT_VOICE_BASE + variant if right else SCOOP_WRONG_VOICE_BASE
	return SCOOP_VOICE_CONTAINER + ":" + str(base + SCOOP_DESK_VOICE_STEP * desk)

static func scoop_phrase_voice(container: String, sound_id: int) -> String:
	return container + ":" + str(sound_id)

static func scoop_feedback_voice(sound_id: int) -> String:
	return SCOOP_VOICE_CONTAINER + ":" + str(sound_id)

const SNEAK_PEEK_PALETTE = "RR302:2049"
const SNEAK_PEEK_BOARD = "RR302:2050"
const SNEAK_PEEK_PLATES = "RR302:2051"
const SNEAK_PEEK_NEW_STORY_CARD = "RR302:2053"
const SNEAK_PEEK_BOARD_BANK = "SOUNDFX:139"
const SNEAK_PEEK_EFFECT_CHOSEN = 6
const SNEAK_PEEK_EFFECT_QUESTION = 8
const SNEAK_PEEK_EFFECT_CARD = 9
const SNEAK_PEEK_EFFECT_FEEDBACK = 11
const SNEAK_PEEK_BOARD_POSITION = Vector2i(13, 31)
const SNEAK_PEEK_STORY_RECT = Rect2i(56, 31, 383, 213)
const SNEAK_PEEK_STORY_FILL_INK = 2
const SNEAK_PEEK_CHOICE_ORIGIN = Vector2i(60, 32)
const SNEAK_PEEK_CHOICE_WIDTH = 375
const SNEAK_PEEK_CHOICE_INK = 0
const SNEAK_PEEK_HIGHLIGHT_LEFT = 58
const SNEAK_PEEK_HIGHLIGHT_WIDTH = 378
const SNEAK_PEEK_HIGHLIGHT_MARGIN = 2
const SNEAK_PEEK_HIGHLIGHT_INKS = [0, 2]
const SNEAK_PEEK_REVEAL_FILL_INK = 181
const SNEAK_PEEK_REVEAL_TEXT_INK = 2
const SNEAK_PEEK_PLATE_CEL = 0
const SNEAK_PEEK_PLATE_POSITION = Vector2i(96, 209)
const SNEAK_PEEK_PLATE_RECT = Rect2i(96, 209, 403, 81)
const SNEAK_PEEK_PLATE_TEXT_RECT = Rect2i(117, 217, 368, 63)
const SNEAK_PEEK_BUBBLE_CEL = 1
const SNEAK_PEEK_BUBBLE_POSITION = Vector2i(34, 209)
const SNEAK_PEEK_BUBBLE_TEXT_RECT = Rect2i(54, 215, 358, 77)
const SNEAK_PEEK_TEXT_INK = 0
const SNEAK_PEEK_FEEDBACK_CLOSE_RECTS = [Rect2i(0, 31, 512, 269), Rect2i(0, 300, 434, 84)]
const SNEAK_PEEK_CARD_POSITION = Vector2i(72, 42)
const SNEAK_PEEK_CARD_RISE_TICKS = 16
const SNEAK_PEEK_CARD_WAIT_TICKS = 20
const SNEAK_PEEK_CHOICE_DELAY_TICKS = 3
const SNEAK_PEEK_LEFT_REST = Vector3i(6, 13, 217)
const SNEAK_PEEK_RIGHT_REST = Vector3i(2, 437, 280)
const SNEAK_PEEK_RIGHT_STANDING = Vector3i(5, 437, 260)
const SNEAK_PEEK_LEFT_APPEAR = [Vector3i(6, 13, 217), Vector3i(6, 13, 217), Vector3i(7, 13, 217), Vector3i(7, 13, 217), Vector3i(9, 13, 214)]
const SNEAK_PEEK_LEFT_TALK = [Vector3i(8, 13, 214), Vector3i(8, 13, 214), Vector3i(9, 13, 214), Vector3i(9, 13, 214)]
const SNEAK_PEEK_LEFT_LEAVE = [Vector3i(9, 13, 214), Vector3i(7, 13, 217), Vector3i(7, 13, 217), Vector3i(6, 13, 217), Vector3i(6, 13, 217)]
const SNEAK_PEEK_RIGHT_APPEAR = [Vector3i(2, 437, 280), Vector3i(2, 437, 277), Vector3i(2, 437, 274), Vector3i(2, 437, 271), Vector3i(2, 437, 268), Vector3i(2, 437, 265), Vector3i(2, 437, 262), Vector3i(3, 437, 261), Vector3i(5, 437, 260)]
const SNEAK_PEEK_RIGHT_TALK = [Vector3i(4, 437, 260), Vector3i(4, 437, 260), Vector3i(5, 437, 260), Vector3i(5, 437, 260)]
const SNEAK_PEEK_RIGHT_LEAVE = [Vector3i(5, 437, 260), Vector3i(3, 437, 261), Vector3i(3, 437, 262), Vector3i(2, 437, 265), Vector3i(2, 437, 268), Vector3i(2, 437, 271), Vector3i(2, 437, 274), Vector3i(2, 437, 277), Vector3i(2, 437, 280)]
const SNEAK_PEEK_PROMPT_CHOOSE = 10
const SNEAK_PEEK_FIND_STRING = "peek_find_order"
const SNEAK_PEEK_FINISH_STRING = "peek_finish_story"
const SNEAK_PEEK_SEPARATOR_STRING = "peek_order_separator"
const SNEAK_PEEK_PART_LABEL_PREFIX = "peek_part_label_"
const SNEAK_PEEK_FEEDBACK_STRINGS = ["", "peek_chosen_order", "peek_correct_order", "peek_wrong_order", "peek_no_who", "peek_no_verb", "peek_correct_sentence"]
const SNEAK_PEEK_LINE_CONTAINER = "SNEAK1"
const SNEAK_PEEK_SENTENCE_VOICE_BASES = [11312, 12289, 12359, 13313]
const SNEAK_PEEK_SENTENCE_VOICE_CONTAINERS = ["SNEAK1", "SNEAK2", "SNEAK2", "SNEAK3"]
const SNEAK_PEEK_PROMPT_PART_VOICES = [11284, 11285, 11288, 11289, 11291, 11290, 11286, 11287]
const SNEAK_PEEK_FEEDBACK_PART_VOICES = [11271, 11272, 11275, 11276, 11277, 11278, 11273, 11274]
const SNEAK_PEEK_PART_VOICE_DELAY_TICKS = 2
const SNEAK_PEEK_FIND_ORDER_VOICE = 11283
const SNEAK_PEEK_FINISH_VOICE = 11292
const SNEAK_PEEK_FEEDBACK_VOICES = [0, 11265, 11267, 11266, 11268, 11269, 11270]

const SNEAK_PEEK_BUTTONS = "RR302:2052"
const SNEAK_PEEK_EFFECT_BUTTON = 7
const SNEAK_PEEK_EFFECT_BUTTON_MOVE = 10
const SNEAK_PEEK_PROMPT_DONE = 8
const SNEAK_PEEK_PROMPT_CARTOON = 9
const SNEAK_PEEK_PAGE_INK = 0
const SNEAK_PEEK_BUTTON_RECTS = [Rect2i(128, 257, 90, 36), Rect2i(301, 257, 56, 36), Rect2i(225, 257, 68, 36)]
const SNEAK_PEEK_BUTTON_APPEAR = [[0, 1, 2, 3, 4], [5, 6, 7, 8, 9], [12, 13, 14, 15, 16, 17]]
const SNEAK_PEEK_BUTTON_LEAVE = [[4, 3, 2, 1, 0], [9, 8, 7, 6, 5], [16, 15, 14, 13]]
const SNEAK_PEEK_BUTTON_UP_CELS = [4, 9, 17]
const SNEAK_PEEK_BUTTON_PRESSED_CELS = [10, 11, 18]
const SNEAK_PEEK_CARTOON_FILL_INK = 0
const SNEAK_PEEK_CARTOON_SCREEN_RECT = Rect2i(69, 35, 349, 200)
const SNEAK_PEEK_CARTOON_SCREEN_INK = 1
const SNEAK_PEEK_CARTOON_POSITION = Vector2i(69, 35)
const SNEAK_PEEK_CARTOON_SETS = [
	{"bank": "SOUNDFX:199", "palette": "RR302:2118", "backgrounds": ["RR302:2119"], "offset": Vector2i(-2, 2), "sheets": [["RR302:2128"], ["RR302:2129"], ["RR302:2130"], ["RR302:2131"], ["RR302:2132"], ["RR302:2133"], ["RR302:2134"], ["RR302:2135"], ["RR302:2136"], ["RR302:2137"]]},
	{"bank": "SOUNDFX:215", "palette": "RR302:2120", "backgrounds": ["RR302:2121"], "offset": Vector2i(-3, 3), "sheets": [["RR302:2138"], ["RR302:2139"], ["RR302:2140"], ["RR302:2141"], ["RR302:2142"], ["RR302:2143"], ["RR302:2144"], ["RR302:2145"], ["RR302:2146"], ["RR302:2147"]]},
	{"bank": "SOUNDFX:180", "palette": "RR302:2122", "backgrounds": ["RR302:2123", "RR302:2125"], "offset": Vector2i(-3, 3), "sheets": [["RR302:2154", "RR302:2155"], ["RR302:2148", ""], ["RR302:2149", ""], ["RR302:2150", ""], ["RR302:2156", "RR302:2157"], ["", "RR302:2153"], ["RR302:2158", "RR302:2159"], ["RR302:2160", "RR302:2161"], ["RR302:2151", ""], ["RR302:2152", ""]]},
	{"bank": "SOUNDFX:158", "palette": "RR302:2126", "backgrounds": ["RR302:2127"], "offset": Vector2i(0, 0), "sheets": [["RR302:2162"], ["RR302:2164"], ["RR302:2166"], ["RR302:2167"], [""], ["RR302:2169"], ["RR302:2171"], ["RR302:2172"], ["RR302:2173"], ["RR302:2175"]]},
]
const SNEAK_PEEK_MUSIC = "MUSIC:BSPTUNE"
const SNEAK_PEEK_INTRO_MOVIES = [
	[
		{"palette": "RR301:1174", "background": "RR301:1175", "loop": "", "sheets": ["RR301:1176", "RR301:1178", "RR301:1179"], "voices": [[0, 11295], [0, 11296]]},
		{"palette": "RR301:1206", "background": "RR301:1207", "loop": "RR301:1208", "sheets": ["RR301:1209"], "voices": [[20, 11297], [3, 11298]]},
	],
	[
		{"palette": "RR301:1180", "background": "RR301:1181", "loop": "", "sheets": ["RR301:1182", "RR301:1183", "RR301:1184"], "voices": [[20, 11300]]},
		{"palette": "RR301:1210", "background": "RR301:1207", "loop": "RR301:1208", "sheets": ["RR301:1211"], "voices": [[20, 11301], [5, 11302]]},
	],
	[
		{"palette": "RR301:1185", "background": "RR301:1186", "loop": "", "sheets": ["RR301:1187", "RR301:1200"], "voices": [[3, 11304], [3, 11305]]},
		{"palette": "RR301:1212", "background": "RR301:1207", "loop": "RR301:1213", "sheets": ["RR301:1214"], "voices": [[20, 11306]]},
	],
	[
		{"palette": "RR301:1201", "background": "RR301:1202", "loop": "", "sheets": ["RR301:1203", "RR301:1204", "RR301:1205"], "voices": [[20, 11308], [0, 11309]]},
		{"palette": "RR301:1215", "background": "RR301:1207", "loop": "RR301:1213", "sheets": ["RR301:1216"], "voices": [[20, 11310]]},
	],
]
const SNEAK_PEEK_TITLE_PALETTE = "RR301:1217"
const SNEAK_PEEK_TITLE_BACKGROUND = "RR301:1218"
const SNEAK_PEEK_TITLE_VOICES = [11299, 11303, 11307, 11311]
const SNEAK_PEEK_TITLE_VOICE_DELAY_TICKS = 3
const SNEAK_PEEK_TITLE_WAIT_TICKS = 40
const SNEAK_PEEK_DEADLINE_MOVIES = [
	[
		{"palette": "RR307:7169", "background": "RR307:7170", "loop": "", "sheets": ["RR301:1177", "RR307:7171", "RR307:7172"], "voices": []},
		{"palette": "RR301:1180", "background": "RR301:1181", "loop": "", "sheets": ["RR301:1182", "RR301:1183", "RR301:1184"], "voices": []},
	],
	[
		{"palette": "RR307:7169", "background": "RR307:7170", "loop": "", "sheets": ["RR307:7173", "RR307:7174", "RR307:7175"], "voices": []},
		{"palette": "RR301:1185", "background": "RR301:1186", "loop": "", "sheets": ["RR301:1187", "RR301:1200"], "voices": []},
	],
	[
		{"palette": "RR307:7169", "background": "RR307:7170", "loop": "", "sheets": ["RR301:1188", "RR307:7176", "RR307:7177"], "voices": []},
		{"palette": "RR301:1201", "background": "RR301:1202", "loop": "", "sheets": ["RR301:1203", "RR301:1204", "RR301:1205"], "voices": []},
	],
	[
		{"palette": "RR307:7169", "background": "RR307:7170", "loop": "", "sheets": ["RR301:1177", "RR307:7171", "RR307:7172"], "voices": []},
		{"palette": "RR307:7169", "background": "RR307:7170", "loop": "", "sheets": ["RR307:7173", "RR307:7174", "RR307:7175"], "voices": []},
		{"palette": "RR307:7169", "background": "RR307:7170", "loop": "", "sheets": ["RR301:1188", "RR307:7176", "RR307:7177"], "voices": []},
		{"palette": "RR301:1201", "background": "RR301:1202", "loop": "", "sheets": ["RR301:1203", "RR301:1204", "RR301:1205"], "voices": []},
	],
]

static func peek_line_voice(sound_id: int) -> String:
	return SNEAK_PEEK_LINE_CONTAINER + ":" + str(sound_id)

static func peek_sentence_voice(level: int, story: int, question: int) -> String:
	var sound_id: int = SNEAK_PEEK_SENTENCE_VOICE_BASES[level] + Rr3SneakPeekRules.QUESTION_COUNT * story + question
	return SNEAK_PEEK_SENTENCE_VOICE_CONTAINERS[level] + ":" + str(sound_id)

static func peek_prompt_voices(kind: Rr3SneakPeekRules.Kind, parts: Array, with_intro: bool) -> Array:
	if kind == Rr3SneakPeekRules.Kind.ENDING:
		return [0, peek_line_voice(SNEAK_PEEK_FINISH_VOICE)]
	var entries: Array = [0, peek_line_voice(SNEAK_PEEK_FIND_ORDER_VOICE)] if with_intro else []
	entries.append_array(_peek_part_voices(SNEAK_PEEK_PROMPT_PART_VOICES, parts))
	return entries

static func peek_feedback_voices(feedback: Rr3SneakPeekRules.Feedback, parts: Array) -> Array:
	var entries: Array = [0, peek_line_voice(SNEAK_PEEK_FEEDBACK_VOICES[feedback])]
	if feedback == Rr3SneakPeekRules.Feedback.CHOSEN_ORDER or feedback == Rr3SneakPeekRules.Feedback.CORRECT_ORDER:
		entries.append_array(_peek_part_voices(SNEAK_PEEK_FEEDBACK_PART_VOICES, parts))
	return entries

static func _peek_part_voices(sound_ids: Array, parts: Array) -> Array:
	var entries: Array = []
	for ii in parts.size():
		entries.append_array([0 if ii == 0 else SNEAK_PEEK_PART_VOICE_DELAY_TICKS, peek_line_voice(sound_ids[parts[ii]])])
	return entries
const ED_WORDS_PALETTE = "RR300:140"
const ED_WORDS_BUTTONS = "RR300:141"
const ED_WORDS_BUBBLE = "RR300:142"
const ED_WORDS_PRAISE_WORDS = "RR300:143"
const ED_WORDS_RABBIT = "RR300:144"
const ED_WORDS_BOARD_BANK = "SOUNDFX:112"
const ED_WORDS_MOVIE_BANK = "SOUNDFX:130"
const ED_WORDS_EFFECT_POINT = 5
const ED_WORDS_EFFECT_KEY = 6
const ED_WORDS_EFFECT_CHOSEN = 7
const ED_WORDS_EFFECT_BUBBLE = 12
const ED_WORDS_EFFECT_DONE = 13
const ED_WORDS_STORY_RECT = Rect2i(13, 31, 486, 198)
const ED_WORDS_STORY_TEXT_ORIGIN = Vector2i(13, 31)
const ED_WORDS_STORY_WIDTH = 458
const ED_WORDS_STORY_VISIBLE_HEIGHT = 192
const ED_WORDS_BLANK_SCROLL_MARGIN = 77
const ED_WORDS_STORY_FILL_INK = 160
const ED_WORDS_STORY_INK = 13
const ED_WORDS_PHRASE_INK_IN_STORY = 96
const ED_WORDS_BLANK_FILL_INK = 22
const ED_WORDS_DIVIDER_RECT = Rect2i(13, 228, 486, 1)
const ED_WORDS_DIVIDER_INK = 14
const ED_WORDS_PART_PANEL_RECT = Rect2i(13, 229, 486, 63)
const ED_WORDS_PART_PANEL_INK = 93
const ED_WORDS_PART_BUTTON_RECTS = [Rect2i(88, 235, 74, 52), Rect2i(221, 235, 74, 52), Rect2i(349, 235, 74, 52)]
const ED_WORDS_DONE_RECT = Rect2i(221, 235, 74, 52)
const ED_WORDS_DONE_CEL = 8
const ED_WORDS_PHRASE_PANEL_INK = 160
const ED_WORDS_LABEL_BOX_RECT = Rect2i(13, 229, 80, 63)
const ED_WORDS_LABEL_BOX_INK = 180
const ED_WORDS_LABEL_LINE_X = 93
const ED_WORDS_PHRASE_ROW_RECTS = [Rect2i(95, 229, 404, 21), Rect2i(95, 250, 404, 21), Rect2i(95, 271, 404, 21)]
const ED_WORDS_PHRASE_INK = 22
const ED_WORDS_ENTRY_WIDTH = 365
const ED_WORDS_ENTRY_CONFIRM_RECT = Rect2i(0, 300, 434, 84)
const ED_WORDS_HIGHLIGHT_REMAP = {160: 22, 22: 160, 13: 180, 180: 13, 170: 32, 32: 170, 57: 201, 201: 57, 5: 108, 108: 5}
const ED_WORDS_SCROLL_BAR_RECT = Rect2i(477, 31, 22, 197)
const ED_WORDS_SCROLL_PAGE = 9
const ED_WORDS_SCROLL_INK = 13
const ED_WORDS_SCROLL_TRACK_INK = 93
const ED_WORDS_SCROLL_DISABLED_INK = 14
const ED_WORDS_BUBBLE_POSITION = Vector2i(160, 38)
const ED_WORDS_BUBBLE_AREA = Rect2i(160, 38, 323, 104)
const ED_WORDS_BUBBLE_TEXT_RECT = Rect2i(200, 54, 256, 77)
const ED_WORDS_BUBBLE_INK = 0
const ED_WORDS_CLOSE_RECTS = [Rect2i(0, 31, 512, 269), Rect2i(0, 300, 434, 84)]
const ED_WORDS_FEEDBACK_TRACKS = [0, 1, 2]
const ED_WORDS_PRAISE_TRACK_BASES = [3, 11, 19]
const ED_WORDS_PROMPT_PART = 0
const ED_WORDS_PROMPT_PHRASE = 11
const ED_WORDS_PROMPT_FEEDBACK = 1
const ED_WORDS_PROMPT_CLOSE = 7
const ED_WORDS_PART_DELAY_TICKS = 8
const ED_WORDS_DONE_TICKS = 5
const ED_WORDS_PART_KEYS = CLUE_HOUNDS_PART_KEYS
const ED_WORDS_TYPE_OWN_STRING = "ed_words_type_own"
const ED_WORDS_BOX_LABEL_PREFIX = "ed_words_box_label_"
const ED_WORDS_FEEDBACK_STRINGS = ["", "ed_words_has_part", "ed_words_wrong_part", "ed_words_needs_other", "ed_words_needs_place", "ed_words_needs_time", "ed_words_needs_way", "ed_words_needs_reason", "ed_words_needs_part"]
const ED_WORDS_VOICE_CONTAINER = "SNEAK3"
const ED_WORDS_INTRO_LINE_FIRST = 13422
const ED_WORDS_INTRO_LINE_COUNT = 7
const ED_WORDS_PART_VOICE_IDS = [2065, 2066, 2069, 2070, 2072, 2071, 2068, 2067]
const ED_WORDS_PRAISE_VOICE_IDS = [13418, 13420, 13419]
const ED_WORDS_HAS_PART_VOICE_IDS = [13407, 13408]
const ED_WORDS_NEEDS_PART_VOICE_IDS = [13415, 13416]
const ED_WORDS_FEEDBACK_VOICE_IDS = [0, 0, 13409, 13410, 13412, 13411, 13413, 13414, 0]
const ED_WORDS_INTRO_VOICE_IDS = [13403, 13404, 13405, 13406]
const ED_WORDS_INTRO_MOVIES = [
	{"palette": "RR306:6145", "background": "RR306:6146", "loop": "", "groups": [["RR306:6147"], ["RR306:6149"], ["RR306:6150"]]},
	{"palette": "RR306:6151", "background": "RR306:6152", "loop": "", "groups": [["RR306:6153"], ["RR306:6154"], ["RR306:6155"]]},
	{"palette": "RR306:6156", "background": "RR306:6157", "loop": "", "groups": [["RR306:6158"], ["RR306:6159"]]},
	{"palette": "RR306:6160", "background": "RR306:6161", "loop": "", "groups": [["RR306:6162", "RR306:6163", "RR306:6164", "RR306:6165"]]},
]
const ED_WORDS_DEADLINE_MOVIES = [
	[
		{"palette": "RR307:7178", "background": "RR307:7179", "loop": "RR307:7189", "groups": [["RR306:6147"], ["RR307:7180"], ["RR307:7181"], ["RR307:7182"]]},
		{"palette": "RR306:6151", "background": "RR306:6152", "loop": "", "groups": [["RR306:6153"], ["RR306:6154"], ["RR306:6155"]]},
	],
	[
		{"palette": "RR307:7178", "background": "RR307:7179", "loop": "RR307:7190", "groups": [["RR306:6153"], ["RR307:7183"], ["RR307:7184"], ["RR307:7185"]]},
		{"palette": "RR306:6156", "background": "RR306:6157", "loop": "", "groups": [["RR306:6158"], ["RR306:6159"]]},
	],
	[
		{"palette": "RR307:7178", "background": "RR307:7179", "loop": "RR307:7191", "groups": [["RR307:7186"], ["RR307:7187"], ["RR307:7188"]]},
		{"palette": "RR306:6160", "background": "RR306:6161", "loop": "", "groups": [["RR306:6162", "RR306:6163", "RR306:6164", "RR306:6165"]]},
	],
	[
		{"palette": "RR307:7178", "background": "RR307:7179", "loop": "RR307:7189", "groups": [["RR306:6147"], ["RR307:7180"], ["RR307:7181"], ["RR307:7182"]]},
		{"palette": "RR307:7178", "background": "RR307:7179", "loop": "RR307:7190", "groups": [["RR306:6153"], ["RR307:7183"], ["RR307:7184"], ["RR307:7185"]]},
		{"palette": "RR307:7178", "background": "RR307:7179", "loop": "RR307:7191", "groups": [["RR307:7186"], ["RR307:7187"], ["RR307:7188"]]},
		{"palette": "RR306:6160", "background": "RR306:6161", "loop": "", "groups": [["RR306:6162", "RR306:6163", "RR306:6164", "RR306:6165"]]},
	],
]

static func ed_words_voice(clip: int) -> String:
	return ED_WORDS_VOICE_CONTAINER + ":" + str(clip)

static func ed_words_part_voice(part: int) -> String:
	return SCOOP_VOICE_CONTAINER + ":" + str(ED_WORDS_PART_VOICE_IDS[part])

static func ed_words_feedback_voices(feedback: Rr3EdWordsRules.Feedback, part: int) -> Array:
	var clips: Array = []
	if feedback == Rr3EdWordsRules.Feedback.HAS_PART or feedback == Rr3EdWordsRules.Feedback.NEEDS_PART:
		var frame_ids: Array = ED_WORDS_HAS_PART_VOICE_IDS if feedback == Rr3EdWordsRules.Feedback.HAS_PART else ED_WORDS_NEEDS_PART_VOICE_IDS
		clips = [ed_words_voice(frame_ids[0]), ed_words_part_voice(part), ed_words_voice(frame_ids[1])]
	elif feedback != Rr3EdWordsRules.Feedback.NONE:
		clips = [ed_words_voice(ED_WORDS_FEEDBACK_VOICE_IDS[feedback])]
	var entries: Array = []
	for clip in clips:
		entries.append_array([0, clip])
	return entries
