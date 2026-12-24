from pipeline.games.rrs import extract
from pipeline.games.rrs.research import retail_layout

ACTIVITY = "Activity"
SKILLWAY = "SkillWay"


class Variant:
    def __init__(self, label, files, compositions=(), music=()):
        self.label = label
        self.files = files
        self.compositions = compositions
        self.music = music


def _read_signed_word(image, address):
    return int.from_bytes(image.read_bytes(address, 2), "little", signed=True)


def _activity_variants(image):
    variants = []
    for row in range(retail_layout.ACTIVITY_ROOM_COUNT):
        address = retail_layout.ACTIVITY_ROOM_TABLE_VA + row * retail_layout.ACTIVITY_ROOM_STRIDE
        files = [
            image.read_c_string(image.read_u32(address + offset), 16).decode("ascii")
            for offset in retail_layout.ACTIVITY_ROOM_FILE_OFFSETS
        ]
        composition = _read_signed_word(image, address + retail_layout.ACTIVITY_ROOM_COMPOSITION_OFFSET)
        count = 2 if row >= retail_layout.ACTIVITY_ROOM_SECOND_COMPOSITION_FROM else 1
        music = _read_signed_word(image, address + retail_layout.ACTIVITY_ROOM_MUSIC_OFFSET)
        names = retail_layout.STARTUP_FILES + tuple(extract.container_name(name) for name in files)
        variants.append(Variant(f"row {row}", names, tuple(composition + index for index in range(count)), (music,)))
    return variants


def _skillway_variants(image):
    variants = []
    for row in range(retail_layout.SKILLWAY_ROOM_COUNT):
        address = retail_layout.SKILLWAY_ROOM_TABLE_VA + row * retail_layout.SKILLWAY_ROOM_STRIDE
        room = _read_signed_word(image, address)
        composition = _read_signed_word(image, address + retail_layout.SKILLWAY_ROOM_COMPOSITION_OFFSET)
        music = _read_signed_word(image, address + retail_layout.SKILLWAY_ROOM_MUSIC_OFFSET)
        names = retail_layout.STARTUP_FILES + retail_layout.SCREEN_FILES[SKILLWAY] + (f"SW{room + 1:02d}",)
        variants.append(Variant(f"row {row}", names, (composition,), (music,)))
    return variants


def variants_for(image, unit_name):
    if unit_name == ACTIVITY:
        return _activity_variants(image)
    if unit_name == SKILLWAY:
        return _skillway_variants(image)
    return [Variant("", retail_layout.STARTUP_FILES + retail_layout.SCREEN_FILES.get(unit_name, ()))]


def find_key(entries, variant, type_name, number):
    for file_name in variant.files:
        key = f"{file_name}:{number}"
        if key in entries.get(type_name, {}):
            return key
    return None


def find_keys(entries, variants, type_name, number):
    found = (find_key(entries, variant, type_name, number) for variant in variants)
    return list(dict.fromkeys(key for key in found if key is not None))
