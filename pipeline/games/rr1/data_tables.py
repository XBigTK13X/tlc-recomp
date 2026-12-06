import struct
import string

from pipeline.tlc.pe_image import PeImage

WORD_LIST_POINTER_VAS = (0x004421C0, 0x004427A0)
SLOT_MASK_POINTER_TABLE_VA = 0x004418D8
SLOT_MASK_POINTER_COUNT = 4
SORTER_MASK_PUSH_VAS = (0x00424AEE, 0x00424AFC, 0x00424B0D)
PUSH_IMMEDIATE_OPCODE = 0x68
WORD_PICTURE_TABLE_VA = 0x0044164C
SORT_TUTORIAL_PATTERN_VA = 0x0044244D
SORT_TUTORIAL_WORD_VAS = (0x00442451, 0x00442455, 0x00442459)
SORT_TUTORIAL_BLANK = "_"
TRAIN_TUTORIAL_VA = 0x00442A63
TRAIN_TUTORIAL_RECORD_SIZE = 4
TRAIN_TUTORIAL_STAGE_COUNT = 3
TRAIN_TUTORIAL_CHOICE_COUNT = 3
TRAIN_TUTORIAL_CAR_COUNT = 4
TRAIN_TUTORIAL_BLANK = "   "
WORD_PICTURE_GROUP_COUNT = 9
WORD_PICTURE_RECORD_FORMAT = "<h4shHhII"
WORD_PICTURE_RECORD_SIZE = struct.calcsize(WORD_PICTURE_RECORD_FORMAT)
MASK_LENGTH = 26
SLOT_MASK_ALPHABET = set(string.ascii_lowercase + "_-")
SORTER_MASK_ALPHABET = set("01")
PICTURE_ID_RANGE = (7000, 7089)
DATA_SECTION = "DATA"


class DataTableError(ValueError):
    pass


def extract(exe_path):
    return extract_from_image(PeImage.read(exe_path))


def extract_from_image(image):
    return {
        "words": read_words(image),
        "slot_masks": read_slot_masks(image),
        "sorter_masks": read_sorter_masks(image),
        "word_picture_groups": read_word_picture_groups(image),
        "sort_tutorial": read_sort_tutorial(image),
        "train_tutorial": read_train_tutorial(image),
    }


def _data_pointer(image, virtual_address):
    if image.section_of(virtual_address) != DATA_SECTION:
        raise DataTableError(f"pointer 0x{virtual_address:08X} is outside the {DATA_SECTION} section")
    return virtual_address


def read_words(image):
    copies = []
    for pointer_va in WORD_LIST_POINTER_VAS:
        list_va = _data_pointer(image, image.read_u32(pointer_va))
        run = image.read_c_string(list_va).decode("ascii")
        if not run or len(run) % 3 or not all(character in string.ascii_lowercase for character in run):
            raise DataTableError(f"word list at 0x{list_va:08X} is not a run of three-letter lowercase words")
        copies.append([run[ii : ii + 3] for ii in range(0, len(run), 3)])
    if any(copy != copies[0] for copy in copies):
        raise DataTableError("word list copies differ")
    return copies[0]


def _read_mask(image, mask_va, alphabet):
    mask = image.read_c_string(_data_pointer(image, mask_va)).decode("ascii")
    if len(mask) != MASK_LENGTH or not set(mask) <= alphabet:
        raise DataTableError(f"mask at 0x{mask_va:08X} is malformed")
    return mask


def read_slot_masks(image):
    pointers = image.read_u32_array(SLOT_MASK_POINTER_TABLE_VA, SLOT_MASK_POINTER_COUNT)
    if pointers[0] != pointers[1]:
        raise DataTableError("slot mask table entry 0 no longer aliases level 1")
    return [_read_mask(image, pointer, SLOT_MASK_ALPHABET) for pointer in pointers[1:]]


def read_sorter_masks(image):
    masks = []
    for push_va in SORTER_MASK_PUSH_VAS:
        if image.read_u8(push_va) != PUSH_IMMEDIATE_OPCODE:
            raise DataTableError(f"expected a push immediate at 0x{push_va:08X}")
        masks.append(_read_mask(image, image.read_u32(push_va + 1), SORTER_MASK_ALPHABET))
    return masks


def read_sort_tutorial(image):
    pattern = image.read_c_string(_data_pointer(image, SORT_TUTORIAL_PATTERN_VA)).decode("ascii")
    letters = [character for character in pattern if character != SORT_TUTORIAL_BLANK]
    if len(pattern) != 3 or len(letters) != 1 or letters[0] not in string.ascii_lowercase:
        raise DataTableError(f"sort tutorial pattern at 0x{SORT_TUTORIAL_PATTERN_VA:08X} is malformed")
    words = []
    for word_va in SORT_TUTORIAL_WORD_VAS:
        word = image.read_c_string(_data_pointer(image, word_va)).decode("ascii")
        if len(word) != 3 or not all(character in string.ascii_lowercase for character in word):
            raise DataTableError(f"sort tutorial word at 0x{word_va:08X} is malformed")
        words.append(word)
    return {"pattern": pattern, "words": words}


