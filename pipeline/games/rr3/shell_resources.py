import struct

import pefile

from pipeline.games.rr3.table_readers import DataTableError

RESOURCE_SECTION = ".rsrc"
HELP_TOPIC_IDS = tuple(range(10000, 10301, 10))
HELP_PAGE_SPAN = 10
ICON_MARK_VA = 0x00450B1C
ICON_MARK_LENGTH = 2
STRINGS_PER_BLOCK = 16
LEVEL_PICKER_DIALOG = 132
LEVEL_GRID_DIALOG = 131
HELP_DIALOG = "TLCHELPDIALOG"
LEVEL_RADIO_IDS = (1005, 1006, 1007, 1008)
ACTIVITY_LABEL_KEYS = ("activity_scoop", "activity_clue_hounds", "activity_sneak_peek", "activity_ed_words")
HELP_BUTTON_IDS = {"help_next": 0x3E9, "help_back": 1000, "help_done": 2}
LEVEL_INSTRUCTION_DIALOGS = tuple(range(5000, 5016))
SECOND_INSTRUCTION_DIALOGS = {"story": 5021, "mystery": 5022, "cartoon": 5023}
SET_FONT_STYLE = 0x40


def parse_string_block(data, block_id):
    strings = {}
    offset = 0
    for ii in range(STRINGS_PER_BLOCK):
        length = struct.unpack_from("<H", data, offset)[0]
        offset += 2
        if length:
            strings[(block_id - 1) * STRINGS_PER_BLOCK + ii] = data[offset : offset + 2 * length].decode("utf-16-le")
        offset += 2 * length
    return strings


def _read_name(data, offset):
    first = struct.unpack_from("<H", data, offset)[0]
    if first == 0xFFFF:
        return "", offset + 4
    end = offset
    while struct.unpack_from("<H", data, end)[0]:
        end += 2
    return data[offset:end].decode("utf-16-le"), end + 2


def parse_dialog(data):
    style = struct.unpack_from("<I", data, 0)[0]
    count = struct.unpack_from("<H", data, 8)[0]
    offset = 18
    for _ in range(3):
        _, offset = _read_name(data, offset)
    if style & SET_FONT_STYLE:
        _, offset = _read_name(data, offset + 2)
    items = []
    for _ in range(count):
        offset = (offset + 3) & ~3
        identifier = struct.unpack_from("<H", data, offset + 16)[0]
        _, offset = _read_name(data, offset + 18)
        text, offset = _read_name(data, offset)
        offset += 2 + struct.unpack_from("<H", data, offset)[0]
        items.append((identifier, text))
    return items


def _resources_of(executable, type_name):
    found = {}
    for resource_type in executable.DIRECTORY_ENTRY_RESOURCE.entries:
        if resource_type.struct.Id != pefile.RESOURCE_TYPE[type_name]:
            continue
        for named in resource_type.directory.entries:
            key = named.struct.Id if named.name is None else str(named.name)
            data_entry = named.directory.entries[0].data.struct
            found[key] = executable.get_data(data_entry.OffsetToData, data_entry.Size)
    return found


def has_resources(image):
    return any(section["name"] == RESOURCE_SECTION for section in image.sections)


def _dialog_items(dialogs, key):
    if key not in dialogs:
        raise DataTableError(f"dialog {key} missing from the executable")
    return parse_dialog(dialogs[key])


def _item_text(items, identifier, key):
    for item_id, text in items:
        if item_id == identifier and text:
            return text
    raise DataTableError(f"dialog {key} has no text for item {identifier}")


def help_topic(strings, topic_id, mark):
    pages = []
    for ii in range(HELP_PAGE_SPAN):
        text = strings.get(topic_id + ii, "")
        if not text:
            break
        pages.append(text[ICON_MARK_LENGTH:] if text.startswith(mark) else text)
    if len(pages) < 2:
        raise DataTableError(f"help topic {topic_id} has no title and page")
    return pages


def read_help_topics(image):
    if not has_resources(image):
        return {}
    executable = pefile.PE(data=image.data)
    strings = {}
    for block_id, data in _resources_of(executable, "RT_STRING").items():
        strings.update(parse_string_block(data, block_id))
    mark = chr(image.read_u8(ICON_MARK_VA))
    return {str(topic_id): help_topic(strings, topic_id, mark) for topic_id in HELP_TOPIC_IDS}


def read_dialog_strings(image):
    if not has_resources(image):
        return {}
    dialogs = _resources_of(pefile.PE(data=image.data), "RT_DIALOG")
    found = {}
    picker = _dialog_items(dialogs, LEVEL_PICKER_DIALOG)
    for ii, identifier in enumerate(LEVEL_RADIO_IDS):
        found[f"level_description_{ii + 1}"] = _item_text(picker, identifier, LEVEL_PICKER_DIALOG)
    grid = _dialog_items(dialogs, LEVEL_GRID_DIALOG)
    labels = [text for identifier, text in grid if identifier == 0xFFFF and text]
    for name, label in zip(ACTIVITY_LABEL_KEYS, labels, strict=False):
        found[name] = " ".join(label.split())
    help_window = _dialog_items(dialogs, HELP_DIALOG)
    for name, identifier in HELP_BUTTON_IDS.items():
        found[name] = _item_text(help_window, identifier, HELP_DIALOG).replace("&", "")
    keys = {f"level_instruction_{ii}": dialog for ii, dialog in enumerate(LEVEL_INSTRUCTION_DIALOGS)}
    keys.update({f"second_instruction_{kind}": dialog for kind, dialog in SECOND_INSTRUCTION_DIALOGS.items()})
    for name, dialog in keys.items():
        items = _dialog_items(dialogs, dialog)
        body = max((text for identifier, text in items if identifier == 0xFFFF), key=len, default="")
        if not body:
            raise DataTableError(f"dialog {dialog} has no body")
        found[name] = body
    buttons = [text for identifier, text in _dialog_items(dialogs, LEVEL_INSTRUCTION_DIALOGS[0]) if identifier != 0xFFFF and text]
    if not buttons:
        raise DataTableError("the instruction dialog has no button")
    found["go_on"] = buttons[0].replace("&", "")
    return found
