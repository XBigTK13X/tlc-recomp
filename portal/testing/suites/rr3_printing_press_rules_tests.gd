extends RefCounted

const ADVANCE = 10
const LINE_CHARACTERS = 34
const SIZES = {
	Rr3PressRules.Picture.LEFT_MASTHEAD: Vector2i(338, 142),
	Rr3PressRules.Picture.RIGHT_MASTHEAD: Vector2i(338, 142),
	Rr3PressRules.Picture.SCOOP_HEADLINE: Vector2i(201, 50),
	Rr3PressRules.Picture.CLUE_HEADLINE: Vector2i(343, 50),
	Rr3PressRules.Picture.PEEK_HEADLINE: Vector2i(100, 50),
	Rr3PressRules.Picture.ED_HEADLINE: Vector2i(100, 50),
	Rr3PressRules.Picture.END_STRIP: Vector2i(194, 19),
}
const HEADINGS = {
	Rr3PressRules.Story.SCOOP: "Zub",
	Rr3PressRules.Story.CLUE_HOUNDS: "Mib",
	Rr3PressRules.Story.SNEAK_PEEK: "Quib",
	Rr3PressRules.Story.ED_WORDS: "Vask",
}

func run(runner: Node) -> void:
	_test_scoop_paper_text(runner)
	_test_stripped_paper_text(runner)
	_test_wrap_at_space(runner)
	_test_wrap_without_space(runner)
	_test_wrap_exact_width(runner)
	_test_wrap_controls(runner)
	_test_wrap_breaks(runner)
	_test_row_order(runner)
	_test_picture_rows(runner)
	_test_picture_positions(runner)
	_test_fixed_rows(runner)
	_test_view_row(runner)
	_test_visible_lines(runner)
	_test_continuation_shift(runner)
	_test_scrolling(runner)
	_test_date_text(runner)
	_test_print_rows(runner)
	_test_unprinted_rows(runner)
	_test_export_text(runner)

func _rules() -> Rr3PressRules:
	return Rr3PressRules.create(func(_code: int) -> int: return ADVANCE, SIZES)

func _control(code: int) -> String:
	return String.chr(0xff) + String.chr(code) + String.chr(0xff)

func _numbered_lines(prefix: String, count: int) -> String:
	var lines = PackedStringArray()
	for ii in count:
		lines.append("%s%d" % [prefix, ii])
	return "\r".join(lines)

func _built(scoop: String = "zub", clue: String = "mib", peek: String = "quib", ed_words: String = "vask") -> Rr3PressRules:
	var rules = _rules()
	var stories = {
		Rr3PressRules.Story.SCOOP: scoop,
		Rr3PressRules.Story.CLUE_HOUNDS: clue,
		Rr3PressRules.Story.SNEAK_PEEK: peek,
		Rr3PressRules.Story.ED_WORDS: ed_words,
	}
	rules.build_page(stories, "by Blorp", "florn", "trel")
	return rules

func _filled() -> Rr3PressRules:
	return _built(_numbered_lines("s", 14), _numbered_lines("c", 20), _numbered_lines("p", 9), _numbered_lines("e", 25))

func _test_scoop_paper_text(runner: Node) -> void:
	var raw = "%s zub " + _control(2) + "%s" + _control(2)
	var treated = Rr3PressRules.paper_text(Rr3PressRules.Story.SCOOP, raw, "Blorp")
	runner.assert_true(treated == "Blorp zub " + _control(2) + "Blorp" + _control(2), "press scoop text fills every name and keeps controls")

func _test_stripped_paper_text(runner: Node) -> void:
	var raw = "zub %s " + _control(2) + "mib" + _control(2) + "\r" + String.chr(0xff) + String.chr(3) + String.chr(7) + String.chr(0xff) + "quib"
	for story in [Rr3PressRules.Story.CLUE_HOUNDS, Rr3PressRules.Story.SNEAK_PEEK, Rr3PressRules.Story.ED_WORDS]:
		runner.assert_true(Rr3PressRules.paper_text(story, raw, "Blorp") == "zub %s mib\rquib", "press story %d loses only controls" % story)

func _test_wrap_at_space(runner: Node) -> void:
	var lines = _rules().wrap("a".repeat(20) + " " + "b".repeat(10) + "   " + "c".repeat(8))
	runner.assert_true(lines == PackedStringArray(["a".repeat(20) + " " + "b".repeat(10) + "  ", "c".repeat(8)]), "press wrap breaks at the last space and drops the run")

