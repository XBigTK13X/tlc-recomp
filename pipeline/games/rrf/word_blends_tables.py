from pipeline.games.rrf import clip_tables, entries, table_readers, texts
from pipeline.games.rrf.clip_tables import ADD_EBX, ADD_ECX, ADD_EDX, LOAD_EAX_FROM_EBX
from pipeline.games.rrf.table_readers import ADD_EAX, COMPARE_EBX, PUSH_BYTE, DataTableError

OWL = "owl"
HELPER = "helper"
WORD = "word"
SPEAKERS = {0x00442FB8: OWL, 0x00442FBC: HELPER}
WORD_SPEAKER_VA = 0x0041D87D
LEVEL_COUNT = 3
COLUMN_BY_LEVEL = (0, 2, 1)
BLEND_LENGTH = 2
FIRST_COLUMN, MIDDLE_COLUMN, LAST_COLUMN = range(3)

FIGURE_BASE = (0x0041CA26, *LOAD_EAX_FROM_EBX)
FIGURE_COUNT = (0x0041CA3B, *COMPARE_EBX)
PLACE_COUNT = (0x0041C9D7, *COMPARE_EBX)
FIRST_VISIT_VAS = (
    0x0041DAC6,
    0x0041DAE5,
    0x0041DB04,
    0x0041DB23,
    0x0041DB42,
    0x0041DB61,
    0x0041DB80,
    0x0041DB9F,
    0x0041DBBE,
    0x0041DBDD,
    0x0041DBFC,
)
FIRST_VISIT_LEVEL_VAS = (0x0041DC2F, 0x0041DC50, 0x0041DC71)
FIRST_VISIT_END_VA = 0x0041DC90
GREETING_VAS = (
    (0x0041DCDA, 0x0041DCF9, 0x0041DD18, 0x0041DD37, 0x0041DD56),
    (0x0041DD7A, 0x0041DD99, 0x0041DDB8, 0x0041DDD7, 0x0041DDF6),
    (0x0041DE17, 0x0041DE36, 0x0041DE55, 0x0041DE74),
)
QUESTION_BASE = (0x0041D95E, *ADD_ECX)
QUESTION_COUNT = (0x0041E820, bytes.fromhex("83fa"), 1)
EXPLANATION_COUNT = (0x0041D8A4, *PUSH_BYTE)
EXPLANATION_STEP = (0x0041D8AE, bytes.fromhex("8d1c40"))
EXPLANATION_VAS = (0x0041D8C7, 0x0041D8E6, 0x0041D907)
HINT_VAS = (0x0041E379, 0x0041E398, 0x0041E3B9)
IDLE_COUNT = (0x0041E432, *PUSH_BYTE)
IDLE_VAS = (0x0041E43C, 0x0041E46A, 0x0041E489, 0x0041E4AA)
IDLE_SPEAKER_DISTANCE = 0x17
TURN_BASE = (0x0041E1CF, *ADD_EAX)
CARRY_HELPER = (0x0041DF5E, *ADD_EDX)
CARRY_FIGURE = (0x0041DF76, *ADD_ECX)
ACTION_VAS = {
    "right_action": {"helper": 0x0041DFA7, "figure": 0x0041DFB7, "sound": 0x0041CA70},
    "wrong_action": {"helper": 0x0041DFD9, "figure": 0x0041DFE9, "sound": 0x0041CAA0},
}
PRAISE_TURN_VA = 0x0041E211
PRAISE_CLIPS = (0x0041E23B, (0x0041E231, *PUSH_BYTE))
PRAISE_TURN_BACK_VA = 0x0041E257
PRAISE_SECOND = (0x0041E290, (0x0041E286, *PUSH_BYTE))
WRONG_FIRST_VAS = (0x0041E2D3, 0x0041E2EE)
WRONG_SECOND_VAS = (0x0041E30B, 0x0041E32E)
PICK_COUNTS = {0x0041DCAD: len(GREETING_VAS), 0x0041E2B4: 2}
REWARD_COUNT = (0x0041CCB9, *PUSH_BYTE)
REWARD_SHEET_BASE = (0x0041CCEB, *ADD_ECX)
REWARD_TURN_VA = 0x0041D999
REWARD_OWL_VA = 0x0041D9B9
REWARD_OWL_DISTANCE = 0x0D
REWARD_HELPER_VA = 0x0041D9DB
REWARD_HELPER_DISTANCE = 0x0E
REWARD_EXTRA = (0x0041DA13, bytes.fromhex("833db8304400"), 1)
REWARD_EXTRA_VA = 0x0041DA28
REWARD_ENDING_LIMIT = (0x0041DA43, bytes.fromhex("b8"), 4)
REWARD_ENDING_VA = 0x0041DA54
REWARD_TURN_BACK_VA = 0x0041DA70
SOUND_VAS = {
    "click_sound": 0x0041CA90,
    "carry_sound": 0x0041CA80,
    "down_sound": 0x0041CAB0,
    "up_sound": 0x0041CAC0,
}


