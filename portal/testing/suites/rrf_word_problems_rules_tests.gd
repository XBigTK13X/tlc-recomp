extends RefCounted

const Verdict = RrfWordProblemsRules.Verdict

const SEED = 4040
const DEALS = 1200
const CUB_BASE = 500
const PAPA_BASE = 700

func run(runner: Node) -> void:
	_test_operations(runner)
	_test_level_one(runner)
	_test_level_two(runner)
	_test_level_three(runner)
	_test_colors(runner)
	_test_kind_board_picture(runner)
	_test_groups(runner)
	_test_ringed(runner)
	_test_add_story(runner)
	_test_take_story(runner)
	_test_entry(runner)
	_test_verdicts(runner)
	_test_reward(runner)
	_test_greeting(runner)

func _table() -> Dictionary:
	var kinds: Array = []
	for ii in 6:
		kinds.append({"singular": "one%d" % ii, "plural": "many%d" % ii, "ring": ii})
	var rewards: Array = []
	for ii in 8:
		rewards.append({"cub": "cub_reward%d" % ii, "rabbit": "rabbit_reward%d" % ii})
	return {
		"kinds": kinds,
		"rewards": rewards,
		"first_visit": ["visit0", "visit1", "visit2"],
		"greetings": ["hello0", "hello1", "hello2", "hello3", "hello4"],
		"greeting_end": "hello_end",
		"new_story": ["new0", "new1", "new2"],
		"help": "help",
		"praise": ["praise0", "praise1"],
		"between": ["between0", "between1"],
		"cub_numbers": float(CUB_BASE),
		"papa_numbers": float(PAPA_BASE),
		"colors": ["color0", "color1", "color2", "color3"],
		"add": {"openers": ["opener0", "opener1"], "questions": ["ask0", "ask1", "ask2"], "close": "add_close"},
		"take": {
			"opener": "take_opener",
			"after_start": ["start0", "start1"],
			"after_taken": "after_taken",
			"before_color": "before_color",
			"questions": [["left0", "right0"], ["left1", "right1"]],
			"close": "take_close",
		},
		"gestures": {"open": "open", "close": "close"},
		"wrong": {"took_away": "took_away", "added": "added", "too_high": "too_high", "too_low": "too_low"},
	}

func _rules(seed_value: int = SEED) -> RrfWordProblemsRules:
	var random_pick = RrfRandomPick.new()
	random_pick.random.seed = seed_value
	return RrfWordProblemsRules.create(_table(), random_pick)

func _deals(level: int) -> Array:
	var rules = _rules()
	var problems: Array = []
	for ii in DEALS:
		rules.deal(level, 0)
		problems.append(rules.problem())
	return problems

func _deal_until(rules: RrfWordProblemsRules, level: int, takes_away: bool, accepts: Callable = Callable()) -> RrfWordProblemsProblem:
	for ii in DEALS:
		rules.deal(level, 0)
		var dealt = rules.problem()
		if dealt.takes_away == takes_away and (not accepts.is_valid() or accepts.call(dealt)):
			return dealt
	return null

func _clips(speech: Array[Dictionary]) -> Array:
	return speech.map(func(part): return "reveal%d" % part["reveal"] if part.has("reveal") else (part["gesture"] if part.has("gesture") else part["speaker"] + ":" + part["clip"]))

func _enter(rules: RrfWordProblemsRules, number: int) -> Verdict:
	while rules.entry() != number:
		rules.step(1)
	return rules.confirm()

func _spread(values: Array) -> Array:
	return [values.min(), values.max()]

func _test_operations(runner: Node) -> void:
	var problems = _deals(1)
	var alternates = range(1, DEALS).all(func(ii): return problems[ii].takes_away != problems[ii - 1].takes_away)
	runner.assert_true(alternates, "operations alternate")

func _test_level_one(runner: Node) -> void:
	var problems = _deals(1)
	var adds = problems.filter(func(dealt): return not dealt.takes_away)
	var takes = problems.filter(func(dealt): return dealt.takes_away)
	runner.assert_true(_spread(adds.map(func(dealt): return dealt.answer)) == [2, 9], "level 1 sums are 2..9")
	runner.assert_true(adds.all(func(dealt): return dealt.amounts.size() == 2 and dealt.amounts.min() >= 1 and dealt.amounts[0] + dealt.amounts[1] == dealt.answer), "level 1 adds two amounts")
	runner.assert_true(_spread(takes.map(func(dealt): return dealt.amounts[0])) == [3, 9], "level 1 starts are 3..9")
	runner.assert_true(takes.all(func(dealt): return dealt.amounts[1] >= 2 and dealt.amounts[1] <= dealt.amounts[0] - 1 and dealt.answer == dealt.amounts[0] - dealt.amounts[1]), "level 1 takes 2..start - 1")

