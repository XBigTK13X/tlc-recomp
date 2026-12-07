import struct

from pipeline.games.rr2 import resources as rr2_resources
from pipeline.tlc import sound
from pipeline.tlc.pe_image import PeImage

DATA_SECTION = "DATA"
WORD_MINE_PAIR_STRINGS = "WM:11000"
WORD_MINE_BLOCKED_WORD_VAS = (
    0x004439FA,
    0x004439FF,
    0x00443A04,
    0x00443A09,
    0x00443A0F,
    0x00443A14,
    0x00443A1A,
    0x00443A1F,
    0x00443A24,
)
WORD_MINE_FAMILY_LEVELS = {
    1: {"resource": "WM:11002", "word_group_sizes_va": 0x00442A5A, "fragment_group_sizes_va": 0x00442A7A, "group_count": 16},
    2: {"resource": "WM:11003", "word_group_sizes_va": 0x00442A9A, "fragment_group_sizes_va": 0x00442AB0, "group_count": 11},
}
WORD_MINE_PATTERN_RESOURCE = "WM:11004"
WORD_MINE_SOUND_CONTAINERS = {1: "WMSOUND1", 2: "WMSOUND2", 3: "WMSOUND2"}
VOWEL_POND_LEVEL_RESOURCES = ("VP:9000", "VP:9001", "VP:9002", "VP:9003")
VOWEL_POND_DEMO_RESOURCE = "VP:9100"
VOWEL_POND_SOUND_CONTAINER = "VPSOUND"
MATCH_WORDS_RESOURCE = "MATCH:6128"
MATCH_WINDOW_COUNTS_VA = 0x00441A80
MATCH_WINDOW_STARTS_VA = 0x00441AA8
MATCH_STRIDES_VA = 0x00441AD0
MATCH_SOUND_BASES_VA = 0x00441AD8
MATCH_LEVEL_COUNT = 4
MATCH_STEP_COUNT = 5
MATCH_SOUND_CONTAINER = "MATCHSND"
DANCE_NAME_RESOURCES = {"levels_0_1": "DANCE:212", "levels_2_3": "DANCE:213"}
DANCE_SUFFIX_DIGITS = "012"
TITLE_COPYRIGHT_TEXT_KEYS = ["FONT:50", "FONT:51"]


class DataTableError(ValueError):
    pass


def extract(exe_path, loaded_resources):
    return build_tables(PeImage.read(exe_path), loaded_resources)


def build_tables(image, loaded_resources):
    return {
        "word_mine_compound_pairs": read_compound_pairs(loaded_resources),
        "word_mine_blocked_words": read_blocked_words(image),
        "word_mine_family_words": read_family_words(image, loaded_resources),
        "word_mine_family_fragments": read_family_fragments(image, loaded_resources),
        "word_mine_patterns": word_records(rr2_resources.parse_wmgw(blob_of(loaded_resources, "WMGW", WORD_MINE_PATTERN_RESOURCE))),
        "word_mine_legal_words": read_legal_words(loaded_resources),
        "vowel_pond_word_groups": read_vowel_pond_groups(loaded_resources),
        "vowel_pond_demo_words": read_vowel_pond_demo_words(loaded_resources),
        "match_words": rr2_resources.parse_sstr(blob_of(loaded_resources, "SSTR", MATCH_WORDS_RESOURCE)),
        "match_levels": read_match_levels(image),
        "dance_names": read_dance_names(loaded_resources),
        "title_copyright_lines": read_title_copyright_lines(loaded_resources),
    }


def read_title_copyright_lines(loaded_resources):
    return [sound.decode_text(blob_of(loaded_resources, "TEXT", key)).strip() for key in TITLE_COPYRIGHT_TEXT_KEYS]


def blob_of(loaded_resources, type_name, key):
    blobs = loaded_resources.get(type_name, {})
    if key not in blobs:
        raise DataTableError(f"{type_name} {key} missing from the retail resources")
    return blobs[key]


def data_address(image, virtual_address):
    if image.section_of(virtual_address) != DATA_SECTION:
        raise DataTableError(f"address 0x{virtual_address:08X} is outside the {DATA_SECTION} section")
    return virtual_address


def read_i16_array(image, virtual_address, count):
    raw = image.read_bytes(data_address(image, virtual_address), count * 2)
    return list(struct.unpack(f"<{count}h", raw))


def word_records(records):
    return [{"sound_id": sound_id, "word": word} for sound_id, word in records]


def read_compound_pairs(loaded_resources):
    strings = rr2_resources.parse_strn(blob_of(loaded_resources, "STRN", WORD_MINE_PAIR_STRINGS))
    if len(strings) % 2:
        raise DataTableError(f"compound strings count {len(strings)} is odd")
    return [[strings[index], strings[index + 1]] for index in range(0, len(strings), 2)]


def read_blocked_words(image):
    words = []
    for virtual_address in WORD_MINE_BLOCKED_WORD_VAS:
        text = image.read_c_string(data_address(image, virtual_address)).decode("ascii")
        if not text or not text.isalpha() or not text.islower():
            raise DataTableError(f"blocked word at 0x{virtual_address:08X} is not a lowercase word")
        words.append(text)
    return words


def split_by_sizes(items, sizes, label):
    if any(size <= 0 for size in sizes):
        raise DataTableError(f"{label}: group sizes must be positive")
    if sum(sizes) != len(items):
        raise DataTableError(f"{label}: group sizes sum to {sum(sizes)}, resource has {len(items)} records")
    groups = []
    offset = 0
    for size in sizes:
        groups.append(items[offset:offset + size])
        offset += size
    return groups


