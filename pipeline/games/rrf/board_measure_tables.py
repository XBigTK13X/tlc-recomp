from pipeline.games.rrf import clip_tables, table_readers
from pipeline.games.rrf.table_readers import ADD_EAX, PUSH_BYTE, PUSH_DWORD, DataTableError

BABS = "babs"
RABBIT = "rabbit"
SPEAKERS = {0x00442404: BABS, 0x00442408: RABBIT}
UNIT_COUNT = 3
AMOUNT_COUNT = 9
PROJECT_COUNT = 4
LAST_PROJECT = PROJECT_COUNT - 1
BOARD_HEIGHT = 270
EXTRA_LENGTH = 5
LOAD_ECX_BY_EDX = (bytes.fromhex("8b0c95"), 4)
PUSH_STEP_COUNT = 11
PUSH_STEP_COUNT_ROW = (0x0040D953, bytes.fromhex("b9"), 4)
UNITS = (0x0040E2B4, *LOAD_ECX_BY_EDX)
PUSH_STEPS = (0x0040D95B, *clip_tables.PUSH_INDEXED_EDX)
DRAW_VAS = (
    ((0x0040CE72, 0x0040CE84, 0x0040CE9A), (0x0040CE30, 0x0040CE42, 0x0040CE58), (0x0040CDE5, 0x0040CDF9, 0x0040CE11)),
    ((0x0040CF9A, 0x0040CFAE, 0x0040CFC6), (0x0040CF52, 0x0040CF66, 0x0040CF7E), (0x0040CF07, 0x0040CF1B, 0x0040CF33)),
    ((0x0040D107, 0x0040D11B, 0x0040D133), (0x0040D0BF, 0x0040D0D3, 0x0040D0EB), (0x0040D074, 0x0040D088, 0x0040D0A0)),
)
LOWEST_CODES = (
    (12, bytes.fromhex("83c6"), bytes.fromhex("46")),
    (12, bytes.fromhex("83c7"), bytes.fromhex("47")),
    (10, bytes.fromhex("83c0"), bytes.fromhex("40")),
)
FIRST_VISIT_VAS = (0x0040DCF2, 0x0040DD11, 0x0040DD30, 0x0040DD4F)
GREETINGS = (0x0040DD9D, (0x0040DD93, *PUSH_BYTE))
OPENER_BASE = (0x0040D60B, bytes.fromhex("8d93"), 4)
CLOSER_BASE = (0x0040D67E, *clip_tables.ADD_EBX)
COMMON_OPENER_COUNT = (0x0040D5ED, *PUSH_BYTE)
LEVEL_THREE_OPENER_COUNT = (0x0040D5D7, *PUSH_BYTE)
LEVEL_THREE_FIRST_OPENER = (0x0040D5E3, bytes.fromhex("83c3"), 1)
AMOUNT_VA = 0x0040D504
HALF_VA = 0x0040D52D
UNIT_NAME_ROWS = (
    (0x0040D5AF, *ADD_EAX),
    (0x0040D589, *clip_tables.ADD_ECX),
    (0x0040D563, *clip_tables.ADD_EDX),
)
UNIT_NAME_FORMS = 2
TIP_VAS = ((0x0040E24E, 0x0040E26D), (0x0040E384, 0x0040E3A3), (0x0040E3FA, 0x0040E419))
HELP_VAS = {
    "stacked": (0x0040E57A, 0x0040E591, 0x0040E5A8),
    "carrying": (0x0040E613, 0x0040E62A),
    "empty": (0x0040E643, 0x0040E65A, 0x0040E671),
}
HELP_LEVEL_VAS = {"level_2": 0x0040E5C8, "level_3": 0x0040E5F1}
NOT_MEASURED = (0x0040E6FA, (0x0040E6F0, *PUSH_BYTE))
PRAISE = (0x0040DEEF, (0x0040DEE5, *PUSH_BYTE))
WRONG_RUNS = {
    "openers": (0x0040DF2B, (0x0040DF21, *PUSH_BYTE)),
    "too_long": (0x0040DF75, (0x0040DF6B, *PUSH_BYTE)),
    "too_short": (0x0040DFA6, (0x0040DF9C, *PUSH_BYTE)),
    "ends": (0x0040DFE8, (0x0040DFDE, *PUSH_BYTE)),
}
RABBIT_LINE_VA = 0x0040E87C
IDLE = (0x0040E830, (0x0040E826, *PUSH_BYTE))
FINISHED = (0x0040DB28, *clip_tables.ADD_ECX)
RABBIT_FINISHED = (0x0040DB65, *ADD_EAX)
FINISH_ENDS = (0x0040DBBA, (0x0040DBB0, *PUSH_BYTE))
GESTURE_VAS = {
    "arrive": (0x0040DCC6, 0x0040DB90),
    "turn": (0x0040DA00, 0x0040DBD6),
    "hammer": (0x0040DA1B, 0x0040DBF1),
    "rabbit_out": (0x0040DAAF,),
    "look": (0x0040DB07,),
    "turn_back": (0x0040DB45,),
}
LAST_BEHIND = (0x0040DAE6, bytes.fromhex("ba"), 4)
OTHER_BEHIND_CODE = (0x0040DAEB, bytes.fromhex("85c075014a"))
LOAD_ESI = (bytes.fromhex("8b35"), 4)
PUSH_TRACK_VAS = (0x0040C5E4, 0x0040D926)
LAST_PUSH_TRACK_VAS = (0x0040C5F4, 0x0040D91E)
LAST_PUSH_PROJECT = (0x0040D915, bytes.fromhex("833db0244400"), 1)
CLIP_LISTS = (
    "greetings",
    "openers",
    "closers",
    "amounts",
    "not_measured",
    "praise",
    "idle",
    "finished",
    "rabbit_finished",
    "finish_ends",
)


