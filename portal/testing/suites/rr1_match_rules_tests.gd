extends RefCounted

const SYNTHETIC_WORDS = ["aqx", "avy", "bqz", "cwx", "dux", "ezo", "fqo"]
const SEED = 4242
const OTHER_SEED = 777
const EXPECTED_FACES = [
	[MatchCard.FaceKind.PICTURE, MatchCard.FaceKind.PICTURE],
	[MatchCard.FaceKind.PICTURE, MatchCard.FaceKind.WORD],
	[MatchCard.FaceKind.WORD, MatchCard.FaceKind.WORD],
	[MatchCard.FaceKind.PICTURE, MatchCard.FaceKind.LETTER],
	[MatchCard.FaceKind.PICTURE, MatchCard.FaceKind.LETTER],
	[MatchCard.FaceKind.PICTURE, MatchCard.FaceKind.LETTER],
]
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
	_test_deals(runner)
	_test_pair_rules(runner)
	_test_letter_rules(runner)
	_test_sounds_and_text(runner)
	_test_determinism(runner)
	_test_round_state(runner)
	_test_hints(runner)
	_test_words_helper(runner)

func _test_deals(runner: Node) -> void:
	var group = synthetic_group()
	for level in range(1, MatchRules.LEVEL_COUNT + 1):
		var cards = MatchRules.deal(level, group, seeded(SEED + level))
		var problems: Array = []
		if cards.size() != MatchRules.SLOT_COUNT:
			problems.append("count " + str(cards.size()))
		var pairs = {}
		for slot in cards.size():
			var card: MatchCard = cards[slot]
			if card == null:
				problems.append("empty slot " + str(slot))
				continue
			if card.slot != slot:
				problems.append("slot field " + str(slot))
			if card.face_kind != EXPECTED_FACES[level - 1][card.side]:
				problems.append("face kind at " + str(slot))
			var expected_letter = EXPECTED_LETTER_POSITIONS[level - 1] if card.face_kind == MatchCard.FaceKind.LETTER else MatchCard.NO_LETTER
			if card.letter_position != expected_letter:
				problems.append("letter position at " + str(slot))
			if not SYNTHETIC_WORDS.has(card.word()):
				problems.append("word at " + str(slot))
			pairs[card.pair_index] = pairs.get(card.pair_index, []) + [card]
		var words = {}
		for pair_index in pairs:
			var pair: Array = pairs[pair_index]
			if pair.size() != 2 or pair[0].side == pair[1].side or pair[0].word() != pair[1].word():
				problems.append("pair " + str(pair_index))
			elif not MatchRules.is_pair(pair[0], pair[1], level):
				problems.append("pair " + str(pair_index) + " does not match")
			if pair.size() > 0:
				words[pair[0].word()] = true
		if pairs.size() != MatchRules.PAIR_COUNT or words.size() != MatchRules.PAIR_COUNT:
			problems.append("five different records expected, got " + str(words.keys()))
		runner.assert_true(problems.is_empty(), "level " + str(level) + " deals 10 cards in 5 pairs with the level's faces " + str(problems))

func _test_pair_rules(runner: Node) -> void:
	var first = record_with("aqx", 1)
	var second = record_with("bqz", 2)
	for level in [1, 2, 3]:
		var faces: Array = EXPECTED_FACES[level - 1]
		var same_a = MatchCard.create(0, 0, MatchCard.Side.A, first, faces[0], MatchCard.NO_LETTER)
		var same_b = MatchCard.create(1, 0, MatchCard.Side.B, first, faces[1], MatchCard.NO_LETTER)
		var other_b = MatchCard.create(2, 1, MatchCard.Side.B, second, faces[1], MatchCard.NO_LETTER)
		runner.assert_true(MatchRules.is_pair(same_a, same_b, level) and not MatchRules.is_pair(same_a, other_b, level) and not MatchRules.is_pair(same_a, same_a, level), "level " + str(level) + " pairs cards with the same word only")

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