func _test_level_two(runner: Node) -> void:
	var problems = _deals(2)
	var adds = problems.filter(func(dealt): return not dealt.takes_away)
	var takes = problems.filter(func(dealt): return dealt.takes_away)
	runner.assert_true(_spread(adds.map(func(dealt): return dealt.answer)) == [10, 19], "level 2 sums are 10..19")
	runner.assert_true(adds.all(func(dealt): return dealt.amounts.size() == 2 and dealt.amounts.min() >= 1 and dealt.amounts[0] + dealt.amounts[1] == dealt.answer), "level 2 adds two amounts")
	runner.assert_true(_spread(takes.map(func(dealt): return dealt.amounts[0])) == [12, 19], "level 2 starts are 12..19")
	runner.assert_true(takes.all(func(dealt): return dealt.amounts[1] >= 2 and dealt.amounts[1] <= dealt.amounts[0] - 10 and dealt.answer == dealt.amounts[0] - dealt.amounts[1]), "level 2 takes 2..start - 10")

func _test_level_three(runner: Node) -> void:
	var problems = _deals(3)
	var adds = problems.filter(func(dealt): return not dealt.takes_away)
	var takes = problems.filter(func(dealt): return dealt.takes_away)
	runner.assert_true(_spread(adds.map(func(dealt): return dealt.answer)) == [3, 19], "level 3 sums are 3..19")
	runner.assert_true(adds.all(func(dealt): return dealt.amounts.size() == 3 and dealt.amounts.min() >= 1 and dealt.amounts[0] + dealt.amounts[1] + dealt.amounts[2] == dealt.answer), "level 3 adds three amounts")
	var small = adds.map(func(dealt): return 1 if dealt.answer < 10 else 0)
	var small_is_rare = range(small.size() - 3).all(func(ii): return small[ii] + small[ii + 1] + small[ii + 2] + small[ii + 3] <= 1)
	runner.assert_true(small.has(1) and small_is_rare, "a sum below 10 comes at most once in four adds")
	runner.assert_true(_spread(takes.map(func(dealt): return dealt.amounts[0])) == [11, 19], "level 3 starts are 11..19")
	runner.assert_true(takes.all(func(dealt): return dealt.amounts.size() == 2 and dealt.amounts[1] >= 2 and dealt.amounts[1] <= dealt.amounts[0] - 1 and dealt.answer == dealt.amounts[0] - dealt.amounts[1]), "level 3 takes two amounts")

func _test_colors(runner: Node) -> void:
	var differ = true
	var gray_is_placed = true
	for level in [1, 2, 3]:
		for dealt in _deals(level):
			var all_colors: Array = dealt.colors.duplicate()
			all_colors.append(dealt.answer_color)
			differ = differ and dealt.colors.size() == dealt.amounts.size() and range(all_colors.size()).all(func(ii): return all_colors.count(all_colors[ii]) == 1)
			gray_is_placed = gray_is_placed and all_colors.count(4) == 1 and (dealt.colors[0] == 4 if dealt.takes_away else dealt.answer_color == 4)
	runner.assert_true(differ, "the colors differ")
	runner.assert_true(gray_is_placed, "gray is the sum's or the start's")

func _test_kind_board_picture(runner: Node) -> void:
	var problems = _deals(1)
	var fresh = range(4, DEALS).all(func(ii): return range(1, 5).all(func(back): return problems[ii].kind != problems[ii - back].kind))
	runner.assert_true(fresh and _spread(problems.map(func(dealt): return dealt.kind)) == [0, 5], "a kind is never one of the last four")
	runner.assert_true(problems.slice(0, 6).map(func(dealt): return dealt.board) == [1, 2, 0, 1, 2, 0], "the boards run 1, 2, 0")
	var rules = _rules()
	var pictures: Array = []
	for rounds in 8:
		rules.deal(1, rounds)
		pictures.append(rules.problem().picture)
	runner.assert_true(pictures == range(8), "the picture follows the rounds below 8")
	var later = {}
	for ii in DEALS:
		rules.deal(3, 8)
		later[rules.problem().picture] = true
	runner.assert_true(later.size() == 8 and _spread(later.keys()) == [0, 7], "from 8 rounds on every picture comes")

