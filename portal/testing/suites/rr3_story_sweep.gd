extends RefCounted

const PAPER_ROWS = {"clue_hounds": 20, "sneak_peek": 9, "ed_words": 25}
const CONTROL_MARK = "ÿ"
const PHRASE_FEEDBACKS = [Rr3ClueHoundsRules.Feedback.WRONG_FIRST, Rr3ClueHoundsRules.Feedback.WRONG_SECOND, Rr3ClueHoundsRules.Feedback.REVEAL_PHRASE, Rr3ClueHoundsRules.Feedback.NO_PHRASE]
const WORD_FEEDBACKS = [Rr3ClueHoundsRules.Feedback.REVEAL_WORDS, Rr3ClueHoundsRules.Feedback.NO_WORD]
const ONE_WORD_FEEDBACKS = [Rr3ClueHoundsRules.Feedback.ONE_WORD_OTHER, Rr3ClueHoundsRules.Feedback.ONE_WORD_OTHERS]
const MANY_WORDS_FEEDBACKS = [Rr3ClueHoundsRules.Feedback.MANY_WORDS_OTHER, Rr3ClueHoundsRules.Feedback.MANY_WORDS_OTHERS, Rr3ClueHoundsRules.Feedback.NEED_MANY]

class MeasuredBlock:
	extends TlcTextBlock

	func _paint() -> void:
		pass

var module: Rr3Module
var faults: Array[String] = []
var _words: Rr3Words
var _font: TlcBitmapFont
var _press = Rr3PressScreen.new()
var _press_rules: Rr3PressRules
var _known_keys = {}
var _seen = {}

func _init(game_module: Rr3Module) -> void:
	module = game_module
	_words = module.words()
	var pack = module.host.pack
	_font = pack.font(Rr3Assets.FONT)
	_press.module = module
	_press_rules = Rr3PressRules.create(_press._advance.bind(_font), {})
	for kind in [TlcPack.KIND_BACKGROUNDS, TlcPack.KIND_SHEETS, TlcPack.KIND_SOUNDS]:
		for key in pack.keys(kind):
			_known_keys[key] = true

func release() -> void:
	_press.free()

func check(activity: String) -> Array[String]:
	faults = []
	for level in Rr3Assets.ACTIVITY_LEVEL_COUNT:
		match activity:
			"whats_the_scoop":
				_check_scoop(level)
			"clue_hounds":
				_check_clues(level)
			"sneak_peek":
				_check_peeks(level)
			"ed_words":
				_check_ed_words(level)
	return faults

func _expect(condition: bool, label: String, problem: String) -> void:
	if not condition:
		faults.append(label + " " + problem)

func _expect_keys(keys: Array, label: String) -> void:
	for key in keys:
		if key is String and key != "":
			_expect(_known_keys.has(key), label, "needs missing " + key)

func _expect_readable(text: String, label: String) -> void:
	_expect(text.strip_edges() != "" and not text.contains(CONTROL_MARK) and not text.contains("%"), label, "is empty or has a leftover code")
	for code in TlcBitmapFont.character_codes(text):
		var index = code - int(_font.metrics.first_char)
		var known = _seen.has(code) or code == 10 or code == 13 or (index >= 0 and index < _font.glyphs.size() and not _font.glyphs[index].missing)
		_expect(known, label, "has no glyph for %d" % code)
		if known:
			_seen[code] = true

func _text_height(text: String, width: int, label: String, values: Array = []) -> int:
	var block = MeasuredBlock.new()
	block.font = _font
	block.runs = Rr3TextRuns.build(text.replace("%d", "%s"), values, 0)
	block.wrap_width = width
	block.refresh()
	var size = block.text_size()
	_expect_readable("".join(block.runs.map(func(run): return run.text)), label)
	_expect(size.x <= width, label, "is %d wide in %d" % [size.x, width])
	block.free()
	return size.y