func _test_wrap_without_space(runner: Node) -> void:
	var lines = _rules().wrap("a".repeat(LINE_CHARACTERS) + "bcd")
	runner.assert_true(lines == PackedStringArray(["a".repeat(LINE_CHARACTERS), "bcd"]), "press wrap gives the crossing character to the next line")

func _test_wrap_exact_width(runner: Node) -> void:
	var exact = "a".repeat(10) + " " + "b".repeat(23)
	runner.assert_true(_rules().wrap(exact) == PackedStringArray([exact]), "press wrap keeps a line of exactly the page width")

func _test_wrap_controls(runner: Node) -> void:
	var exact = _control(2) + "a".repeat(LINE_CHARACTERS) + _control(2)
	runner.assert_true(_rules().wrap(exact) == PackedStringArray([exact]), "press wrap gives controls no width")

func _test_wrap_breaks(runner: Node) -> void:
	var rules = _rules()
	runner.assert_true(rules.wrap("zub\rmib\nquib\r") == PackedStringArray(["zub", "mib", "quib"]), "press wrap ends lines at returns and line feeds")
	runner.assert_true(rules.wrap("zub\r\rmib") == PackedStringArray(["zub", "", "mib"]), "press wrap keeps one empty line for a double return")
	runner.assert_true(rules.wrap("").is_empty(), "press wrap of nothing has no lines")

func _test_row_order(runner: Node) -> void:
	var rules = _built(_numbered_lines("s", 15), _numbered_lines("c", 2))
	runner.assert_true(rules.rows.size() == Rr3PressRules.ROW_COUNT, "press page has every row")
	runner.assert_true(rules.rows[14].text == "s0" and rules.rows[27].text == "s13", "press scoop fills its slot")
	runner.assert_true(rules.rows[28].kind == Rr3PressRow.Kind.PICTURE and rules.rows[28].picture == Rr3PressRules.Picture.CLUE_HEADLINE, "press clue headline cuts the fifteenth scoop line")
	runner.assert_true(rules.rows[32].text == "c0" and rules.rows[67].text == "quib" and rules.rows[80].text == "vask", "press stories start on their rows")

func _test_picture_rows(runner: Node) -> void:
	var rules = _built()
	var kinds_match = true
	for ii in range(1, 6):
		kinds_match = kinds_match and rules.rows[ii].kind == Rr3PressRow.Kind.CONTINUATION and rules.rows[ii].owner == 0
	runner.assert_true(kinds_match and rules.rows[6].kind == Rr3PressRow.Kind.EMPTY, "press masthead covers six rows")
	runner.assert_true(rules.rows[11].owner == 10 and rules.rows[12].kind == Rr3PressRow.Kind.EMPTY, "press headline covers two rows")
	runner.assert_true(rules.rows[105].kind == Rr3PressRow.Kind.PICTURE, "press strip shorter than a row covers one")

func _test_picture_positions(runner: Node) -> void:
	var rules = _built()
	runner.assert_true(rules.rows[10].left == 69, "press headline is centered toward zero")
	runner.assert_true(rules.rows[28].left == -1, "press wide headline centers toward zero")
	runner.assert_true(rules.rows[105].left == 126, "press end strip is right aligned")

func _test_fixed_rows(runner: Node) -> void:
	var rules = _built()
	runner.assert_true(rules.rows[8].text == "by Blorp" and rules.rows[52].text == "florn" and rules.rows[61].text == "trel", "press byline, copyright, and date rows")
	runner.assert_true(rules.rows[0].picture == Rr3PressRules.Picture.LEFT_MASTHEAD and rules.rows[0].left == 41, "press left masthead")
	runner.assert_true(rules.rows[53].picture == Rr3PressRules.Picture.RIGHT_MASTHEAD and rules.rows[53].left == -42, "press right masthead")

func _test_view_row(runner: Node) -> void:
	var rules = _rules()
	runner.assert_true(rules.view_row(0) == 8 and rules.view_row(43) == 51, "press view first column")
	runner.assert_true(rules.view_row(44) == 62 and rules.view_row(87) == 105, "press view second column")

func _test_visible_lines(runner: Node) -> void:
	var rules = _built()
	var lines = rules.visible_lines()
	runner.assert_true(lines.size() == 18 and lines[0]["row"] == 8 and lines[17]["y"] == 10 + 22 * 17, "press view shows eighteen lines")
	rules.set_top_row(Rr3PressRules.LAST_TOP_ROW)
	var last = rules.visible_lines()
	runner.assert_true(last.size() == 14 and last[13]["row"] == rules.view_row(85), "press view stops before index 86")