def read_family_words(image, loaded_resources):
    levels = {}
    for level, layout in WORD_MINE_FAMILY_LEVELS.items():
        records = rr2_resources.parse_wmgw(blob_of(loaded_resources, "WMGW", layout["resource"]))
        sizes = read_i16_array(image, layout["word_group_sizes_va"], layout["group_count"])
        levels[f"level_{level}"] = split_by_sizes(word_records(records), sizes, f"family words level {level}")
    return levels


def read_family_fragments(image, loaded_resources):
    levels = {}
    for level, layout in WORD_MINE_FAMILY_LEVELS.items():
        fragments = rr2_resources.parse_wmbw(blob_of(loaded_resources, "WMBW", layout["resource"]))
        sizes = read_i16_array(image, layout["fragment_group_sizes_va"], layout["group_count"])
        levels[f"level_{level}"] = split_by_sizes(fragments, sizes, f"family fragments level {level}")
    return levels


def read_legal_words(loaded_resources):
    groups = rr2_resources.parse_wmlf(blob_of(loaded_resources, "WMLF", WORD_MINE_PATTERN_RESOURCE))
    patterns = rr2_resources.parse_wmgw(blob_of(loaded_resources, "WMGW", WORD_MINE_PATTERN_RESOURCE))
    if len(groups) != len(patterns):
        raise DataTableError(f"{len(groups)} legal word groups for {len(patterns)} patterns")
    return groups


def read_vowel_pond_groups(loaded_resources):
    levels = {}
    for level, key in enumerate(VOWEL_POND_LEVEL_RESOURCES):
        groups = rr2_resources.split_groups(rr2_resources.parse_wmgw(blob_of(loaded_resources, "WMGW", key)))
        if not groups or not all(groups):
            raise DataTableError(f"vowel pond level {level} has an empty word group")
        levels[f"level_{level}"] = [word_records(group) for group in groups]
    return levels


def read_vowel_pond_demo_words(loaded_resources):
    records = rr2_resources.parse_wmgw(blob_of(loaded_resources, "WMGW", VOWEL_POND_DEMO_RESOURCE))
    if any(sound_id == rr2_resources.GROUP_END_SOUND_ID for sound_id, _ in records):
        raise DataTableError("vowel pond demo words contain a group terminator")
    return word_records(records)


def read_match_levels(image):
    counts = read_i16_array(image, MATCH_WINDOW_COUNTS_VA, MATCH_LEVEL_COUNT * MATCH_STEP_COUNT)
    starts = read_i16_array(image, MATCH_WINDOW_STARTS_VA, MATCH_LEVEL_COUNT * MATCH_STEP_COUNT)
    strides = read_i16_array(image, MATCH_STRIDES_VA, MATCH_LEVEL_COUNT)
    sound_bases = read_i16_array(image, MATCH_SOUND_BASES_VA, MATCH_LEVEL_COUNT)
    levels = []
    for level in range(MATCH_LEVEL_COUNT):
        first = level * MATCH_STEP_COUNT
        steps = [
            {"start": starts[first + step], "count": counts[first + step]}
            for step in range(MATCH_STEP_COUNT)
        ]
        if strides[level] <= 0 or any(step["start"] < 0 or step["count"] <= 0 for step in steps):
            raise DataTableError(f"match level {level} has a non-positive window")
        levels.append({"stride": strides[level], "sound_base": sound_bases[level], "steps": steps})
    return levels


def match_level_span(level):
    first = min(step["start"] for step in level["steps"])
    end = max(step["start"] + step["count"] * level["stride"] for step in level["steps"])
    return first, end


def read_dance_names(loaded_resources):
    lists = {}
    for label, key in DANCE_NAME_RESOURCES.items():
        entries = []
        for text in rr2_resources.parse_sstr(blob_of(loaded_resources, "SSTR", key)):
            if len(text) < 2 or text[-1] not in DANCE_SUFFIX_DIGITS or not text[:-1].isalpha():
                raise DataTableError(f"dance name in {key} does not end in a digit 0..2")
            entries.append({"name": text[:-1], "suffix": int(text[-1])})
        lists[label] = entries
    return lists


def validate_word_records(records, container, sound_keys, label):
    for record in records:
        sound_key = f"{container}:{record['sound_id']}"
        if sound_key not in sound_keys:
            raise DataTableError(f"{label}: sound {sound_key} missing from pack")


def validate_against_resources(tables, sound_keys):
    for level_name, groups in tables["word_mine_family_words"].items():
        level = int(level_name.split("_")[1])
        for group in groups:
            validate_word_records(group, WORD_MINE_SOUND_CONTAINERS[level], sound_keys, f"word mine {level_name}")
    validate_word_records(tables["word_mine_patterns"], WORD_MINE_SOUND_CONTAINERS[3], sound_keys, "word mine patterns")
    for level_name, groups in tables["vowel_pond_word_groups"].items():
        for group in groups:
            validate_word_records(group, VOWEL_POND_SOUND_CONTAINER, sound_keys, f"vowel pond {level_name}")
    validate_word_records(tables["vowel_pond_demo_words"], VOWEL_POND_SOUND_CONTAINER, sound_keys, "vowel pond demo")
    words = tables["match_words"]
    for level_index, level in enumerate(tables["match_levels"]):
        first, end = match_level_span(level)
        if end > len(words):
            raise DataTableError(f"match level {level_index} windows run past {len(words)} words")
        for index in range(first, end):
            if not words[index]:
                continue
            sound_key = f"{MATCH_SOUND_CONTAINER}:{level['sound_base'] + index - first}"
            if sound_key not in sound_keys:
                raise DataTableError(f"match level {level_index}: sound {sound_key} missing from pack")
