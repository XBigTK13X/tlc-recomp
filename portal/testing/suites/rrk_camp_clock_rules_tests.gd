extends RefCounted

const Outcome = RrkCampClockRules.Outcome

const TABLE = {
	"stories": [[1, 2, 3, 4, 5, 6, 7, 8, 9], [10, 11, 12, 13, 14, 15, 1, 2, 3]],
	"hours": [0, 7, 7, 7, 8, 10, 10, 11, 14, 16, 16, 18, 20, 20, 21, 21],
}
const TRIALS = 50

func run(runner: Node) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 11
	var rules = RrkCampClockRules.create(TABLE, rng)
	var alternates = true
	var covers = true
	var judged = true
	var sorted = true
	var previous = -1
	for trial in TRIALS:
		rules.new_story()
		alternates = alternates and rules.row_index != previous
		previous = rules.row_index
		var row: Array = TABLE.stories[rules.row_index]
		var triples: Array = []
		var answers: Array = []
		for round_index in RrkCampClockRules.STORY_ROUNDS:
			rules.new_round()
			var choices = rules.choices()
			choices.sort()
			var triple_index = row.find(rules.answer_set()) / RrkCampClockRules.CHOICES
			var triple = row.slice(triple_index * 3, triple_index * 3 + 3)
			covers = covers and row.find(rules.answer_set()) % 3 == 0 and not triples.has(triple_index)
			triple.sort()
			covers = covers and Array(choices) == triple
			triples.append(triple_index)
			var wrong = choices.filter(func(number): return number != rules.answer_set())[0]
			judged = judged and rules.choose(wrong) == Outcome.WRONG and rules.choose(wrong) == Outcome.WRONG
			answers.append(rules.answer_set())
			var expected = Outcome.STORY_DONE if round_index == 2 else Outcome.RIGHT
			judged = judged and rules.choose(rules.answer_set()) == expected
			judged = judged and rules.choose(rules.answer_set()) == Outcome.IGNORED
		answers.sort()
		var recap = rules.recap_sets()
		sorted = sorted and Array(recap) == answers
		sorted = sorted and rules.hour_of(recap[0]) < rules.hour_of(recap[1]) and rules.hour_of(recap[1]) < rules.hour_of(recap[2])
	runner.assert_true(alternates, "R1 a story row never repeats the previous one")
	runner.assert_true(covers, "R2 three rounds use each triple once with its first set as the answer")
	runner.assert_true(judged, "R3 choices are judged without a retry limit and only once answered")
	runner.assert_true(sorted, "R4 the recap is the answers in hour order")
	var dial = [7, 12, 14, 21].map(func(hour_of_day): return RrkCampClockRules.dial_hour(hour_of_day))
	runner.assert_true(dial == [7, 0, 2, 9], "R5 the dial hour is the hour modulo twelve")
