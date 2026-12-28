extends RefCounted

const SYNTHETIC_WORDS = ["aqx", "avy", "bqz", "cwx", "dux", "ezo", "fqo"]
const SEED = 4242
const EXPECTED_LETTER_POSITIONS = [-1, -1, -1, 0, 2, 1]

static func synthetic_group() -> Array:
	var group: Array = []
	for ii in SYNTHETIC_WORDS.size():
		group.append({"word": SYNTHETIC_WORDS[ii], "picture_id": 90000 + ii, "base_sound_effect_id": 91000 + ii * 4, "sound_effect_count": 2})
	return group

static func seeded(seed_value: int) -> RandomNumberGenerator:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng

static func record_with(word: String, picture_id: int) -> Dictionary:
	return {"word": word, "picture_id": picture_id, "base_sound_effect_id": 0, "sound_effect_count": 0}

func run(runner: Node) -> void:
	_test_letter_rules(runner)
	_test_hints(runner)

func _test_letter_rules(runner: Node) -> void:
	var cases = {4: ["aqx", "avy", "bqz"], 5: ["aqx", "cwx", "avy"], 6: ["aqx", "bqz", "avy"]}
	for level in cases:
		var words: Array = cases[level]
		var position: int = EXPECTED_LETTER_POSITIONS[level - 1]
		var picture = MatchCard.create(0, 0, MatchCard.Side.A, record_with(words[0], 1), MatchCard.FaceKind.PICTURE, MatchCard.NO_LETTER)
		var own_letter = MatchCard.create(1, 0, MatchCard.Side.B, record_with(words[0], 1), MatchCard.FaceKind.LETTER, position)
		var sharing_letter = MatchCard.create(2, 1, MatchCard.Side.B, record_with(words[1], 2), MatchCard.FaceKind.LETTER, position)
		var other_letter = MatchCard.create(3, 2, MatchCard.Side.B, record_with(words[2], 3), MatchCard.FaceKind.LETTER, position)
		var sharing_picture = MatchCard.create(4, 1, MatchCard.Side.A, record_with(words[1], 2), MatchCard.FaceKind.PICTURE, MatchCard.NO_LETTER)
		runner.assert_true(MatchRules.is_pair(picture, own_letter, level) and MatchRules.is_pair(own_letter, picture, level), "level " + str(level) + " pairs a picture with its own letter card")
		runner.assert_true(MatchRules.is_pair(picture, sharing_letter, level) and not MatchRules.is_pair(picture, other_letter, level), "level " + str(level) + " pairs a picture with any letter card showing the same letter at position " + str(position))
		runner.assert_true(not MatchRules.is_pair(own_letter, sharing_letter, level), "level " + str(level) + " never pairs two letter cards")
		runner.assert_true(not MatchRules.is_pair(picture, sharing_picture, level), "level " + str(level) + " never pairs two pictures")

func _test_hints(runner: Node) -> void:
	for level in range(1, MatchRules.LEVEL_COUNT + 1):
		var rules = MatchRules.start_round(level, synthetic_group(), seeded(SEED + level))
		var problems: Array = []
		while not rules.is_round_complete():
			var first_slot = rules.hint_first_slot()
			if first_slot == MatchRules.NO_SLOT or (level != MatchRules.WORD_LEVEL and not rules.card_at(first_slot).has_picture()):
				problems.append("first hint " + str(first_slot))
				break
			rules.open(first_slot)
			var partner_slot = rules.hint_partner_slot()
			if partner_slot == MatchRules.NO_SLOT or not rules.open(partner_slot) or not rules.resolve():
				problems.append("partner hint " + str(partner_slot))
				break
		runner.assert_true(problems.is_empty() and rules.is_round_complete(), "level " + str(level) + " hints always open a matching pair until the board is clear " + str(problems))