def _is_word(text):
    return len(text) == 3 and all(character in string.ascii_lowercase for character in text)


def read_train_tutorial(image):
    stage_size = TRAIN_TUTORIAL_CHOICE_COUNT + TRAIN_TUTORIAL_CAR_COUNT
    record_count = TRAIN_TUTORIAL_STAGE_COUNT * stage_size
    data = image.read_bytes(_data_pointer(image, TRAIN_TUTORIAL_VA), record_count * TRAIN_TUTORIAL_RECORD_SIZE)
    records = []
    for ii in range(record_count):
        record = data[ii * TRAIN_TUTORIAL_RECORD_SIZE : (ii + 1) * TRAIN_TUTORIAL_RECORD_SIZE]
        if record[-1] != 0:
            raise DataTableError(f"train tutorial record {ii} is not NUL terminated")
        records.append(record[:-1].decode("ascii"))
    stages = []
    for stage_index in range(TRAIN_TUTORIAL_STAGE_COUNT):
        stage_records = records[stage_index * stage_size : (stage_index + 1) * stage_size]
        choices = stage_records[:TRAIN_TUTORIAL_CHOICE_COUNT]
        cars = stage_records[TRAIN_TUTORIAL_CHOICE_COUNT:]
        if not all(_is_word(choice) for choice in choices) or not _is_word(cars[0]):
            raise DataTableError(f"train tutorial stage {stage_index + 1} words are malformed")
        if not all(_is_word(car) or car == TRAIN_TUTORIAL_BLANK for car in cars[1:]):
            raise DataTableError(f"train tutorial stage {stage_index + 1} cars are malformed")
        stages.append({"choices": choices, "cars": ["" if car == TRAIN_TUTORIAL_BLANK else car for car in cars]})
    if stages[-1]["cars"][1] == "":
        raise DataTableError("train tutorial stage 3 has no loaded car")
    return stages


def read_word_picture_groups(image):
    group_pointers = image.read_u32_array(WORD_PICTURE_TABLE_VA, WORD_PICTURE_GROUP_COUNT)
    boundaries = group_pointers + [WORD_PICTURE_TABLE_VA]
    groups = []
    for group_index in range(WORD_PICTURE_GROUP_COUNT):
        start_va = _data_pointer(image, boundaries[group_index])
        end_va = boundaries[group_index + 1]
        if end_va < start_va:
            raise DataTableError(f"word-picture group {group_index} is not contiguous")
        record_count, slack = divmod(end_va - start_va, WORD_PICTURE_RECORD_SIZE)
        if slack and (group_index != WORD_PICTURE_GROUP_COUNT - 1 or any(image.read_bytes(end_va - slack, slack))):
            raise DataTableError(f"word-picture group {group_index} has {slack} unexpected trailing bytes")
        records = []
        for record_index in range(record_count):
            record_va = start_va + record_index * WORD_PICTURE_RECORD_SIZE
            _used, word_bytes, picture_id, sound_count, base_sound_id, _first_handle, _second_handle = struct.unpack(
                WORD_PICTURE_RECORD_FORMAT, image.read_bytes(record_va, WORD_PICTURE_RECORD_SIZE)
            )
            word = word_bytes.split(b"\x00", 1)[0].decode("ascii")
            if len(word) != 3 or not word.islower():
                raise DataTableError(f"word-picture record at 0x{record_va:08X} has a bad word")
            if not PICTURE_ID_RANGE[0] <= picture_id <= PICTURE_ID_RANGE[1]:
                raise DataTableError(f"picture id {picture_id} out of range")
            records.append(
                {
                    "word": word,
                    "picture_id": picture_id,
                    "sound_effect_count": sound_count,
                    "base_sound_effect_id": base_sound_id,
                }
            )
        groups.append(records)
    return groups


def validate_against_resources(tables, sheet_keys, sound_keys):
    for group in tables["word_picture_groups"]:
        for record in group:
            picture_key = f"RR1_256:{record['picture_id']}"
            if picture_key not in sheet_keys:
                raise DataTableError(f"picture {picture_key} missing from pack")
            for offset in range(max(1, record["sound_effect_count"])):
                sound_key = f"RR1_SND:{record['base_sound_effect_id'] + offset}"
                if sound_key not in sound_keys:
                    raise DataTableError(f"sound {sound_key} missing from pack")
