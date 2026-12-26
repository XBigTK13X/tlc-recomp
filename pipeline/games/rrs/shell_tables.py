from pipeline.games.rrs.table_readers import (
    COMPARE_AX,
    MOVE_DI,
    MOVE_SI,
    PUSH_BYTE,
    PUSH_DWORD,
    DataTableError,
    movie_key,
    read_code_immediate,
    read_dialogs,
    read_numbers,
    read_string,
    read_pointers,
    read_table,
    read_until_zero,
    resource_key,
    sound_keys,
)

SIGN_IN_FILES = ("SIGNIN",)
SIGN_IN_NUMBERS = {
    "player_limit": (0x0043D98C, bytes.fromhex("66837df8"), 1),
    "name_length_limit": (0x0043EBEF, bytes.fromhex("6683bbb8000000"), 1),
    "total_points_limit": (0x004360E8, bytes.fromhex("3d"), 4),
    "activity_points_limit": (0x004360AC, bytes.fromhex("3d"), 4),
}
SIGN_IN_MUSIC = (0x0043C231, *PUSH_DWORD)
SIGN_IN_COMPOSITION = (0x0043DD6C, *PUSH_DWORD)
SIGN_IN_EMPTY_LIST_SOUND = (0x0043BFCD, *MOVE_SI)
SIGN_IN_NEW_PLAYER_SOUND = (0x0043C3DA, *PUSH_DWORD)
SIGN_IN_WELCOME_COUNT = (0x0043C44D, *PUSH_BYTE)
SIGN_IN_WELCOME_VA = 0x00486578
REMOVE_NAME_DIALOG = (0x0043ED94, *PUSH_DWORD)
LIST_FULL_DIALOG = (0x0043D998, *PUSH_DWORD)
BUTTON_OK = 1
BUTTON_NO = 1001
BUTTON_YES = 1002

PLAY_ORDER_VA = 0x00484B6C
PLAY_ORDER_LIMIT = 100
PLAY_ORDER_SKIP = -3
PLAY_ORDER_SCREENS = {
    3: "closing",
    6: "world",
    7: "runway_entrance",
    9: "skillway_entrance",
    11: "activity_room",
    16: "mirror",
    18: "song",
}

MOVIE_NAME_TABLE_VA = 0x0048031C
MOVIE_COUNTER_VA = 0x00480318
MOVIE_COUNT = 6
CLOSING_MOVIE = (0x00419C00, bytes.fromhex("c74328"), 4)
CLOSING_AFTER_VIEW = (0x00419BFA, *COMPARE_AX)

TRANSITION_FILES = ("DUNSPCH",)
TRANSITIONS = {
    "world_first_visit": ((0x0042A26E, *MOVE_DI), (0x0042A272, *MOVE_SI)),
    "world": ((0x0042A28E, *MOVE_DI), (0x0042A259, *MOVE_SI)),
    "runway_entrance": ((0x0042A23F, *MOVE_DI), (0x0042A243, *MOVE_SI)),
    "skillway_entrance": ((0x0042A24C, *MOVE_DI), (0x0042A250, *MOVE_SI)),
    "mirror": ((0x0042A297, *MOVE_DI), (0x0042A29B, *MOVE_SI)),
    "science_room": ((0x0042A303, *MOVE_DI), (0x0042A307, *MOVE_SI)),
    "journal_room": ((0x0042A2E9, *MOVE_DI), (0x0042A2ED, *MOVE_SI)),
    "email_room": ((0x0042A2CC, *MOVE_DI), (0x0042A2D0, *MOVE_SI)),
}
TRANSITION_FIRST_VISIT_SEQUENCE = (0x0042A27C, *PUSH_DWORD)
TRANSITION_OTHER_PICTURE = (0x0042A2A4, *MOVE_SI)
TRANSITION_PROGRESS_COUNT = (0x0042A30F, *PUSH_BYTE)
TRANSITION_PROGRESS_VA = 0x00482ECC
TRANSITION_SECOND_SONG_SOUND = (0x0042A348, *MOVE_DI)
TRANSITION_FIRST_SONG_OFFSET = (0x0042A35D, bytes.fromhex("83c7"), 1)


def read_tables(image, loaded):
    return {
        "sign_in": read_sign_in(image, loaded),
        "play_order": read_play_order(image),
        "movies": read_movies(image, loaded),
        "transitions": read_transitions(image, loaded),
    }


