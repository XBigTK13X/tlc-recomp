extends RefCounted

const Rules = preload("res://game/rrk/seasons_scrapbook/seasons_scrapbook_rules.gd")
const Season = RrkSeasonsScrapbookRules.Season

func run(runner: Node) -> void:
	var rules = Rules.new()
	runner.assert_true(rules.season == Season.SUMMER and rules.month_click == 0, "R1 starts in summer with no month clicks")
	rules.next_month_clip()
	var same = rules.select_season(Season.SUMMER)
	var kept = rules.month_click
	var other = rules.select_season(Season.WINTER)
	runner.assert_true(not same and kept == 1 and other and rules.month_click == 0, "R2 only another season changes and resets")
	var ranges = {Season.SUMMER: range(20, 30), Season.AUTUMN: range(30, 39), Season.WINTER: range(0, 10), Season.SPRING: range(10, 20)}
	for season in ranges:
		runner.assert_true(Array(rules.cels(season)) == Array(ranges[season]), "R3 clip art cels of season " + str(season))
	var months = {Season.SPRING: [1, 2, 3, 1], Season.SUMMER: [4, 5, 6, 4], Season.AUTUMN: [7, 8, 9, 7], Season.WINTER: [10, 11, 12, 10]}
	for season in months:
		rules.season = season
		rules.month_click = 0
		var clips = [rules.next_month_clip(), rules.next_month_clip(), rules.next_month_clip(), rules.next_month_clip()]
		runner.assert_true(clips == months[season], "R4 month lines of season " + str(season))
	var numbers = {0: 1, 9: 10, 10: 12, 19: 21, 20: 23, 29: 32, 30: 34, 38: 42}
	for cel in numbers:
		runner.assert_true(Rules.drop_sound_number(cel) == numbers[cel], "R5 drop sound of cel " + str(cel))
	var discards = not Rules.is_discarded(Vector2i(496, 310)) and Rules.is_discarded(Vector2i(497, 0)) and Rules.is_discarded(Vector2i(0, 311))
	runner.assert_true(discards, "R6 only an item wholly past the canvas is removed")
	var size = Vector2i(40, 30)
	var clamped = Rules.placed_position(Vector2i(480, 300), size) == Vector2i(456, 280)
	clamped = clamped and Rules.placed_position(Vector2i(-12, -8), size) == Vector2i(-12, -8)
	clamped = clamped and Rules.placed_position(Vector2i(100, 100), size) == Vector2i(100, 100)
	runner.assert_true(clamped, "R7 right and bottom overhang is pulled back")