func _expect_fit(text: String, box: Rect2i, label: String, values: Array = []) -> void:
	var case = [text, box, values]
	if _seen.has(case):
		return
	_seen[case] = true
	var height = _text_height(text, box.size.x, label, values)
	_expect(height <= maxi(box.size.y, _font.line_height()), label, "is %d high in %d" % [height, box.size.y])

func _expect_paper(activity: String, saved: Dictionary, label: String) -> void:
	var text = Rr3PressRules.strip_controls(_press._raw_story(saved))
	_expect_readable(text, label + " on paper")
	if PAPER_ROWS.has(activity):
		_expect(_press_rules.wrap(text).size() <= PAPER_ROWS[activity], label, "is too long for the paper")

func _check_scoop(level: int) -> void:
	for story in _words.scoop_stories(level):
		_expect_paper("whats_the_scoop", {"text_id": story.text_id}, "level %d story %d" % [level, story.text_id])
	var parts = _words.scoop_parts(level)
	for part_index in parts.size():
		for phrase in _words.scoop_phrases(level, part_index):
			var label = "level %d phrase %d" % [level, phrase.sound_id]
			_expect_keys([Rr3Assets.scoop_phrase_voice(_words.scoop_sound_container(level), phrase.sound_id)], label)
			_expect_fit(phrase.text, Rr3Assets.SCOOP_PHRASE_RECT, label)
			var answers = [Rr3ScoopDialog.PART_IS_NOT_PREFIX + parts[part_index], Rr3ScoopDialog.PART_IS_PREFIX + parts[part_index], Rr3Assets.sentence_part_string_name(parts[part_index])]
			for ii in answers.size():
				_expect_fit(_words.ui_string(Rr3ScoopDialog.TEMPLATE_NAMES[Rr3ScoopRules.Feedback.NOT_IN_PART + ii]), Rr3Assets.SCOOP_DIALOG_TEXT_RECT, label + " feedback", [phrase.text, _words.ui_string(answers[ii])])

func _check_clues(level: int) -> void:
	var stories = _words.clue_stories(level)
	var holder = Node2D.new()
	var story_text = Rr3ClueHoundsStoryText.create(module.flow.base_screen(), holder)
	for story_index in stories.size():
		var story = stories[story_index]
		var label = "level %d story %d" % [level, story.text_id]
		var full_text = PackedStringArray()
		_expect(story.sentences.size() == Rr3ClueHoundsRules.SENTENCE_COUNT and story.pictures.size() == Rr3ClueHoundsRules.PICTURE_COUNT, label, "is short of sentences or pictures")
		for ii in story.sentences.size():
			var sentence = Rr3ClueHoundsSentence.create(story.sentences[ii])
			full_text.append(" ".join(sentence.words.map(func(word): return word.text + word.tail)))
			story_text.show_sentence(sentence)
			_expect(story_text.regions.all(func(region): return Rr3Assets.CLUE_HOUNDS_PAPER_RECT.encloses(region)), label, "sentence %d leaves the paper" % ii)
			_check_clue_parts(sentence, level, "%s sentence %d" % [label, ii])
			_expect_keys([Rr3Assets.clue_sentence_voice(level, story_index, ii)], label)
		_expect_fit(" ".join(full_text), Rect2i(Vector2i.ZERO, Vector2i(Rr3Assets.CLUE_HOUNDS_STORY_TEXT_WIDTH, Rr3Assets.CLUE_HOUNDS_PAPER_RECT.size.y)), label + " reread")
		_expect_fit(story.question, Rr3Assets.CLUE_HOUNDS_QUESTION_TEXT_RECT, label + " question")
		_expect_fit(_words.ui_string(Rr3Assets.CLUE_HOUNDS_ANSWER_STRING), Rr3Assets.CLUE_HOUNDS_FEEDBACK_TEXT_RECT, label + " answer", [story.answer_name])
		_expect_keys([Rr3Assets.clue_question_voice(level, story_index), Rr3Assets.clue_answer_voice(story.pictures[0])], label)
		for picture in story.pictures:
			_expect_keys([Rr3Assets.clue_picture_sheet(picture)] + range(Rr3ClueHoundsRules.CAPTION_VARIANT_COUNT).map(func(variant): return Rr3Assets.clue_caption_voice(picture, variant)), label)
			_expect_fit(_words.clue_mystery_caption(picture), Rr3Assets.CLUE_HOUNDS_CAPTION_RECT, "caption %d" % picture)
		_expect_paper("clue_hounds", {"text_id": story.text_id}, label)
	holder.free()