func _test_sounds_and_text(runner: Node) -> void:
	var record = record_with("aqx", 90123)
	var picture = MatchCard.create(0, 0, MatchCard.Side.A, record, MatchCard.FaceKind.PICTURE, MatchCard.NO_LETTER)
	var word = MatchCard.create(1, 0, MatchCard.Side.B, record, MatchCard.FaceKind.WORD, MatchCard.NO_LETTER)
	runner.assert_true(MatchRules.card_sound(picture, 1) == Rr1Assets.word_picture_spoken_word(record) and MatchRules.card_sound(word, 2) == Rr1Assets.word_picture_spoken_word(record), "picture and word cards say the record's spoken word")
	runner.assert_true(picture.face_text() == "" and word.face_text() == "aqx", "picture cards have no text and word cards show the word")
	var expected = {4: ["aqx".substr(0, 1), "a--"], 5: ["x", "--x"], 6: ["q", "-q-"]}
	for level in expected:
		var letter = MatchCard.create(1, 0, MatchCard.Side.B, record, MatchCard.FaceKind.LETTER, EXPECTED_LETTER_POSITIONS[level - 1])
		runner.assert_true(letter.letter() == expected[level][0] and letter.face_text() == expected[level][1] and MatchRules.card_sound(letter, level) == Rr1Assets.letter_name(expected[level][0]), "level " + str(level) + " letter cards show " + expected[level][1] + " and say the letter name")

func _test_determinism(runner: Node) -> void:
	var group = synthetic_group()
	for level in range(1, MatchRules.LEVEL_COUNT + 1):
		var first = _signature(MatchRules.deal(level, group, seeded(SEED)))
		var again = _signature(MatchRules.deal(level, group, seeded(SEED)))
		runner.assert_true(first == again, "level " + str(level) + " deals the same board for the same seed")
	var boards = {}
	for seed_offset in 8:
		boards[str(_signature(MatchRules.deal(1, group, seeded(OTHER_SEED + seed_offset))))] = true
	runner.assert_true(boards.size() > 1, "different seeds deal different boards")

func _signature(cards: Array) -> Array:
	return cards.map(func(card): return [card.word(), card.side, card.face_kind])

func _test_round_state(runner: Node) -> void:
	var rules = MatchRules.start_round(1, synthetic_group(), seeded(SEED))
	var by_pair = {}
	for card in rules.cards:
		by_pair[card.pair_index] = by_pair.get(card.pair_index, []) + [card.slot]
	var first_pair: Array = by_pair[0]
	var other_pair: Array = by_pair[1]
	runner.assert_true(rules.open(first_pair[0]) and not rules.open(first_pair[0]) and rules.opened == [first_pair[0]], "an opened card cannot be opened again")
	runner.assert_true(rules.open(other_pair[0]) and not rules.open(other_pair[1]), "only two cards can be open")
	runner.assert_true(not rules.resolve() and rules.opened.is_empty() and rules.removed.is_empty() and rules.matches == 0, "a mismatch closes both cards")
	for pair_index in MatchRules.PAIR_COUNT:
		var slots: Array = by_pair[pair_index]
		runner.assert_true(not rules.is_round_complete(), "the round is not complete before match " + str(pair_index + 1))
		rules.open(slots[0])
		rules.open(slots[1])
		runner.assert_true(rules.resolve() and rules.removed.has(slots[0]) and rules.removed.has(slots[1]) and rules.matches == pair_index + 1, "pair " + str(pair_index) + " is removed")
		runner.assert_true(not rules.can_open(slots[0]), "a removed card cannot be opened")
	runner.assert_true(rules.is_round_complete() and rules.removed.size() == MatchRules.SLOT_COUNT, "five matches complete the round")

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

func _test_words_helper(runner: Node) -> void:
	var words = Rr1Words.create([synthetic_group(), synthetic_group().slice(0, 5)])
	var rng = seeded(SEED)
	var picks = {}
	for ii in 40:
		picks[words.random_group(rng)] = true
	runner.assert_true(words.group_count() == 2 and picks.keys().all(func(index): return index == 0 or index == 1) and picks.size() == 2, "random_group draws every group index")
	var records = Rr1Words.pick_records(synthetic_group(), MatchRules.PAIR_COUNT, seeded(SEED))
	var unique = {}
	for record in records:
		unique[record.word] = true
	runner.assert_true(records.size() == MatchRules.PAIR_COUNT and unique.size() == MatchRules.PAIR_COUNT, "pick_records picks different records")
	runner.assert_true(Rr1Words.create([]).random_group(rng) == Rr1Words.NO_GROUP and Rr1Words.create([]).group(0).is_empty(), "an empty word table has no groups")
