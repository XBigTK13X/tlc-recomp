extends RefCounted

const SEED = 5
const HABITATS = 5
const ANSWERS = 40
func run(runner: Node) -> void:
	_test_deals(runner)
	_test_answers(runner)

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