func _test_continuation_shift(runner: Node) -> void:
	var rules = _built()
	rules.set_top_row(3)
	var lines = rules.visible_lines()
	runner.assert_true(lines[0]["row"] == 11 and lines[0]["shift"] == -22, "press first line continuation is shifted up")
	rules.set_top_row(2)
	lines = rules.visible_lines()
	runner.assert_true(lines[1]["row"] == 11 and lines[1]["shift"] == 0, "press deeper continuation is not shifted")

func _test_scrolling(runner: Node) -> void:
	var rules = _built()
	runner.assert_true(not rules.scroll_by(-1) and not rules.scroll_by(-18), "press cannot scroll above the top")
	runner.assert_true(rules.scroll_by(1) and rules.top_row == 1, "press scrolls one row")
	runner.assert_true(rules.scroll_by(18) and rules.top_row == 19, "press scrolls one page")
	runner.assert_true(rules.scroll_by(1000) and rules.top_row == 72, "press clamps to the last top row")
	runner.assert_true(not rules.scroll_by(1) and not rules.set_top_row(90), "press reports no change at the bottom")

func _test_date_text(runner: Node) -> void:
	var weekdays = ["Sunzub", "Monzub", "Tuezub", "Wedzub", "Thuzub", "Frizub", "Satzub"]
	var months = ["Janmib", "Febmib", "Marmib", "Aprmib", "Maymib", "Junmib", "Julmib", "Augmib", "Sepmib", "Octmib", "Novmib", "Decmib"]
	var written = Rr3PressRules.date_text({"format": "%s, %s %d, %d"}, weekdays, months, {"year": 2001, "month": 1, "day": 7, "weekday": 0})
	runner.assert_true(written == "Sunzub, Janmib 7, 2001", "press date names weekday, month, day, and year")

func _placed(rules: Rr3PressRules) -> Dictionary:
	var by_row: Dictionary = {}
	for entry in rules.print_rows():
		by_row[entry["row"]] = entry
	return by_row

func _test_print_rows(runner: Node) -> void:
	var rules = _filled()
	var placed = _placed(rules)
	runner.assert_true(placed[14]["position"] == Vector2i(0, 14 * 22), "press print first column text")
	runner.assert_true(placed[67]["position"] == Vector2i(422, 14 * 22), "press print second column text")
	runner.assert_true(placed[53]["position"] == Vector2i(380, 0) and placed[63]["position"] == Vector2i(381 + 41 + 120, 10 * 22), "press print second column pictures")
	runner.assert_true(placed[8]["position"].y == Rr3PressRules.PRINT_BAND_ROWS * 22, "press print bands are 176 high")
	var last_band = placed.keys().filter(func(row: int) -> bool: return row % 53 >= 48)
	last_band.sort()
	runner.assert_true(last_band == [52, 105] and placed[52]["position"].y == 1144, "press print last band has only the bottom row")
	var shifted = _placed(_built(_numbered_lines("s", 3)))
	runner.assert_true(not shifted.has(1) and not shifted.has(11), "press print skips continuations inside a band")

func _test_unprinted_rows(runner: Node) -> void:
	var placed = _placed(_filled())
	for row in [48, 49, 50, 51, 101, 102, 103, 104]:
		runner.assert_true(not placed.has(row), "press never prints row %d" % row)

func _test_export_text(runner: Node) -> void:
	var stories = {
		Rr3PressRules.Story.SCOOP: _control(2) + "one" + _control(2),
		Rr3PressRules.Story.CLUE_HOUNDS: "two\r\rmore",
		Rr3PressRules.Story.SNEAK_PEEK: "three\nmore",
		Rr3PressRules.Story.ED_WORDS: "four",
	}
	var exported = _rules().export_text(HEADINGS, "Glorp", "by Blorp", stories)
	var expected = "Glorp\r\n\r\nby Blorp\r\n\r\nZub\r\n\r\none\r\n\r\nMib\r\n\r\ntwo\r\n\r\nmore\r\n\r\nQuib\r\n\r\nthree\r\nmore\r\n\r\nVask\r\n\r\nfour\r\n"
	runner.assert_true(exported == expected, "press export follows the paper order without controls")
