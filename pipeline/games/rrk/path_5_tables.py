import struct

from pipeline.games.rrk import table_readers, texts
from pipeline.games.rrk.table_readers import DataTableError

LIBRARY = "Path5E"
LETTER_COUNT = 26
PICTURE_COUNT = 30
LETTER_CEL_COUNT = 15
PICTURE_LISTS_VA = 0x004AF980
EXCLUDED_LISTS_VA = 0x004AFD28
LETTER_CELS_VA = 0x004AFA50
CHARACTER_COUNT = 4
PLACE_COUNT = 4
OPTION_COUNT = 3
PRONOUN_COUNT = 2
PRONOUN_VA = 0x004B2200
TOKEN_VA = 0x004B2210
PLACE_NAME_VA = 0x004B2220
CHARACTER_NAME_CLIP_VA = 0x004B2230
PLACE_QUESTION_VA = 0x004B2240
PLACE_NAME_CLIP_VA = 0x004B24E0
WEATHER_NAME_CLIP_VA = 0x004B24F0
ANIMAL_NAME_CLIP_VA = 0x004B22F0
ACTION_QUESTION_VA = 0x004B2320
ACTION_NAME_CLIP_VA = 0x004B2330
CLIP_TABLES = {
    "place_clips": (0x004B2250, 16),
    "weather_questions": (0x004B22A8, 2),
    "weather_clips": (0x004B2290, 6),
    "animal_questions": (0x004B22B0, 16),
    "animal_clips": (0x004B2360, 48),
    "action_clips": (0x004B2420, 48),
    "character_prompts": (0x004B2500, 2),
    "mattie_lines": (0x004B2508, 2),
    "saved_lines": (0x004B2510, 2),
}
CUE_SLOTS = {
    "place_question": (0x004B1F90, 4),
    "weather_question": (0x004B1FA0, 4),
    "animal_question": (0x004B1FB0, 16),
    "action_question": (0x004B1FF0, 4),
    "place": (0x004B2000, 16),
    "weather": (0x004B2040, 12),
    "animal": (0x004B2070, 48),
    "action": (0x004B2130, 48),
}
CUE_FILL_CODE = ((0x004557A0, 0x00455889), (0x004558A0, 0x00455CC3))
MOVE_LOADS = {b"\xa1": "eax", b"\x8b\x0d": "ecx", b"\x8b\x15": "edx"}
MOVE_STORES = {b"\xa3": "eax", b"\x89\x0d": "ecx", b"\x89\x15": "edx"}
STORE_IMMEDIATE = b"\xc7\x05"
RETURN = b"\xc3"
PAGE_STRING_VAS = (
    {"question": 0x004B31A4, "completed": 0x004B3198},
    {"question": 0x004B31A4, "completed": 0x004B3198},
    {"question": 0x004B31E8, "completed": 0x004B31D8},
    {"question": 0x004B3218, "completed": 0x004B3208},
)
THE_END_VA = 0x004B3238
FORMAT_VAS = {
    "by_line": 0x004B3230,
    "print_title": 0x004B3450,
    "page_line": 0x004B3448,
    "job_line": 0x004B3424,
}


def read_tables(image, loaded):
    return {"turtle_gate": read_turtle_gate(image), "camp_library": read_camp_library(image, loaded)}


def read_ui_strings(image):
    return {}


def read_turtle_gate(image):
    header = table_readers.read_u32_table(image, PICTURE_LISTS_VA, 2 * LETTER_COUNT)
    pictures = [
        table_readers.read_u32_table(image, pointer, count) if count else []
        for count, pointer in zip(header[0::2], header[1::2])
    ]
    excluded = []
    for pointer in table_readers.read_u32_table(image, EXCLUDED_LISTS_VA, LETTER_COUNT):
        flags = table_readers.read_u32_table(image, pointer, LETTER_COUNT) if pointer else []
        excluded.append([letter for letter, flag in enumerate(flags) if flag])
    return {
        "pictures": pictures,
        "excluded": excluded,
        "letter_cels": table_readers.read_int_table(image, LETTER_CELS_VA, LETTER_COUNT, "i"),
    }


def read_pointed_strings(image, address, count):
    return [table_readers.read_string(image, pointer) for pointer in table_readers.read_u32_table(image, address, count)]


