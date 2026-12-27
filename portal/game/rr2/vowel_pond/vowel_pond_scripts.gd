class_name Rr2VowelPondScripts
extends RefCounted

const ENTER = "enter"
const FISH = "fish"
const KIND = "kind"
const NAME = "name"
const SOUND = "sound"
const PHRASE = "phrase"
const TARGET = "target"

const ANNOUNCEMENT = [ENTER, KIND, [5, 3, 3], NAME, [6, 3, 3], SOUND, [5, 3, 3], PHRASE, [5, 8, 3, 3], FISH, TARGET, [7, 3, 3]]
const SILENT_ANNOUNCEMENT = [ENTER, FISH]
const LABEL_NAMING = [ENTER, KIND, [5, 3, 3], NAME, [6, 3, 3], SOUND, [5, 3, 3]]

const CATCH_FACE_TRACK = 3
const SETTLED_FACE_TRACK = 1

const BLINK_LEFT = "blink_left"
const BLINK_BOTH = "blink_both"
const BLINK_OFF = "blink_off"
const ANNOUNCE = "announce"
const FISH_WORD = "fish_word"
const DEMO_CATCH = "demo_catch"
const NEW_ROUND = "new_round"
const MATCHING_WORD = "matching_word"

const LABEL_INTRODUCTION = [2, 2, 2, 3, 3, 2, 2, 4]
const PAIR_LABEL_INTRODUCTION = [2, 2, 2, 3, 2, 3, 3, 2, 2, 4]
const MIXED_AFTER_LABEL = [2, 2, 2, 3, 0, 2, 2, 2, 2, 4, 1, 1]
const LONG_CATCH_EXPLANATION = [2, 2, 2, 3, 2, 2, 3, 4, 4, 1]
const PAIR_LEFT_BUCKET = [2, 2, 3, 2, 2, 2, 2, 2, 4, 4, 4, 1, 1]
const PAIR_RIGHT_BUCKET = [2, 2, 3, 2, 2, 2, 2, 2, 3, 3, 4, 1, 1]
const LESSON_FAREWELL = [2, 2, 2, 2, 4, 0, 2, 2, 3, 1, 1]
const SHORT_HELP_EXAMPLE = [3, 4, 2, 3, 2, 2, 2, 2, 4, 1, 1]
const LONG_HELP_EXAMPLE = [3, 4, 2, 2, 2, 2, 2, 4, 1, 1]
const TRY_ONE = [2, 2, 2, 4, 1]

const LESSONS = [
	[0, [2, 2, 4, 1], 1, [3, 4, 1, 1], BLINK_LEFT, 2, LABEL_INTRODUCTION, BLINK_OFF, [1, 1], ANNOUNCE, [1, 1], 3, [2, 2, 4, 2, 2, 3, 4, 4, 1], FISH_WORD, [3, 1], DEMO_CATCH, [1, 1], 4, [2, 2, 3, 1], NEW_ROUND, 5, LESSON_FAREWELL],
	[0, [2, 2, 4, 1], 1, [3, 4, 1, 1], BLINK_LEFT, 2, LABEL_INTRODUCTION, BLINK_OFF, [1, 1], ANNOUNCE, [1, 1], 3, LONG_CATCH_EXPLANATION, FISH_WORD, [3, 1], DEMO_CATCH, [1, 1], 4, [2, 3, 1], NEW_ROUND, 5, LESSON_FAREWELL],
	[0, [2, 2, 3, 1], 1, [3, 0, 2, 3, 4, 1, 1], BLINK_LEFT, 2, LABEL_INTRODUCTION, BLINK_OFF, MIXED_AFTER_LABEL, ANNOUNCE, [1, 1], 3, LONG_CATCH_EXPLANATION, FISH_WORD, [3, 1], DEMO_CATCH, [1, 1], 4, [2, 3, 1], NEW_ROUND, 5, LESSON_FAREWELL],
	[0, [2, 2, 3, 1], 1, [3, 2, 3, 4, 0, 3, 2, 3, 4, 1, 1], BLINK_BOTH, 2, PAIR_LABEL_INTRODUCTION, BLINK_OFF, [1, 1], 3, PAIR_LEFT_BUCKET, 4, PAIR_RIGHT_BUCKET, 5, [2, 2, 2, 3, 1, 1], NEW_ROUND, 6, LESSON_FAREWELL],
]

const REPEAT_HELP = [
	[BLINK_LEFT, 0, LABEL_INTRODUCTION, BLINK_OFF, [1, 1], 1, LONG_CATCH_EXPLANATION, 2, TRY_ONE, MATCHING_WORD, [3, 1]],
	[BLINK_LEFT, 0, LABEL_INTRODUCTION, BLINK_OFF, [1, 1], 1, LONG_CATCH_EXPLANATION, 2, TRY_ONE, MATCHING_WORD, [3, 1]],
	[BLINK_LEFT, 0, LABEL_INTRODUCTION, BLINK_OFF, MIXED_AFTER_LABEL, 1, LONG_CATCH_EXPLANATION, 2, TRY_ONE, MATCHING_WORD, [3, 1]],
	[BLINK_BOTH, 0, PAIR_LABEL_INTRODUCTION, BLINK_OFF, [1, 1], 1, PAIR_LEFT_BUCKET, 2, PAIR_RIGHT_BUCKET],
]

const SHORT_HELP = [0, [2, 2, 2, 3, 2, 2, 2, 2, 4, 2, 3, 1, 1], 1, SHORT_HELP_EXAMPLE, 2, TRY_ONE, MATCHING_WORD, [3, 1]]
const LONG_HELP = [0, [2, 2, 2, 2, 2, 2, 2, 2, 2, 3, 2, 4, 1, 1], 1, LONG_HELP_EXAMPLE, 2, TRY_ONE, MATCHING_WORD, [3, 1]]
const PAIR_HELP = [0, [2, 3, 2, 3, 4, 3, 2, 2, 2, 2, 4, 1, 1], 1, SHORT_HELP_EXAMPLE, 2, LONG_HELP_EXAMPLE]
const FISH_CLICK_HELP = [0, [2, 2, 3, 2, 2, 2, 3, 1]]

const FULL_SHORE_LINE = [0, [2, 3, 3, 2, 2, 4, 1, 1, 1]]
const NEXT_GEM_LINE = [0, [2, 2, 2, 3, 2, 2, 2, 4, 1]]

const FIRST_PRAISE = [0, [5, 5, 8, 5, 3, 6, 5, 5, 5, 5, 7, 3, 3], 1, [5, 5, 6, 8, 3, 3, 3]]
const FIRST_PAIR_PRAISE = [ENTER, 0, [5, 5, 8, 5, 3, 5, 5, 5, 5, 5, 7, 3, 3], 1, [5, 5, 6, 8, 3]]
const PAIR_OPENING_PRAISE = [ENTER, 0, [5, 5, 8, 5, 3, 5, 5, 5, 5, 5, 7, 3]]
const PRAISES = [
	[0, [5, 5, 5, 8, 3]],
	[0, [5, 5, 5, 3]],
	[0, [7, 8, 3]],
	[0, [5, 5, 6, 8, 3]],
	[0, [6, 8, 3]],
	[0, [7, 8, 3]],
]
