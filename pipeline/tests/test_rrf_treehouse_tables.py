import pytest

from pipeline.games.rrf import animations, entries, sounds, word_blends_tables
from pipeline.tests.test_rrf_data_tables import retail_resources, retail_tables

TREEHOUSE_CHARACTERS = {"rabbit": "1902", "owl": "1903"}
SPELLING_CHARACTERS = {"rabbit": "1010", "singer": "1009"}
SPELLING_TALKER_SHEET = "1003"
BLEND_CHARACTERS = {"owl": "1113", "helper": "1114"}
STORY_OWL = "1507"
FIGURE_FRAMES = [5, 5, 5, 1, 4, 4]


@pytest.fixture(scope="module")
def track_of(retail_resources):
    _, resource_index = retail_resources

    def read(clip):
        if clip in resource_index[entries.TRACK]:
            return sounds.decode_track(resource_index[entries.TRACK][clip])
        return sounds.decode_speech(resource_index[entries.SPEECH][clip]).track

    return read


@pytest.fixture(scope="module")
def pose_count_of(retail_resources):
    _, resource_index = retail_resources
    return lambda sheet: len(animations.decode_character(resource_index[entries.CHARACTER][sheet]).poses)


def assert_fits(track, pose_count):
    poses = {track.pose(index) for index in range(track.frame_count)} - {None}
    assert poses and max(poses) < pose_count


def test_retail_treehouse(retail_tables, track_of, pose_count_of):
    treehouse = retail_tables["treehouse"]
    assert len(treehouse["first_visit"]) == 11
    assert [len(speech) for speech in treehouse["arrivals"]] == [3] * 3
    assert [len(speech) for speech in treehouse["returns"]] == [1] * 3
    assert [len(treehouse[name]) for name in ("arrivals_done", "returns_done", "farewell")] == [5, 3, 2]
    assert {speaker: len(variants) for speaker, variants in treehouse["hints"].items()} == {"owl": 1, "rabbit": 2}
    assert [len(choice) for choice in treehouse["idle"]] == [1, 1]
    assert not any(treehouse["entries"].values())
    speeches = [treehouse[name] for name in ("first_visit", "arrivals_done", "returns_done", "farewell")]
    speeches += treehouse["arrivals"] + treehouse["returns"]
    speeches += [speech for group in (*treehouse["hints"].values(), *treehouse["idle"]) for speech in group]
    pose_counts = {speaker: pose_count_of(sheet) for speaker, sheet in TREEHOUSE_CHARACTERS.items()}
    for line in (line for speech in speeches for line in speech):
        assert_fits(track_of(line["clip"]), pose_counts[line["speaker"]])


def test_retail_picture_spelling(retail_tables, retail_resources, track_of, pose_count_of):
    table = retail_tables["picture_spelling"]
    words = table["words"]
    assert sorted(word["class"] for word in words) == [1] * 4 + [2] * 7
    assert (table["never_dealt"], words[table["never_dealt"]]["class"], table["solved_for_class_two"]) == (9, 2, 2)
    wrong_clips = [clip for word in words for question in word["questions"] for clip in question["wrong_clips"]]
    assert len(wrong_clips) == len(set(wrong_clips)) == 44
    assert not set(wrong_clips) & {word["word_clip"] for word in words}
    for word in words:
        assert sum(question["word"].index(question["right"]) == 0 for question in word["questions"]) == 1
    assert [len(table["first_visit"]), len(table["first_visit_question"])] == [5, 4]
    assert [len(speech) for speech in table["greetings"]] == [4, 4]
    assert {speaker: list(map(len, variants)) for speaker, variants in table["hints"].items()} == {
        "rabbit": [1, 1],
        "singer": [1],
    }
    pose_counts = {speaker: pose_count_of(sheet) for speaker, sheet in SPELLING_CHARACTERS.items()}
    talker_frames = animations.frame_count(retail_resources[1][entries.ANIMATION][SPELLING_TALKER_SHEET])
    talker_clips = {*wrong_clips, table["answer_wrong"]["opening"], *table["answer_right"]}
    talker_clips |= {*table["answer_wrong"]["first_letter"], *table["answer_wrong"]["later_letter"]}
    talker_clips |= {word[name] for word in words for name in ("word_clip", "praise_clip")}
    lines = [line for speech in (table["first_visit"], *table["greetings"]) for line in speech]
    lines += [line for variants in table["hints"].values() for speech in variants for line in speech]
    for line in lines:
        if line["speaker"] == "talker":
            talker_clips.add(line["clip"])
        else:
            assert_fits(track_of(line["clip"]), pose_counts[line["speaker"]])
    assert_fits(track_of(table["solved_clip"]), pose_counts["rabbit"])
    for clip in talker_clips:
        assert max(track_of(clip).frames) < talker_frames