def read_table(image, resource_index):
    def key(address):
        return table_readers.read_key(image, address)

    def keys(addresses):
        return [key(address) for address in addresses]

    def voices(run):
        return table_readers.read_voice_run(image, run)

    def project_keys(row):
        return table_readers.key_run(table_readers.read_code_immediate(image, *row), PROJECT_COUNT)

    opener_count = read_opener_count(image)
    clip_tables.require_count(image, PUSH_STEP_COUNT_ROW[0], PUSH_STEP_COUNT, PUSH_STEP_COUNT_ROW[1:])
    return {
        "units": table_readers.read_indexed_table(image, UNITS, UNIT_COUNT),
        "draws": [[read_draw(image, addresses) for addresses in level] for level in DRAW_VAS],
        "push_steps": table_readers.read_indexed_table(image, PUSH_STEPS, PUSH_STEP_COUNT),
        "first_visit": clip_tables.read_lines(image, SPEAKERS, FIRST_VISIT_VAS),
        "greetings": voices(GREETINGS),
        "openers": read_every_other(image, OPENER_BASE, opener_count),
        "closers": read_every_other(image, CLOSER_BASE, opener_count),
        "amounts": table_readers.read_key_run(image, AMOUNT_VA, AMOUNT_COUNT, first_offset=1),
        "half": key(HALF_VA),
        "unit_names": [
            table_readers.key_run(table_readers.read_code_immediate(image, *row), UNIT_NAME_FORMS)
            for row in UNIT_NAME_ROWS
        ],
        "tips": [keys(addresses) for addresses in TIP_VAS],
        "help": {
            **{name: keys(addresses) for name, addresses in HELP_VAS.items()},
            **{name: key(address) for name, address in HELP_LEVEL_VAS.items()},
        },
        "not_measured": voices(NOT_MEASURED),
        "praise": voices(PRAISE),
        "wrong": {name: voices(run) for name, run in WRONG_RUNS.items()},
        "rabbit_line": key(RABBIT_LINE_VA),
        "idle": voices(IDLE),
        "finished": project_keys(FINISHED),
        "rabbit_finished": project_keys(RABBIT_FINISHED),
        "finish_ends": voices(FINISH_ENDS),
        "gestures": read_gestures(image),
    }


