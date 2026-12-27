from pipeline.games.rr3 import clue_tables, ed_words_tables, peek_tables, scoop_tables, shell_tables
from pipeline.games.rr3.table_readers import DataTableError
from pipeline.tlc.pe_image import PeImage

ACTIVITY_MODULES = (scoop_tables, clue_tables, peek_tables, ed_words_tables, shell_tables)


def extract(exe_path, resources):
    return build_tables(PeImage.read(exe_path), resources)


def build_tables(image, resources):
    tables = {}
    ui_strings = {}
    for module in ACTIVITY_MODULES:
        tables.update(module.read_tables(image, resources))
        ui_strings.update(module.read_ui_strings(image))
    tables["ui_strings"] = ui_strings
    return tables


def validate_against_resources(tables, resources):
    waves = resources.get("WAVX", {})
    for module in ACTIVITY_MODULES:
        missing = sorted({key for key in module.sound_keys_of(tables) if key not in waves})
        if missing:
            raise DataTableError(f"{module.__name__}: {len(missing)} sounds missing, first {missing[:5]}")