func _test_groups(runner: Node) -> void:
	var rules = _rules()
	var dealt = _deal_until(rules, 3, false)
	var groups = rules.groups()
	runner.assert_true(groups.map(func(group): return group["count"]) == Array(dealt.amounts) and groups.map(func(group): return group["color"]) == Array(dealt.colors), "adding shows the amounts in order")
	dealt = _deal_until(rules, 3, true)
	groups = rules.groups()
	runner.assert_true(groups.map(func(group): return group["count"]) == [dealt.amounts[1], dealt.answer] and groups.map(func(group): return group["color"]) == [dealt.colors[1], dealt.answer_color], "taking away shows the taken and the rest")
	runner.assert_true(groups[0]["count"] + groups[1]["count"] == dealt.amounts[0], "the groups make the whole")

func _test_ringed(runner: Node) -> void:
	var rules = _rules()
	_deal_until(rules, 1, false)
	runner.assert_true(range(4).map(func(reveal): return Array(rules.ringed(reveal))) == [[0], [1], [], []], "two amounts ring their group")
	_deal_until(rules, 3, false)
	runner.assert_true(range(4).map(func(reveal): return Array(rules.ringed(reveal))) == [[0], [1], [2], []], "three amounts ring their group")
	_deal_until(rules, 1, true)
	runner.assert_true(range(3).map(func(reveal): return Array(rules.ringed(reveal))) == [[0, 1], [0], []], "taking away rings all, then the taken")

func _test_add_story(runner: Node) -> void:
	var rules = _rules()
	for level in [1, 3]:
		var dealt = _deal_until(rules, level, false, func(candidate): return candidate.amounts.has(1) and candidate.amounts.max() > 1)
		var expected: Array = []
		for ii in dealt.amounts.size():
			expected.append_array([
				"cub:opener%d" % mini(ii, 1),
				"reveal%d" % ii,
				"cub:%d" % (CUB_BASE + dealt.amounts[ii]),
				"cub:color%d" % dealt.colors[ii],
				"cub:%s%d" % ["one" if dealt.amounts[ii] == 1 else "many", dealt.kind],
			])
		var questions = {}
		var story_matches = true
		for ii in 20:
			var clips = _clips(rules.story())
			var question: String = clips[clips.size() - 3]
			questions[question] = true
			story_matches = story_matches and clips == expected + ["reveal%d" % dealt.amounts.size(), "open", question, "close", "papa:add_close"]
		runner.assert_true(story_matches, "the adding story runs in order at level %d" % level)
		runner.assert_true(questions.size() == 3, "each telling draws a question")

func _test_take_story(runner: Node) -> void:
	var rules = _rules()
	var dealt = _deal_until(rules, 1, true)
	var many = "cub:many%d" % dealt.kind
	var questions: Array = []
	var story_matches = true
	for ii in 8:
		var clips = _clips(rules.story())
		var pair: String = clips[14].trim_prefix("cub:left")
		questions.append(pair)
		story_matches = story_matches and clips == [
			"cub:take_opener", "reveal0", "cub:%d" % (CUB_BASE + dealt.amounts[0]), many, "cub:start0", "cub:start1",
			"reveal1", "cub:%d" % (CUB_BASE + dealt.amounts[1]), "cub:after_taken", many, "cub:before_color",
			"cub:color%d" % dealt.colors[1], "reveal2", "open", "cub:left" + pair, "close",
			"cub:color%d" % dealt.answer_color, many, "open", "cub:right" + pair, "papa:take_close", "close",
		]
	runner.assert_true(story_matches, "the taking story runs in order")
	runner.assert_true(range(1, questions.size()).all(func(ii): return questions[ii] != questions[ii - 1]), "the question pair alternates")

func _test_entry(runner: Node) -> void:
	var rules = _rules()
	rules.deal(2, 0)
	runner.assert_true(rules.entry() == 0, "a deal empties the box")
	rules.step(-1)
	runner.assert_true(rules.entry() == 19, "down from 0 gives 19")
	rules.step(1)
	runner.assert_true(rules.entry() == 1, "up from 19 gives 1")
	rules.step(-1)
	runner.assert_true(rules.entry() == 19, "down from 1 gives 19")
	rules.erase()
	runner.assert_true(rules.entry() == 1, "erasing a teen leaves 1")
	rules.erase()
	runner.assert_true(rules.entry() == 0, "erasing a digit leaves 0")
	rules.type_digit(1)
	rules.type_digit(7)
	rules.type_digit(3)
	runner.assert_true(rules.entry() == 17, "1 then a digit, then nothing")
	rules.erase()
	rules.erase()
	rules.type_digit(4)
	rules.type_digit(2)
	runner.assert_true(rules.entry() == 4, "a digit after 4 is ignored")
	rules.confirm()
	rules.step(1)
	runner.assert_true(rules.entry() == 5, "up after a hand-in goes on")
	rules.type_digit(8)
	runner.assert_true(rules.entry() == 8, "a digit after a hand-in starts over")
	rules.confirm()
	rules.erase()
	runner.assert_true(rules.entry() == 0, "Backspace after a hand-in clears")
	rules.type_digit(1)
	rules.confirm()
	rules.step(1)
	rules.deal(2, 0)
	rules.type_digit(1)
	rules.type_digit(2)
	runner.assert_true(rules.entry() == 12, "a deal forgets the hand-in")