func _check_clue_parts(sentence: Rr3ClueHoundsSentence, level: int, label: String) -> void:
	var parts = sentence.group_parts
	_expect(parts.size() > 1 and parts.all(func(part): return parts.count(part) == 1), label, "has parts %s" % [parts])
	for group in parts.size():
		var part = parts[group]
		var count = sentence.group_words(group).size()
		var name = _words.clue_part_label(part)
		_expect_fit(_words.ui_string(Rr3Assets.CLUE_HOUNDS_FIND_STRING), Rr3Assets.CLUE_HOUNDS_SIGN_TEXT_RECT, label + " sign", [name])
		_expect_keys([Rr3Assets.clue_find_voice(part)], label)
		var feedbacks: Array = PHRASE_FEEDBACKS if Rr3ClueHoundsRules.selects_phrases(level) else WORD_FEEDBACKS + (ONE_WORD_FEEDBACKS if count == 1 else MANY_WORDS_FEEDBACKS)
		for feedback in feedbacks:
			var values = [name, _words.clue_part_meaning(part)]
			if feedback == Rr3ClueHoundsRules.Feedback.REVEAL_PHRASE or feedback == Rr3ClueHoundsRules.Feedback.REVEAL_WORDS:
				values = [name, sentence.phrase_text(group)]
			elif MANY_WORDS_FEEDBACKS.has(feedback):
				values = [count]
			_expect_fit(_words.ui_string(Rr3Assets.CLUE_HOUNDS_FEEDBACK_STRINGS[feedback]), Rr3Assets.CLUE_HOUNDS_FEEDBACK_TEXT_RECT, "%s feedback %d" % [label, feedback], values)
			_expect_keys(Rr3Assets.clue_feedback_voices(feedback, part, count), "%s feedback %d" % [label, feedback])

func _check_peeks(level: int) -> void:
	var stories = _words.peek_stories(level)
	for story_index in stories.size():
		var story = Rr3SneakPeekStory.create(stories[story_index])
		var label = "level %d story %d" % [level, story.text_id]
		for ii in Rr3SneakPeekRules.QUESTION_COUNT:
			_check_peek_question(story, ii, "%s question %d" % [label, ii])
			_expect_keys([Rr3Assets.peek_sentence_voice(level, story_index, ii)], label)
		_expect_fit(story.story_text, Rect2i(Vector2i.ZERO, Vector2i(Rr3Assets.SNEAK_PEEK_CHOICE_WIDTH, Rr3Assets.SNEAK_PEEK_STORY_RECT.size.y)), label + " page")
		var cartoon_set: Dictionary = Rr3Assets.SNEAK_PEEK_CARTOON_SETS[story.set]
		var sheets: Array = cartoon_set.sheets[story.cartoon - 1]
		_expect(sheets.any(func(key): return key != ""), label, "has no cartoon")
		_expect_keys(sheets + cartoon_set.backgrounds, label)
		_expect_paper("sneak_peek", {"text_id": story.text_id}, label)