def read_clips(image, loaded, address, count):
    pointers = table_readers.read_u32_table(image, address, count)
    return [table_readers.named_key(image, loaded, LIBRARY, pointer) for pointer in pointers]


def group(values, size):
    return [values[start : start + size] for start in range(0, len(values), size)]


def read_camp_library(image, loaded):
    tokens = read_pointed_strings(image, TOKEN_VA, CHARACTER_COUNT)
    pronouns = read_pointed_strings(image, PRONOUN_VA, CHARACTER_COUNT)
    places = read_pointed_strings(image, PLACE_NAME_VA, PLACE_COUNT)
    name_clips = read_clips(image, loaded, CHARACTER_NAME_CLIP_VA, CHARACTER_COUNT)
    place_questions = read_clips(image, loaded, PLACE_QUESTION_VA, CHARACTER_COUNT)
    action_questions = read_clips(image, loaded, ACTION_QUESTION_VA, CHARACTER_COUNT)
    place_name_clips = read_clips(image, loaded, PLACE_NAME_CLIP_VA, PLACE_COUNT)
    option_total = PLACE_COUNT * OPTION_COUNT
    table = {
        "characters": [
            {
                "token": token,
                "pronoun": pronoun,
                "name_clip": name_clip,
                "place_question": place_question,
                "action_question": action_question,
            }
            for token, pronoun, name_clip, place_question, action_question in zip(
                tokens, pronouns, name_clips, place_questions, action_questions
            )
        ],
        "places": [{"name": name, "name_clip": clip} for name, clip in zip(places, place_name_clips)],
        "weather_names": read_clips(image, loaded, WEATHER_NAME_CLIP_VA, OPTION_COUNT),
        "animal_names": group(read_clips(image, loaded, ANIMAL_NAME_CLIP_VA, option_total), OPTION_COUNT),
        "action_names": group(read_clips(image, loaded, ACTION_NAME_CLIP_VA, option_total), OPTION_COUNT),
    }
    for name, (address, count) in CLIP_TABLES.items():
        table[name] = read_clips(image, loaded, address, count)
    table["cues"] = read_cues(image)
    table["pages"] = read_pages(image, loaded, tokens, pronouns, places)
    table["the_end"] = table_readers.named_key(image, loaded, LIBRARY, THE_END_VA)
    table["formats"] = {name: table_readers.read_ui_string(image, address) for name, address in FORMAT_VAS.items()}
    return table


def read_cue_stores(image):
    stores = {}
    for start, end in CUE_FILL_CODE:
        table_readers.require_section(image, start, table_readers.CODE_SECTION)
        run_moves(image, image.read_bytes(start, end - start), start, stores)
    return stores


def run_moves(image, code, start, stores):
    registers = {}
    position = 0
    while position < len(code):
        opcode = code[position : position + 1]
        if opcode == RETURN:
            return
        if opcode not in MOVE_LOADS and opcode not in MOVE_STORES:
            opcode = code[position : position + 2]
        operand = position + len(opcode)
        width = 8 if opcode == STORE_IMMEDIATE else 4
        known = opcode == STORE_IMMEDIATE or opcode in MOVE_LOADS or opcode in MOVE_STORES
        if not known or operand + width > len(code):
            break
        address = struct.unpack_from("<I", code, operand)[0]
        if opcode == STORE_IMMEDIATE:
            stores[address] = struct.unpack_from("<I", code, operand + 4)[0]
        elif opcode in MOVE_LOADS:
            registers[MOVE_LOADS[opcode]] = stores[address] if address in stores else image.read_u32(address)
        elif MOVE_STORES[opcode] in registers:
            stores[address] = registers[MOVE_STORES[opcode]]
        else:
            break
        position = operand + width
    raise DataTableError(f"unexpected instruction at 0x{start + position:08X} in the cue setup")


def read_cues(image):
    stores = read_cue_stores(image)
    cues = {}
    for name, (base, count) in CUE_SLOTS.items():
        static = table_readers.read_u32_table(image, base, count)
        cues[name] = []
        for index, value in enumerate(static):
            pointer = stores.get(base + 4 * index, value)
            if not pointer:
                raise DataTableError(f"camp_library cue slot {name} {index} is empty")
            word_count = table_readers.read_u32_table(image, pointer, 1)[0]
            cues[name].append(table_readers.read_u32_table(image, pointer, word_count + 1)[1:])
    return cues