def read_sign_in(image, loaded):
    def sound(site):
        return resource_key(loaded, SIGN_IN_FILES, "WAVE", read_code_immediate(image, *site))

    empty_list_number = read_code_immediate(image, *SIGN_IN_EMPTY_LIST_SOUND)
    welcome = read_table(image, SIGN_IN_WELCOME_VA, read_code_immediate(image, *SIGN_IN_WELCOME_COUNT))
    return {
        **read_numbers(image, SIGN_IN_NUMBERS),
        "composition": resource_key(loaded, SIGN_IN_FILES, "COMB", read_code_immediate(image, *SIGN_IN_COMPOSITION)),
        "music": sound(SIGN_IN_MUSIC),
        "empty_list": {"sound": sound(SIGN_IN_EMPTY_LIST_SOUND)},
        "returning_list": {"sound": resource_key(loaded, SIGN_IN_FILES, "WAVE", empty_list_number + 1)},
        "new_player": {"sound": sound(SIGN_IN_NEW_PLAYER_SOUND)},
        "welcome_back": {"sounds": sound_keys(loaded, SIGN_IN_FILES, welcome)},
    }


def read_play_order(image):
    steps = []
    for state in read_until_zero(image, PLAY_ORDER_VA, PLAY_ORDER_LIMIT, "i"):
        if state == PLAY_ORDER_SKIP:
            steps.append({"skip": -PLAY_ORDER_SKIP})
        elif state in PLAY_ORDER_SCREENS:
            steps.append({"screen": PLAY_ORDER_SCREENS[state]})
        else:
            raise DataTableError(f"the play order holds state {state}")
    return steps


def read_movies(image, loaded):
    names = [read_string(image, address) for address in read_pointers(image, MOVIE_NAME_TABLE_VA, MOVIE_COUNT)]
    keys = [movie_key(loaded, name) for name in names]
    first_opener = read_table(image, MOVIE_COUNTER_VA, 1)[0]
    closing = read_code_immediate(image, *CLOSING_MOVIE)
    if not 0 < first_opener < closing < len(keys):
        raise DataTableError(f"the openers start at {first_opener} and the closing movie is {closing}")
    return {
        "songs": [{"movie": key} for key in keys[:first_opener]],
        "openers": [{"movie": key} for key in keys[first_opener:closing]],
        "closing": {"movie": keys[closing]},
        "closing_after_world_view": read_code_immediate(image, *CLOSING_AFTER_VIEW),
    }


def read_transitions(image, loaded):
    def sound(number):
        return resource_key(loaded, TRANSITION_FILES, "WAVE", number)

    def picture(site):
        return resource_key(loaded, TRANSITION_FILES, "ASEQ", read_code_immediate(image, *site))

    transitions = {
        name: {"sound": sound(read_code_immediate(image, *sound_site)), "picture": picture(picture_site)}
        for name, (sound_site, picture_site) in TRANSITIONS.items()
    }
    transitions["world_first_visit"]["sequence"] = picture(TRANSITION_FIRST_VISIT_SEQUENCE)
    transitions["other"] = {"picture": picture(TRANSITION_OTHER_PICTURE)}
    progress = read_table(image, TRANSITION_PROGRESS_VA, read_code_immediate(image, *TRANSITION_PROGRESS_COUNT))
    transitions["progress"] = {"sounds": sound_keys(loaded, TRANSITION_FILES, progress)}
    second_song = read_code_immediate(image, *TRANSITION_SECOND_SONG_SOUND)
    first_song = second_song + read_code_immediate(image, *TRANSITION_FIRST_SONG_OFFSET)
    transitions["songs"] = [{"sound": sound(first_song)}, {"sound": sound(second_song)}]
    return transitions


def read_ui_strings(image, loaded):
    dialogs = read_dialogs(image)
    remove_name = _dialog(dialogs, read_code_immediate(image, *REMOVE_NAME_DIALOG), (BUTTON_NO, BUTTON_YES))
    list_full = _dialog(dialogs, read_code_immediate(image, *LIST_FULL_DIALOG), (BUTTON_OK,))
    return {
        "remove_name_title": remove_name["title"],
        "remove_name_question": remove_name["body"],
        "remove_name_no": remove_name["buttons"][BUTTON_NO],
        "remove_name_yes": remove_name["buttons"][BUTTON_YES],
        "list_full_title": list_full["title"],
        "list_full_message": list_full["body"],
        "list_full_ok": list_full["buttons"][BUTTON_OK],
    }


def _dialog(dialogs, number, buttons):
    if number not in dialogs:
        raise DataTableError(f"dialog {number} is missing")
    missing = [button for button in buttons if button not in dialogs[number]["buttons"]]
    if missing:
        raise DataTableError(f"dialog {number} has no buttons {missing}")
    return dialogs[number]


def validate(tables, loaded):
    order = tables["play_order"]
    for index, step in enumerate(order):
        if "skip" in step and index + step["skip"] >= len(order):
            raise DataTableError(f"play order entry {index} skips past the end")
    if order[-2:] != [{"screen": "closing"}, {"screen": "world"}]:
        raise DataTableError("the play order does not end with the closing and the world")
