from pipeline.games.rrf import entries, resources, table_readers, texts
from pipeline.games.rrf.table_readers import COMPARE_EBX, PUSH_DWORD, DataTableError

PLAYER_RECORD_SIZE = 116
SIGN_IN_NUMBERS = {
    "player_limit": (0x00423AA0, bytes.fromhex("833d18ce4300"), 1),
    "name_length_limit": (0x00423C18, bytes.fromhex("837df8"), 1),
    "visible_names": (0x004234BC, *COMPARE_EBX),
}
PLAYER_BUFFER_SIZE = (0x00423141, *PUSH_DWORD)
LETTER_COUNT = (0x004231ED, *COMPARE_EBX)
LETTER_SOUND_BASE = (0x004231D8, bytes.fromhex("8d83"), 4)
WELCOME_SOUND_VAS = (0x00423156, 0x00423166)
KEY_TABLE_VA = 0x0043CC34
KEY_BUTTON_TABLE_VA = 0x0043CD20
NAMED_KEY_COUNT = 6
BUTTONS = ("previous", "next", "erase", "new", "enter", "quit")
FIRST_BUTTON = 0x4B0

OPENING_MOVIE_VAS = {"company_logo": 0x0043CF7C, "logo": 0x0043CF95, "opener": 0x0043CFC9}
COPYRIGHT_VA = 0x0043CF06
DIALOG_LINES = ("remove_name_question", "player_list_full")


def read_tables(image, resource_index):
    return {
        "opening": {name: table_readers.read_movie(image, address) for name, address in OPENING_MOVIE_VAS.items()},
        "sign_in": read_sign_in(image),
    }


def read_ui_strings(image, resource_index):
    payload = resource_index[entries.TEXT][str(texts.DIALOG_MESSAGE_ID)]
    lines = [line for line in texts.read_lines(payload) if line]
    if len(lines) != len(DIALOG_LINES):
        raise DataTableError(f"dialog text has {len(lines)} lines, expected {len(DIALOG_LINES)}")
    return {"copyright": table_readers.read_string(image, COPYRIGHT_VA), **dict(zip(DIALOG_LINES, lines))}


def read_sign_in(image):
    numbers = table_readers.read_numbers(image, SIGN_IN_NUMBERS)
    buffer_size = table_readers.read_code_immediate(image, *PLAYER_BUFFER_SIZE)
    if numbers["player_limit"] * PLAYER_RECORD_SIZE != buffer_size:
        raise DataTableError(f"{numbers['player_limit']} players do not fill {buffer_size} bytes")
    letter_count = table_readers.read_code_immediate(image, *LETTER_COUNT)
    first_letter = table_readers.read_code_immediate(image, *LETTER_SOUND_BASE)
    return {
        **numbers,
        **read_sign_in_keys(image, letter_count),
        "letter_sounds": table_readers.key_run(first_letter, letter_count),
        "welcome_sounds": [table_readers.read_key(image, address) for address in WELCOME_SOUND_VAS],
    }


def read_sign_in_keys(image, letter_count):
    named = table_readers.read_int_table(image, KEY_TABLE_VA, NAMED_KEY_COUNT)
    regions = table_readers.read_int_table(image, KEY_BUTTON_TABLE_VA, NAMED_KEY_COUNT)
    button_keys = {}
    for key_code, region in zip(named, regions):
        button_index = region - FIRST_BUTTON
        if not 0 <= button_index < len(BUTTONS):
            raise DataTableError(f"key {key_code} presses unknown button {region}")
        button_keys.setdefault(BUTTONS[button_index], []).append(key_code)
    first_address = KEY_TABLE_VA + 4 * NAMED_KEY_COUNT
    first_keys = table_readers.read_int_table(image, first_address, letter_count)
    second_keys = table_readers.read_int_table(image, first_address + 4 * letter_count, letter_count - 1)
    letter_keys = [list(pair) for pair in zip(first_keys, second_keys)] + [first_keys[-1:]]
    return {"button_keys": button_keys, "letter_keys": letter_keys}


def resource_keys_of(tables):
    sign_in = tables["sign_in"]
    return {
        resources.MOVIE: set(tables["opening"].values()),
        entries.SOUND: {*sign_in["letter_sounds"], *sign_in["welcome_sounds"]},
    }


def validate(tables, resource_index):
    sign_in = tables["sign_in"]
    key_codes = [key for keys in (*sign_in["button_keys"].values(), *sign_in["letter_keys"]) for key in keys]
    if len(key_codes) != len(set(key_codes)):
        raise DataTableError("a sign-in key presses two buttons")
    if len(sign_in["letter_keys"]) != len(sign_in["letter_sounds"]):
        raise DataTableError(f"{len(sign_in['letter_keys'])} letters have {len(sign_in['letter_sounds'])} sounds")