func _check_peek_question(story: Rr3SneakPeekStory, question: int, label: String) -> void:
	var correct: Dictionary = story.sentences[question]
	var choices: Array = [correct] + story.wrong[question]
	var is_order = question < Rr3SneakPeekRules.ORDER_QUESTION_COUNT
	var bottom = Rr3Assets.SNEAK_PEEK_CHOICE_ORIGIN.y
	for choice in choices:
		bottom += _text_height(choice.text.strip_edges(), Rr3Assets.SNEAK_PEEK_CHOICE_WIDTH, label) + _font.line_height() / 2
		_expect(choices.all(func(other): return is_same(other, choice) or other.text != choice.text), label, "has two equal choices")
		_expect(not is_order or is_same(choice, correct) or choice.parts != correct.parts, label, "has two right orders")
		var feedbacks = [Rr3SneakPeekRules.Feedback.CORRECT_ORDER if is_order else Rr3SneakPeekRules.Feedback.CORRECT_SENTENCE]
		if not is_same(choice, correct):
			feedbacks = [Rr3SneakPeekRules.Feedback.CHOSEN_ORDER if is_order else Rr3SneakPeekRules.ending_feedback(choice.parts)]
		for feedback in feedbacks:
			_expect_fit(_words.ui_string(Rr3Assets.SNEAK_PEEK_FEEDBACK_STRINGS[feedback]).replace("%s", _words.peek_order_text(choice.parts)), Rr3Assets.SNEAK_PEEK_BUBBLE_TEXT_RECT, label + " feedback")
			_expect_keys(Rr3Assets.peek_feedback_voices(feedback, choice.parts), label)
	_expect(bottom <= Rr3Assets.SNEAK_PEEK_PLATE_RECT.position.y, label, "runs under the plate")
	var text = _words.ui_string(Rr3Assets.SNEAK_PEEK_FIND_STRING if is_order else Rr3Assets.SNEAK_PEEK_FINISH_STRING)
	_expect_fit(text.replace("%s", _words.peek_order_text(correct.parts)), Rr3Assets.SNEAK_PEEK_PLATE_TEXT_RECT, label + " plate")
	var kind = Rr3SneakPeekRules.Kind.ORDER if is_order else Rr3SneakPeekRules.Kind.ENDING
	_expect_keys(Rr3Assets.peek_prompt_voices(kind, correct.parts, true), label)

func _check_ed_words(level: int) -> void:
	for record in _words.ed_words_stories(level):
		var story = Rr3EdWordsStory.create(record)
		var label = "level %d story %d" % [level, story.text_id]
		var filled: Array = []
		_expect(story.template.count(Rr3EdWordsRules.PLACEHOLDER) == Rr3EdWordsRules.SENTENCE_COUNT and story.sentences.size() == Rr3EdWordsRules.SENTENCE_COUNT, label, "does not have five blanks")
		for sentence in story.sentences:
			var parts: Array = sentence.parts
			_expect(parts.size() == Rr3EdWordsRules.CHOICE_COUNT and parts.all(func(part): return parts.count(part) == 1), label, "has parts %s" % [parts])
			_expect(sentence.phrases.size() == Rr3EdWordsRules.TYPED_ROW, label, "is short of phrases")
			for part in parts:
				_check_ed_words_part(part, label)
			var row: Rect2i = Rr3Assets.ED_WORDS_PHRASE_ROW_RECTS[0]
			for phrase in sentence.phrases:
				_expect_fit(phrase, row, label + " phrase")
			_expect_fit(_words.ui_string(Rr3Assets.ED_WORDS_TYPE_OWN_STRING), row, label + " own words", [_part_name(parts[0])])
			filled.append(sentence.phrases.reduce(func(longest, phrase): return phrase if phrase.length() > longest.length() else longest))
		_expect_paper("ed_words", {"text": story.template % filled}, label)

func _check_ed_words_part(part: int, label: String) -> void:
	_expect_fit(_words.ed_words_box_label(part), Rr3Assets.ED_WORDS_LABEL_BOX_RECT, label + " box")
	for feedback in range(Rr3EdWordsRules.Feedback.HAS_PART, Rr3EdWordsRules.Feedback.size()):
		_expect_fit(_words.ui_string(Rr3Assets.ED_WORDS_FEEDBACK_STRINGS[feedback]), Rr3Assets.ED_WORDS_BUBBLE_TEXT_RECT, label + " feedback", [_part_name(part)])
		_expect_keys(Rr3Assets.ed_words_feedback_voices(feedback, part), label)

func _part_name(part: int) -> String:
	return _words.sentence_part_label(Rr3Assets.ED_WORDS_PART_KEYS[part])