def test_retail_missing_words(retail_tables, retail_resources, track_of, pose_count_of):
    table = retail_tables["missing_words"]
    names = "first_visit greetings greeting_sounds explanation idle praise wrong_grammar wrong_sense story_finished"
    assert [len(table[name]) for name in names.split()] == [5, 3, 2, 2, 3, 6, 2, 2, 8]
    assert [len(row) for row in table["turn_rects"]] == [4, 3, 3, 1, 1, 1]
    stories = table["stories"]
    assert [len(story) for story in stories] == [4] * 8
    pages = [page for story in stories for page in story]
    choice_counts = [tuple(len(level["choices"]) for level in page) for page in pages]
    assert (choice_counts.count((6, 7, 8)), choice_counts.count((7, 7, 8))) == (31, 1)
    phrase_counts = [{len(level["phrases"]) for level in page} for page in pages]
    assert all(len(counts) == 1 and counts <= set(range(5, 9)) for counts in phrase_counts)
    totals = [sum(len(page[0]["phrases"]) for page in story) for story in stories]
    assert (min(totals), max(totals)) == (21, 32)
    levels = [level for page in pages for level in page]
    choices = [choice for level in levels for choice in level["choices"]]
    assert all(choice["verdicts"] != ["X", "X"] for choice in choices)
    assert len({choice["word"] for choice in choices if not choice["clip"]}) == 2
    blanks = [phrase for level in levels for phrase in level["phrases"] if phrase["blank"] >= 0]
    assert [sum(not phrase[name] for phrase in blanks) for name in ("before_clip", "after_clip")] == [14, 39]
    pose_count = pose_count_of(STORY_OWL)
    for clip in {choice["owl_clip"] for choice in choices} - {""}:
        assert_fits(track_of(clip), pose_count)
    pictures = retail_resources[1][entries.ANIMATION]
    assert [animations.frame_count(pictures[sheet]) for sheet in ("1506", "1503")] == [32, 6]


def test_retail_word_blends(retail_tables, retail_resources, track_of, pose_count_of):
    table = retail_tables["word_blends"]
    assert len({blend["figure"] for blend in table["blends"]}) == 6
    assert [[len(group) for group in level] for level in table["words"]] == [
        [2, 2, 2, 2, 2, 4],
        [2, 2, 2, 2, 2, 3],
        [2, 2, 2, 2, 2, 4],
    ]
    words = word_blends_tables.words_of(table)
    assert sum(len({choice["clip"] for choice in word["choices"]}) < 3 for word in words) == 1
    assert [len(speech) for speech in table["first_visit"]] == [13] * 3
    assert [len(speech) for speech in table["greetings"]] == [5, 5, 4]
    assert [[len(speech) for speech in level] for level in table["explanations"]] == [[3, 3]] * 3
    assert [len(speech) for speech in table["hints"]] == [4] * 3
    assert [[len(speech) for speech in level] for level in table["idle"]] == [[5] * 3] * 3
    assert [[len(speech) for speech in level] for level in table["wrong_answers"]] == [[3, 3]] * 3
    assert [len(table["praise"][name]) for name in ("clips", "second")] == [8, 2]
    assert (len(table["rewards"]), len(table["questions"])) == (4, 4)
    clips = {name: set() for name in BLEND_CHARACTERS}
    for speaker, clip in (line for speech in word_blends_tables.speeches_of(table) for line in speech):
        if clip != word_blends_tables.WORD:
            clips[speaker].add(clip)
    clips["owl"] |= {*table["questions"], *table["praise"]["clips"], table["praise"]["turn"], table["praise"]["turn_back"]}
    clips["owl"] |= {word["clip"] for word in words}
    actions = [*table["carries"], table["right_action"], table["wrong_action"]]
    clips["helper"] |= {*table["turns"], *table["praise"]["second"], *(action["helper"] for action in actions)}
    clips["helper"] |= {choice["clip"] for word in words for choice in word["choices"]}
    for speaker, sheet in BLEND_CHARACTERS.items():
        pose_count = pose_count_of(sheet)
        for clip in clips[speaker]:
            assert_fits(track_of(clip), pose_count)
    for blend in table["blends"]:
        figure = animations.decode_character(retail_resources[1][entries.CHARACTER][blend["figure"]])
        frames = [max(len(part.frames) for part in pose.animations if part is not None) for pose in figure.poses]
        assert frames == FIGURE_FRAMES
        for action in actions:
            assert_fits(track_of(action["figure"]), len(figure.poses))