func _test_verdicts(runner: Node) -> void:
	var rules = _rules()
	var dealt = _deal_until(rules, 1, false, func(candidate): return candidate.amounts[0] > candidate.amounts[1] and candidate.amounts[0] - candidate.amounts[1] < candidate.answer)
	runner.assert_true(rules.confirm() == Verdict.NEEDS_NUMBER and rules.entry() == 0, "an empty box needs a number")
	runner.assert_true(_clips(rules.verdict_speech(Verdict.NEEDS_NUMBER)) == ["papa:help"], "the help line")
	var difference = dealt.amounts[0] - dealt.amounts[1]
	runner.assert_true(_enter(rules, difference) == Verdict.WRONG and _clips(rules.verdict_speech(Verdict.WRONG)) == ["papa:took_away"], "a difference when adding")
	rules.step(1)
	while rules.entry() == dealt.answer or rules.entry() == difference:
		rules.step(1)
	_enter(rules, dealt.answer + 1)
	runner.assert_true(_clips(rules.verdict_speech(Verdict.WRONG)) == ["papa:%d" % (PAPA_BASE + dealt.answer + 1), "papa:too_high"], "too high")
	var low = 1 if difference != 1 else 2
	_enter(rules, low)
	runner.assert_true(_clips(rules.verdict_speech(Verdict.WRONG)) == ["papa:%d" % (PAPA_BASE + low), "papa:too_low"], "too low")
	runner.assert_true(_enter(rules, dealt.answer) == Verdict.RIGHT, "the sum is right")
	var praise = _clips(rules.verdict_speech(Verdict.RIGHT))
	runner.assert_true(praise.size() == 2 and praise[0] == "papa:%d" % (PAPA_BASE + dealt.answer) and praise[1].begins_with("papa:praise"), "praise with the number")
	runner.assert_true(_clips(rules.verdict_speech(Verdict.RIGHT))[1] != praise[1], "praise alternates")
	dealt = _deal_until(rules, 1, true, func(candidate): return candidate.amounts[0] + candidate.amounts[1] <= 19)
	_enter(rules, dealt.amounts[0] + dealt.amounts[1])
	runner.assert_true(_clips(rules.verdict_speech(Verdict.WRONG)) == ["papa:added"], "a sum when taking away")
	dealt = _deal_until(rules, 3, false, func(candidate): return candidate.amounts[0] > candidate.amounts[1])
	_enter(rules, dealt.amounts[0] - dealt.amounts[1])
	runner.assert_true(_clips(rules.verdict_speech(Verdict.WRONG)) == ["papa:took_away"], "three amounts use the first two")

func _test_reward(runner: Node) -> void:
	var rules = _rules()
	var dues: Array = []
	for ii in 4:
		rules.deal(1, 2)
		rules.confirm()
		_enter(rules, 1 if rules.problem().answer != 1 else 2)
		dues.append(rules.reward_due())
		_enter(rules, rules.problem().answer)
		dues.append(rules.reward_due())
	runner.assert_true(dues == [false, false, false, false, false, false, false, true], "the fourth right answer earns the reward")
	runner.assert_true(_clips(rules.reward_speech("cub")) == ["cub:cub_reward2"] and _clips(rules.reward_speech("rabbit")) == ["rabbit:rabbit_reward2"], "the reward clips follow the picture")
	rules.deal(1, 3)
	_enter(rules, rules.problem().answer)
	runner.assert_true(not rules.reward_due(), "the next deal ends the reward and the count restarts")

func _test_greeting(runner: Node) -> void:
	var rules = _rules()
	runner.assert_true(_clips(rules.greeting(true)) == ["papa:visit0", "papa:visit1", "papa:visit2"], "the first visit greeting")
	var later = _clips(rules.greeting(false))
	runner.assert_true(later.size() == 2 and later[0].begins_with("papa:hello") and later[1] == "cub:hello_end", "a later greeting")
	var betweens: Array = []
	var stories: Array = []
	for ii in 6:
		betweens.append(_clips(rules.between())[0])
		stories.append(_clips(rules.new_story())[0])
	runner.assert_true(range(1, 6).all(func(ii): return betweens[ii] != betweens[ii - 1] and betweens[ii].begins_with("papa:between")), "between alternates")
	runner.assert_true(range(1, 6).all(func(ii): return stories[ii] != stories[ii - 1] and stories[ii].begins_with("cub:new")), "a new story line")
