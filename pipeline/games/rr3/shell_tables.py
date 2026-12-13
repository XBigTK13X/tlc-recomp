from pipeline.games.rr3 import table_readers

UI_STRING_VAS = {
    "opening_continue": 0x00452369,
    "quit_prompt": 0x0045232D,
    "sign_in_cancel": 0x004531B0,
    "sign_in_new": 0x004531B7,
    "sign_in_start": 0x004531BB,
    "sign_in_duplicate": 0x004530C1,
    "sign_in_full": 0x00453064,
    "sign_in_remove_title": 0x004531C1,
    "sign_in_remove_body": 0x00453105,
    "save_and_exit_title": 0x004523C4,
    "save_and_exit_body": 0x004523D2,
}


def read_tables(image, resources):
    return {}


def read_ui_strings(image):
    return {name: table_readers.read_ui_string(image, address) for name, address in UI_STRING_VAS.items()}


def sound_keys_of(tables):
    return []