def read_opener_count(image):
    common_count = table_readers.read_code_immediate(image, *COMMON_OPENER_COUNT)
    first_of_level_three = table_readers.read_code_immediate(image, *LEVEL_THREE_FIRST_OPENER)
    if first_of_level_three != common_count:
        raise DataTableError(f"level 3 openers start at {first_of_level_three}, after {common_count} others")
    return common_count + table_readers.read_code_immediate(image, *LEVEL_THREE_OPENER_COUNT)


def read_every_other(image, row, count):
    first_clip = table_readers.read_code_immediate(image, *row)
    return [str(first_clip + 2 * index) for index in range(count)]


def read_lowest(image, address, code):
    distance, add_code, increment_code = code
    if image.read_bytes(address + distance, len(increment_code)) == increment_code:
        return 1
    return table_readers.read_code_immediate(image, address + distance, add_code, 1)


def read_draw(image, addresses):
    draws = {
        (table_readers.read_code_immediate(image, address, *PUSH_BYTE), read_lowest(image, address, code))
        for address, code in zip(addresses, LOWEST_CODES, strict=True)
    }
    if len(draws) != 1:
        raise DataTableError(f"the three numbers at 0x{addresses[0]:08X} are drawn from {sorted(draws)}")
    return list(draws.pop())


def read_gestures(image):
    gestures = {
        name: str(table_readers.read_shared_immediate(image, [(address, *PUSH_DWORD) for address in addresses]))
        for name, addresses in GESTURE_VAS.items()
    }
    table_readers.require_code(image, *OTHER_BEHIND_CODE)
    last_behind = table_readers.read_code_immediate(image, *LAST_BEHIND)
    clip_tables.require_count(image, LAST_PUSH_PROJECT[0], LAST_PROJECT, LAST_PUSH_PROJECT[1:])
    push = clip_tables.read_loaded_key(image, *PUSH_TRACK_VAS, LOAD_ESI)
    last_push = clip_tables.read_loaded_key(image, *LAST_PUSH_TRACK_VAS, LOAD_ESI)
    return {
        **gestures,
        "rabbit_behind": [str(last_behind - 1)] * LAST_PROJECT + [str(last_behind)],
        "push": [push] * LAST_PROJECT + [last_push],
    }


def clips_of(table):
    clips = {line["clip"] for line in table["first_visit"]}
    clips.update(clip for name in CLIP_LISTS for clip in table[name])
    clips.update(clip for name in ("unit_names", "tips") for group in table[name] for clip in group)
    clips.update(clip for group in table["wrong"].values() for clip in group)
    clips |= {table["half"], table["rabbit_line"]}
    return clips | keys_within(table["help"]) | keys_within(table["gestures"])


def keys_within(groups):
    return {key for group in groups.values() for key in ([group] if isinstance(group, str) else group)}


def resource_keys_of(table):
    return clip_tables.clip_kinds(clips_of(table))


def boards_of(table):
    for level_index, draws in enumerate(table["draws"]):
        for unit, (number_range, lowest) in zip(table["units"], draws, strict=True):
            for number in range(lowest, lowest + number_range):
                halves = number if level_index else 2 * number
                yield unit, halves, halves * unit // 2 + (EXTRA_LENGTH if level_index == 2 else 0)


def validate(table, resource_index):
    if table["units"] != sorted(set(table["units"]), reverse=True):
        raise DataTableError(f"the blocks are {table['units']} high")
    if min(number_range for draws in table["draws"] for number_range, _ in draws) < UNIT_COUNT:
        raise DataTableError("three different boards cannot be drawn")
    for unit, halves, length in boards_of(table):
        block_count = -(-length // unit)
        if max(length, block_count * unit) > BOARD_HEIGHT:
            raise DataTableError(f"a board of {length} with blocks of {unit} is too high")
        if not 1 <= halves // 2 <= len(table["amounts"]):
            raise DataTableError(f"{halves // 2} units cannot be said")
    if sum(table["push_steps"]) <= 0:
        raise DataTableError("the project is never pushed away")
