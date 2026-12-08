class_name Rr2WordMineScripts
extends RefCounted

enum Action { SPEAK, SEND, TYPE, WIPE, NEW_ROUND }

const BODY_CUE = 100
const CUE_BODY_TRACK = 3
const FAMILY_ANSWER_LIST = [2]
const SIGN_LABEL_LINE = "label"
const COMPOUND_LINE = "compound"
const GIVEN_HALF_LINE = "half"
const ANSWER_LINE = "answer"
const OUTRO_LINE = "outro"
const PRAISE_VARIANT = -4
const PRAISE_SECOND_HALF = -3
const PRAISE_END = -2
const PRAISE_BURST = -1
const FIRST_PRAISE = [1, 3, 3, 3, 0, 0, 1, 2, 1, 3, 1, 0, 0, 0, 0, -3]
const FIRST_PRAISE_SECOND_HALF = [2, 2, 3, 0, -1, -2]
const SILENT_PRAISE = [0, -4, -1, -2]
const PRAISES = [
	[2, 3, 2, 3, 1, 0, -4, -1, -2],
	[1, 1, 2, 2, 3, 0, -4, -1, -2],
	[1, 1, 2, 0, -4, -1, -2],
	[1, 1, 2, 3, 2, 2, 0, -4, -1, -2],
	[3, 3, 0, -4, -1, -2],
	[3, 3, 0, -4, -1, -2],
	[1, 1, 2, 3, 2, 0, -4, -1, -2],
	[1, 1, 2, 3, 2, 0, -4, -1, -2],
	[1, 1, 2, 3, 2, 1, 3, 0, -4, -1, -2],
]
const MAIN_LISTS = [
	[[6, 2, 0], [5, 2, 2, 0, 0], [1, 1, 4, 1, 1, 4, 3, 0, 0, 0], [2, 2, 0, 0, 0], [1, 1, 5, 1, 3, 100, 1, 1, 2, 2, 0, 0, 0, 0], [2, 0, 0, 0, 0], [2, 0, 2, 0, 2, 0, 0, 2, 2, 0, 0, 0, 0], [0, 0, 0, 2, 0, 0, 0, 0, 0, 0], [1, 5, 1, 0, 0, 0, 0], [1, 5, 1, 1, 2, 0, 1, 5, 3], [0, 0, 0, 0, 0], [4, 2, 1, 2, 1, 3, 0, 0]],
	[[6, 2, 0], [2, 2, 0, 0, 0], [2, 1, 1, 1, 1, 1, 4, 3, 0, 0, 0], [2, 0, 0, 0, 0], [5, 1, 2, 1, 1, 1, 5, 0, 0, 0, 0], [1, 0, 0], [1, 0, 0, 0, 0, 2, 0, 0, 0, 0, 2, 0, 2, 0, 0, 0, 0, 0], [2, 3, 0, 0, 0], [1, 5, 1, 1, 2, 0, 1, 5, 3]],
	[[6, 2, 0], [1, 2, 0, 0, 0], [2, 1, 1, 1, 1, 1, 4, 3, 0, 0, 0], [1, 0, 0, 0, 0], [5, 1, 2, 1, 1, 1, 5, 0, 0, 0, 0], [1, 0, 0], [1, 0, 0, 0, 0, 2, 0, 0, 0, 2, 0, 2, 0, 0, 0], [2, 3, 0, 0, 0], [1, 5, 1, 1, 2, 0, 1, 5, 3]],
	[[6, 2, 0], [1, 2, 0, 0, 0], [2, 1, 5, 1, 4, 1, 1, 4, 3, 0, 0, 0], [1, 0, 0, 0, 0], [4, 1, 2, 1, 1, 1, 5, 0, 0, 0, 0], [2, 0, 2, 0, 2, 0, 2, 0, 0], [1, 0, 2, 0, 0, 2, 0, 2, 0, 0], [1, 5, 1, 0, 0, 0, 0], [1, 5, 1, 1, 2, 0, 1, 5, 3], [4, 1, 2, 1, 1, 1, 1, 5, 2, 3, 0, 0], [0, 0]],
]
const ALTERNATE_LISTS = [
	[[2, 4, 2, 0, 0], [2, 0, 0]],
	[[2, 4, 2, 0, 0], [2, 0, 0], [4, 2, 1, 1, 1, 1, 1, 0, 0, 0], [4, 1, 1, 1, 5, 1, 1, 4, 1, 1, 4, 1, 1, 5, 0, 0, 0]],
	[[2, 4, 2, 0, 0], [2, 0, 0], [4, 2, 1, 1, 1, 1, 1, 0, 0, 0], [4, 1, 1, 1, 5, 1, 1, 4, 1, 1, 4, 1, 1, 5, 0, 0, 0]],
	[[4, 1, 3, 1, 1, 2, 1, 1, 5, 1, 5, 0, 0, 0, 0], [2, 0, 0, 0, 0], [3, 4, 1, 1, 2, 1, 4, 5, 1, 2, 1, 1, 2, 1, 2, 5, 2, 5, 0, 0]],
]
const PAIR_MOUTHS = [[2, 3, 2, 3], [2, 3, 2, 3], [2, 6, 1, 6], [2, 2, 1, 2], [6, 2, 6, 2], [2, 2, 1, 2], [2, 2, 1, 2], [2, 2, 1, 2], [6, 2, 6, 2], [2, 2, 1, 2], [5, 4, 5, 4], [5, 2, 5, 1], [5, 4, 5, 4], [6, 4, 6, 4], [2, 4, 2, 4], [6, 4, 6, 4], [2, 4, 2, 4], [4, 4, 4, 4], [5, 6, 5, 6], [6, 2, 6, 2], [5, 5, 5, 5], [1, 1, 1, 1], [4, 6, 4, 6], [2, 2, 2, 2], [2, 2, 2, 2], [4, 2, 4, 2], [5, 5, 5, 5], [5, 2, 5, 2], [2, 5, 2, 5], [2, 5, 2, 5], [6, 2, 6, 2], [5, 5, 5, 5], [2, 5, 2, 5], [5, 2, 5, 2], [2, 5, 2, 5], [3, 6, 2, 6], [5, 2, 5, 2], [3, 6, 2, 6], [5, 3, 5, 2], [5, 2, 5, 2], [2, 3, 2, 2], [6, 6, 6, 4], [4, 4, 4, 4]]
const INTRO_LESSONS = [
	[
		{"body": 1, "main": 0, "line": 0},
		{"main": 1, "line": 1},
		{"main": 2, "line": 2},
		{"body": 5, "main": 3, "line": COMPOUND_LINE},
		{"highlight": true, "mark": 3, "body": 5, "main": 4, "line": 3},
		{"main": 5, "line": 4},
		{"action": Action.SEND, "tile": 3},
		{"main": 6, "line": 5},
		{"body": 0, "burst": true, "main": 7, "line": 6},
		{"main": 8, "line": 7},
		{"action": Action.WIPE},
		{"action": Action.NEW_ROUND, "main": 9, "line": OUTRO_LINE},
		{"body": 6},
	],
	[
		{"body": 1, "main": 0, "line": 0},
		{"main": 1, "line": 1},
		{"main": 2, "line": 2},
		{"highlight": true, "body": 5, "main": 3, "line": SIGN_LABEL_LINE},
		{"body": 3, "mark": 3, "main": 4, "line": 3},
		{"main": 5, "line": 4},
		{"action": Action.SEND, "tile": 3},
		{"main": 6, "line": 5},
		{"body": 0, "burst": true, "main": 7, "line": 6},
		{"action": Action.WIPE},
		{"action": Action.NEW_ROUND, "main": 8, "line": OUTRO_LINE},
		{"body": 6},
	],
	[
		{"body": 1, "main": 0, "line": 0},
		{"body": 0, "main": 1, "line": 1},
		{"main": 2, "line": 2},
		{"highlight": true, "body": 5, "main": 3, "line": SIGN_LABEL_LINE},
		{"body": 3, "mark": 3, "main": 4, "line": 3},
		{"main": 5, "line": 4},
		{"action": Action.SEND, "tile": 3},
		{"main": 6, "line": 5},
		{"burst": true, "main": 7, "line": 6},
		{"action": Action.WIPE},
		{"action": Action.NEW_ROUND, "main": 8, "line": OUTRO_LINE},
		{"body": 6},
	],
	[
		{"body": 1, "main": 0, "line": 0},
		{"body": 0, "main": 1, "line": 1},
		{"main": 2, "line": 2},
		{"highlight": true, "body": 5, "main": 3, "line": 3},
		{"body": 0, "main": 4, "line": 4},
		{"action": Action.TYPE, "body": 0, "letters": "irp", "main": 10},
		{"body": 5, "main": 5, "line": 5},
		{"action": Action.SEND, "body": 0, "tile": 0},
		{"main": 6, "line": 6},
		{"body": 0, "burst": true, "main": 7, "line": 7},
		{"action": Action.WIPE},
		{"action": Action.NEW_ROUND, "main": 8, "line": OUTRO_LINE},
		{"body": 6},
	],
]
const FAMILY_PANEL_HELP = [
	{"highlight": true, "body": 5, "alternate": 2, "line": 0},
	{"body": 5, "alternate": 1, "line": SIGN_LABEL_LINE},
	{"body": 3, "alternate": 3, "line": 1},
	{"body": 0, "alternate": 0, "line": 2},
	{"body": 0, "alternate": 1, "line": ANSWER_LINE},
]
const PANEL_HELPS = [
	[
		{"body": 0, "alternate": 0, "line": 0},
		{"body": 5, "mouths": true, "line": COMPOUND_LINE},
	],
	FAMILY_PANEL_HELP,
	FAMILY_PANEL_HELP,
	[
		{"body": 5, "alternate": 0, "line": 0},
	],
]
const REPEAT_HELPS = [
	[
		{"body": 5, "main": 2, "line": 0},
		{"highlight": true, "body": 5, "main": 11, "line": 1},
	],
	[
		{"body": 5, "main": 2, "line": 0},
		{"highlight": true, "body": 5, "main": 3, "line": SIGN_LABEL_LINE},
		{"body": 3, "main": 4, "line": 1},
		{"body": 0, "alternate": 0, "line": 2},
		{"body": 0, "alternate": 1, "line": ANSWER_LINE},
	],
	[
		{"body": 5, "main": 2, "line": 0},
		{"highlight": true, "body": 5, "alternate": 1, "line": SIGN_LABEL_LINE},
		{"body": 3, "main": 4, "line": 1},
		{"body": 0, "alternate": 0, "line": 2},
		{"body": 0, "alternate": 1, "line": ANSWER_LINE},
	],
	[
		{"body": 5, "main": 2, "line": 0},
		{"highlight": true, "body": 5, "alternate": 1, "line": SIGN_LABEL_LINE},
		{"body": 5, "alternate": 2, "line": 1},
	],
]
const SIGN_WORDS = [
	{"mouth": true, "line": GIVEN_HALF_LINE},
	{"mouths": true, "line": COMPOUND_LINE},
]
