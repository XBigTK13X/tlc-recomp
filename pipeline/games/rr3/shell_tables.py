from pipeline.games.rr3 import shell_resources, table_readers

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
    "new_player_title": 0x00452458,
    "new_player_body": 0x00452469,
    "return_to_menu_title": 0x004524F9,
    "return_to_menu_body": 0x0045250D,
    "leave_press_title": 0x004525A2,
    "leave_press_body": 0x004525BD,
    "sound_title": 0x0045267A,
    "sound_body": 0x0045268A,
    "voice_title": 0x004526B6,
    "voice_body": 0x004526C3,
    "press_not_ready_intro": 0x00451281,
    "press_not_ready_scoop": 0x004512CC,
    "press_not_ready_clue_hounds": 0x004512DF,
    "press_not_ready_sneak_peek": 0x004512EC,
    "press_not_ready_ed_words": 0x004512F8,
    "press_byline": 0x004528D4,
    "press_export_format": 0x004529FF,
}

RAW_STRING_VAS = {
    "press_copyright": 0x004528DA,
    "press_date_format": 0x00452903,
}

POINTED_STRING_VAS = {
    "press_weekday": (0x00452734, 7),
    "press_month": (0x00452750, 12),
}


def read_tables(image, resources):
    topics = shell_resources.read_help_topics(image)
    return {"help_topics": topics} if topics else {}


def read_ui_strings(image):
    strings = {name: table_readers.read_ui_string(image, address) for name, address in UI_STRING_VAS.items()}
    strings.update({name: table_readers.read_raw_string(image, address) for name, address in RAW_STRING_VAS.items()})
    for prefix, (address, count) in POINTED_STRING_VAS.items():
        for index, text in enumerate(table_readers.read_pointed_strings(image, address, count)):
            strings[f"{prefix}_{index}"] = text
    strings.update(shell_resources.read_dialog_strings(image))
    return strings


def string_key_count():
    return len(UI_STRING_VAS) + len(RAW_STRING_VAS) + sum(count for _, count in POINTED_STRING_VAS.values())


def sound_keys_of(tables):
    return []
