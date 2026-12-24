extends RefCounted

const SEED = 5
const HABITATS = 5
const ANSWERS = 40
const CROOK_WIDTH = 597
const TIP_WIDTH = 56
const BOX = Rect2i(387, 122, 99, 320)
const STEPS_AFTER_BEGIN = 24

func run(runner: Node) -> void:
	_test_sets(runner)
	_test_deals(runner)
	_test_answers(runner)
	_test_ranks(runner)
	_test_pull(runner)

func _table() -> Dictionary:
	return {
		"habitat_count": HABITATS, "single_set_habitat": 3, "solved_for_class_two": 2,
		"wrong_sound": "no", "right_sound": "yes",
		"wrong": ["w0", "w1", "w2"], "right": ["r0", "r1", "r2"], "solved": ["s0", "s1"],
		"habitat_clips": ["h0", "h1", "h2", "h3", "h4"],
		"set_clips": ["t0", "t1", "t2", "t3", "t4", "t5", "t6", "t7", "t8", "t9"],
	}

func _rules() -> RrfAnimalMapRules:
	var random_pick = RrfRandomPick.new()
	random_pick.random.seed = SEED
	return RrfAnimalMapRules.create(_table(), random_pick)

func _test_sets(runner: Node) -> void:
	for habitat in HABITATS:
		var sets = [0, 1, 2, 9].map(func(solved): return RrfAnimalMapRules.set_for(habitat, solved, 2, 3))
		var second = habitat * 2 + (0 if habitat == 3 else 1)
		runner.assert_true(sets == [habitat * 2, habitat * 2, second, second], "the sets of habitat " + str(habitat) + " " + str(sets))

func _test_deals(runner: Node) -> void:
	var rules = _rules()
	var dealt: Array = []
	for ii in HABITATS * 2:
		rules.deal(0)
		dealt.append(rules.habitat())
		runner.assert_true(rules.set_number() == rules.habitat() * 2, "the first set of the habitat")
	var first = dealt.slice(0, HABITATS)
	var sorted = first.duplicate()
	sorted.sort()
	runner.assert_true(sorted == range(HABITATS) and dealt.slice(HABITATS) == first, "all habitats come once, then in the same order " + str(dealt))

func _test_answers(runner: Node) -> void:
	var rules = _rules()
	rules.deal(2)
	runner.assert_true(range(5).map(func(animal): return rules.is_right(animal)) == [true, false, false, false, false], "only animal 0 is right")
	for right in [false, true]:
		var former = ""
		var sound = "yes" if right else "no"
		var subject = "t" + str(rules.set_number()) if right else "h" + str(rules.habitat())
		var sound_first = true
		var repeated = false
		for ii in ANSWERS:
			var clips = rules.answer_clips(right)
			sound_first = sound_first and clips.size() == 3 and clips[0] == sound and clips[1].begins_with("r" if right else "w") and clips[2] == subject
			repeated = repeated or clips[1] == former
			former = clips[1]
		runner.assert_true(sound_first and not repeated, "sound, a voice that does not repeat, then " + subject)
	runner.assert_true(rules.solved_clip() in ["s0", "s1"], "a solved line")

func _test_ranks(runner: Node) -> void:
	var boxes: Array[Rect2i] = [Rect2i(0, 100, 10, 200), Rect2i(20, 50, 10, 100), Rect2i(40, 200, 10, 100), Rect2i(60, 0, 10, 400)]
	runner.assert_true(RrfAnimalMapRules.ranks(boxes) == [1, 0, 2, 3], "higher bottoms first and ties to the lower frame " + str(RrfAnimalMapRules.ranks(boxes)))

func _test_pull(runner: Node) -> void:
	var steps = RrfAnimalMapRules.pull_steps(BOX, CROOK_WIDTH, TIP_WIDTH)
	var rights = steps.map(func(step): return step.crook_left + CROOK_WIDTH)
	var goal = RrfAnimalMapRules.goal_of(BOX)
	runner.assert_true(goal == Vector2i(451, 392) and steps.size() == STEPS_AFTER_BEGIN + 1, "the course of a tall animal " + str(steps.size()))
	runner.assert_true(rights[0] >= -50 and rights[0] <= -1 and rights[10] == goal.x, "it starts left of the screen and lands on the goal")
	runner.assert_true(rights[11] == goal.x + TIP_WIDTH and rights[12] == goal.x and range(steps.size()).filter(func(index): return steps[index].pushes) == [11], "one push past the pole and back")
	runner.assert_true(range(steps.size()).all(func(index): return steps[index].tip_shown == (index >= 12)), "the tip shows from the hook on")
	var pulled_together = true
	for index in range(1, steps.size()):
		var shift = steps[index].animal_shift - steps[index - 1].animal_shift
		pulled_together = pulled_together and shift == (rights[index] - rights[index - 1] if index > 12 else 0)
	runner.assert_true(pulled_together, "the animal moves only with the pulling crook")
	runner.assert_true(rights[-1] <= -BOX.size.x and BOX.end.x + steps[-1].animal_shift < 0 and steps[-1] == steps[-2], "it ends off the screen and stands")
