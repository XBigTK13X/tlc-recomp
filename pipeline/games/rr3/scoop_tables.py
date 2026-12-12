from pipeline.games.rr3 import sounds, table_readers, texts
from pipeline.games.rr3.table_readers import SENTENCE_PART_KEYS, DataTableError

LEVEL_COUNT = 4
PART_COUNT = 6
DESK_COUNT = 4
TEXT_CONTAINER = "RR300"
FIRST_PHRASE_LIST_ID = 36
PART_COUNTS_VA = 0x004504D8
VOICE_BANKS_VA = 0x0045013C
STORY_FIRST_IDS_VA = 0x00450410
STORY_COUNTS_VA = 0x00450420
PART_LABELS_VA = 0x00453A44
FEEDBACK_VOICE_CONTAINER = "SCOOPWHO"
FEEDBACK_VOICE_VAS = {"not_in_part": 0x00450204, "belongs_to_part": 0x004501D4, "names_part": 0x0045019C}
CLAUSE_VAS = {"is_not": 0x004501EC, "is": 0x004501BC}
TEMPLATE_VAS = {
    "scoop_feedback_not_in_part": 0x00450663,
    "scoop_feedback_belongs_to_part": 0x00450679,
    "scoop_feedback_names_part": 0x00450692,
}


def level_sound_container(level):
    return f"LEVEL{level + 1}"


def read_voice_bank(resources, key):
    wave_directory = {("WAVX", int(wave_key.split(":")[1])) for wave_key in resources.get("WAVX", {})}
    return sounds.parse_bank(table_readers.blob_of(resources, "SNDB", key), wave_directory)


def read_part(resources, level, part, bank_id):
    phrase_key = f"{TEXT_CONTAINER}:{level * PART_COUNT + part + FIRST_PHRASE_LIST_ID}"
    phrases = texts.parse_phrases(table_readers.blob_of(resources, "FFFF", phrase_key))
    sound_ids = read_voice_bank(resources, f"{level_sound_container(level)}:{bank_id}")
    if not phrases or len(sound_ids) < len(phrases):
        raise DataTableError(f"{phrase_key} has {len(phrases)} phrases and bank {bank_id} has {len(sound_ids)} sounds")
    return {
        "part": SENTENCE_PART_KEYS[part],
        "phrases": [{"text": text, "sound_id": sound_id} for text, sound_id in zip(phrases, sound_ids)],
    }


def read_levels(image, resources):
    part_counts = table_readers.read_u32_table(image, PART_COUNTS_VA, LEVEL_COUNT)
    bank_ids = table_readers.read_u32_table(image, VOICE_BANKS_VA, LEVEL_COUNT * PART_COUNT)
    levels = []
    for level, part_count in enumerate(part_counts):
        if not DESK_COUNT <= part_count <= PART_COUNT:
            raise DataTableError(f"level {level} has {part_count} sentence parts")
        parts = [read_part(resources, level, part, bank_ids[level * PART_COUNT + part]) for part in range(part_count)]
        levels.append({"sound_container": level_sound_container(level), "parts": parts})
    return levels


def read_story(resources, text_id):
    parsed = texts.parse_text(table_readers.blob_of(resources, "TTTT", f"{TEXT_CONTAINER}:{text_id}"))
    if parsed["shape"] != "prose":
        raise DataTableError(f"story text {text_id} is not prose")
    return {"text_id": text_id, "text": parsed["text"]}


def read_stories(image, resources):
    first_ids = table_readers.read_u32_table(image, STORY_FIRST_IDS_VA, LEVEL_COUNT)
    counts = table_readers.read_u32_table(image, STORY_COUNTS_VA, LEVEL_COUNT)
    return [[read_story(resources, first_id + offset) for offset in range(count)] for first_id, count in zip(first_ids, counts)]


def read_feedback_voices(image):
    return {name: table_readers.read_u32_table(image, address, PART_COUNT) for name, address in FEEDBACK_VOICE_VAS.items()}


def read_tables(image, resources):
    return {
        "scoop_levels": read_levels(image, resources),
        "scoop_stories": read_stories(image, resources),
        "scoop_feedback_voices": read_feedback_voices(image),
    }


def read_ui_strings(image):
    labels = table_readers.read_pointed_strings(image, PART_LABELS_VA, len(SENTENCE_PART_KEYS))
    strings = {f"sentence_part_{part}": label for part, label in zip(SENTENCE_PART_KEYS, labels)}
    for kind, address in CLAUSE_VAS.items():
        clauses = table_readers.read_pointed_strings(image, address, PART_COUNT)
        strings.update({f"scoop_clause_{kind}_{part}": clause for part, clause in zip(SENTENCE_PART_KEYS, clauses)})
    strings.update({name: table_readers.read_ui_string(image, address) for name, address in TEMPLATE_VAS.items()})
    return strings


def sound_keys_of(tables):
    keys = []
    for level in tables["scoop_levels"]:
        for part in level["parts"]:
            keys.extend(f"{level['sound_container']}:{phrase['sound_id']}" for phrase in part["phrases"])
    for sound_ids in tables["scoop_feedback_voices"].values():
        keys.extend(f"{FEEDBACK_VOICE_CONTAINER}:{sound_id}" for sound_id in sound_ids)
    return keys