def read_table(image, resource_index):
    for address, count in PICK_COUNTS.items():
        clip_tables.require_count(image, address, count)
    groups = texts.read_blend_groups(*(resource_index[entries.TEXT][str(text_id)] for text_id in texts.BLEND_IDS))
    figure_count = table_readers.read_code_immediate(image, *FIGURE_COUNT)
    if len(groups) != figure_count:
        raise DataTableError(f"{len(groups)} blends for {figure_count} figures")
    figures = read_run(image, FIGURE_BASE, figure_count)
    word_line = [clip_tables.read_global(image, WORD_SPEAKER_VA, SPEAKERS, "speaker"), WORD]
    levels = range(LEVEL_COUNT)
    return {
        "blends": [{"blend": group.name, "figure": figure} for group, figure in zip(groups, figures)],
        "words": [[read_words(group, COLUMN_BY_LEVEL[level], groups) for group in groups] for level in levels],
        "first_visit": [
            [spoken(image, address) for address in (*FIRST_VISIT_VAS, FIRST_VISIT_LEVEL_VAS[level], FIRST_VISIT_END_VA)]
            for level in levels
        ],
        "greetings": [[spoken(image, address) for address in variant] for variant in GREETING_VAS],
        "questions": read_run(image, QUESTION_BASE, table_readers.read_code_immediate(image, *QUESTION_COUNT)),
        "explanations": [read_explanations(image, level) for level in levels],
        "hints": [read_hint(image, level, word_line) for level in levels],
        "idle": [read_idle(image, level, word_line) for level in levels],
        **read_actions(image),
        "praise": {
            "turn": table_readers.read_key(image, PRAISE_TURN_VA),
            "clips": table_readers.read_voice_run(image, PRAISE_CLIPS),
            "turn_back": table_readers.read_key(image, PRAISE_TURN_BACK_VA),
            "second": table_readers.read_voice_run(image, PRAISE_SECOND),
        },
        "wrong_answers": [read_wrong_answers(image, level, word_line) for level in levels],
        "rewards": read_rewards(image),
        **{name: table_readers.read_key(image, address) for name, address in SOUND_VAS.items()},
    }


def spoken(image, address, reader=table_readers.PUSH_DWORD, distance=clip_tables.SPEAKER_DISTANCE, offset=0):
    return clip_tables.read_spoken(image, SPEAKERS, address, reader, distance, offset)


def read_run(image, row, count):
    return table_readers.key_run(table_readers.read_code_immediate(image, *row), count)


def split_word(word, blend, column):
    if column == FIRST_COLUMN:
        position = 0
    elif column == LAST_COLUMN:
        position = len(word) - BLEND_LENGTH
    else:
        position = word.find(blend, 1)
    before, found, after = word[:position], word[position : position + BLEND_LENGTH], word[position + BLEND_LENGTH :]
    if position < 0 or found != blend or bool(before) == (column == FIRST_COLUMN) or bool(after) == (column == LAST_COLUMN):
        raise DataTableError(f"a word of column {column} lacks its blend")
    return before, after


def read_words(group, column, groups):
    words = []
    for question in group.levels[column]:
        if question.word_sound is None:
            raise DataTableError("a blend word has no sound")
        before, after = split_word(question.word, group.name, column)
        choices = [
            {"blend": blend, "clip": str(clip)} for blend, clip in zip(question.choices, question.choice_sounds)
        ]
        if groups[question.choices[0]] is not group:
            raise DataTableError("a blend word does not offer its own blend first")
        words.append(
            {
                "word": question.word,
                "before": before,
                "after": after,
                "clip": str(question.word_sound),
                "choices": choices,
            }
        )
    return words


def read_explanations(image, level):
    table_readers.require_code(image, *EXPLANATION_STEP)
    begin, explanation, end = EXPLANATION_VAS
    return [
        [
            spoken(image, begin),
            spoken(image, explanation, ADD_EBX, offset=variant * LEVEL_COUNT + level),
            spoken(image, end),
        ]
        for variant in range(table_readers.read_code_immediate(image, *EXPLANATION_COUNT))
    ]