def read_pages(image, loaded, tokens, pronouns, places):
    token_places = [(token, place.upper()) for token in tokens for place in places]
    subjects = [
        [(token,) for token in tokens],
        [(pronoun,) for pronoun in dict.fromkeys(pronouns)],
        token_places,
        token_places,
    ]
    choice_counts = (PLACE_COUNT, OPTION_COUNT, OPTION_COUNT, OPTION_COUNT)
    pages = []
    for addresses, page_subjects, choice_count in zip(PAGE_STRING_VAS, subjects, choice_counts):
        pages.append(
            {
                "question": [
                    table_readers.named_key(image, loaded, LIBRARY, addresses["question"], *subject)
                    for subject in page_subjects
                ],
                "completed": [
                    table_readers.named_key(image, loaded, LIBRARY, addresses["completed"], *subject, letter_code)
                    for subject in page_subjects
                    for letter_code in range(ord("A"), ord("A") + choice_count)
                ],
            }
        )
    return pages


def clip_keys(table):
    keys = set(table["weather_names"])
    keys |= {key for rows in (table["animal_names"], table["action_names"]) for row in rows for key in row}
    keys |= {row[field] for row in table["characters"] for field in ("name_clip", "place_question", "action_question")}
    keys |= {row["name_clip"] for row in table["places"]}
    keys |= {key for name in CLIP_TABLES for key in table[name]}
    return keys


def string_keys(table):
    keys = {key for page in table["pages"] for rows in page.values() for key in rows}
    return keys | {table["the_end"]}


def resource_keys_of(tables):
    table = tables["camp_library"]
    return {"SND": clip_keys(table), "STR": string_keys(table)}


def validate(tables, loaded):
    validate_turtle_gate(tables["turtle_gate"])
    validate_cues(tables["camp_library"], loaded)


def validate_turtle_gate(table):
    used = sorted(picture for pictures in table["pictures"] for picture in pictures)
    require(used == list(range(PICTURE_COUNT)), "turtle_gate pictures are not each used once")
    for letter, (pictures, cel) in enumerate(zip(table["pictures"], table["letter_cels"])):
        allowed = range(LETTER_CEL_COUNT) if pictures else (-1,)
        require(cel in allowed, f"turtle_gate letter {letter} has the wrong cel")


def word_count(loaded, key, is_question):
    words = texts.parse(loaded["resources"]["STR"][key])["text"].split()
    if is_question:
        while words and "_" in words[-1]:
            words.pop()
        if words and words[-1] == "a":
            words.pop()
    return len(words)


def spoken_strings(table):
    pronouns = [row["pronoun"] for row in table["characters"]]
    pronoun_order = list(dict.fromkeys(pronouns))
    require(len(pronoun_order) == PRONOUN_COUNT, "camp_library does not have two pronouns")
    pronoun_indices = [pronoun_order.index(pronoun) for pronoun in pronouns]
    place_page, weather_page, animal_page, action_page = table["pages"]
    action_questions = group(action_page["question"], PLACE_COUNT)
    weather_completed = group(weather_page["completed"], OPTION_COUNT)
    return {
        "place_question": [[key] for key in place_page["question"]],
        "weather_question": [[weather_page["question"][index]] for index in pronoun_indices],
        "animal_question": [[key] for key in animal_page["question"]],
        "action_question": action_questions,
        "place": [[key] for key in place_page["completed"]],
        "weather": [[key] for index in pronoun_indices for key in weather_completed[index]],
        "animal": [[key] for key in animal_page["completed"]],
        "action": [[key] for key in action_page["completed"]],
    }


def validate_cues(table, loaded):
    for name, rows in spoken_strings(table).items():
        cues = table["cues"][name]
        require(len(cues) == len(rows), f"camp_library cue group {name} has the wrong size")
        for index, (keys, times) in enumerate(zip(rows, cues)):
            counts = {word_count(loaded, key, name.endswith("_question")) for key in keys}
            require(counts == {len(times)}, f"camp_library cue {name} {index} does not match its word count")


def require(condition, message):
    if not condition:
        raise DataTableError(message)