def read_hint(image, level, word_line):
    begin, hint, end = HINT_VAS
    return [spoken(image, begin), spoken(image, hint, ADD_EBX, offset=level), spoken(image, end), list(word_line)]


def read_idle(image, level, word_line):
    owl, begin, helper, end = IDLE_VAS
    return [
        [
            spoken(image, owl, ADD_EAX, IDLE_SPEAKER_DISTANCE, variant),
            list(word_line),
            spoken(image, begin),
            spoken(image, helper, ADD_EBX, offset=level),
            spoken(image, end),
        ]
        for variant in range(table_readers.read_code_immediate(image, *IDLE_COUNT))
    ]


def read_actions(image):
    place_count = table_readers.read_code_immediate(image, *PLACE_COUNT)
    helpers = read_run(image, CARRY_HELPER, place_count)
    figures = read_run(image, CARRY_FIGURE, place_count)
    return {
        "turns": read_run(image, TURN_BASE, place_count),
        "carries": [{"helper": helper, "figure": figure} for helper, figure in zip(helpers, figures)],
        **{
            name: {part: table_readers.read_key(image, address) for part, address in parts.items()}
            for name, parts in ACTION_VAS.items()
        },
    }


def read_wrong_answers(image, level, word_line):
    opening, by_level = WRONG_SECOND_VAS
    return [
        [*(spoken(image, address) for address in WRONG_FIRST_VAS), list(word_line)],
        [spoken(image, opening), spoken(image, by_level, ADD_EAX, offset=level), list(word_line)],
    ]


def read_rewards(image):
    reward_count = table_readers.read_code_immediate(image, *REWARD_COUNT)
    extra_reward = table_readers.read_code_immediate(image, *REWARD_EXTRA)
    ending_limit = table_readers.read_code_immediate(image, *REWARD_ENDING_LIMIT)
    rewards = []
    for reward, sheet in enumerate(read_run(image, REWARD_SHEET_BASE, reward_count)):
        if reward == extra_reward:
            ending = spoken(image, REWARD_EXTRA_VA)
        else:
            ending = spoken(image, REWARD_ENDING_VA, ADD_EAX, offset=min(reward, ending_limit))
        rewards.append(
            {
                "sheet": sheet,
                "before": [
                    spoken(image, REWARD_TURN_VA),
                    spoken(image, REWARD_OWL_VA, ADD_EAX, REWARD_OWL_DISTANCE, reward),
                    spoken(image, REWARD_HELPER_VA, ADD_EDX, REWARD_HELPER_DISTANCE, reward),
                ],
                "after": [ending, spoken(image, REWARD_TURN_BACK_VA)],
            }
        )
    return rewards


def speeches_of(table):
    return [
        *table["first_visit"],
        *table["greetings"],
        *(speech for level in table["explanations"] for speech in level),
        *table["hints"],
        *(speech for name in ("idle", "wrong_answers") for level in table[name] for speech in level),
        *(reward[part] for reward in table["rewards"] for part in ("before", "after")),
    ]


def words_of(table):
    return [word for level in table["words"] for group in level for word in group]


def action_tracks(table):
    actions = [*table["carries"], *(table[name] for name in ACTION_VAS)]
    return {action[part] for action in actions for part in ("helper", "figure")}


def resource_keys_of(table):
    praise = table["praise"]
    clips = {clip for speech in speeches_of(table) for _, clip in speech if clip != WORD}
    clips |= {*table["questions"], *table["turns"], *praise["clips"], *praise["second"]}
    clips |= {praise["turn"], praise["turn_back"], *action_tracks(table)}
    for word in words_of(table):
        clips |= {word["clip"], *(choice["clip"] for choice in word["choices"])}
    return clip_tables.merge_kinds(
        clip_tables.clip_kinds(clips),
        {
            entries.CHARACTER: {blend["figure"] for blend in table["blends"]},
            entries.ANIMATION: {reward["sheet"] for reward in table["rewards"]},
            entries.SOUND: {*(table[name] for name in SOUND_VAS), *(table[name]["sound"] for name in ACTION_VAS)},
        },
    )


def validate(table, resource_index):
    if len({blend["blend"] for blend in table["blends"]}) != len(table["blends"]):
        raise DataTableError("two figures carry the same blend")
    if any(not group for level in table["words"] for group in level):
        raise DataTableError("a blend has no word at a level")
    for word in words_of(table):
        if len({choice["blend"] for choice in word["choices"]}) != len(table["turns"]):
            raise DataTableError("a blend word offers the same blend twice")
