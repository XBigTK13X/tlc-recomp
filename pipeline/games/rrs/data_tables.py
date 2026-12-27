from pipeline.games.rrs import (
    board_tables,
    email_tables,
    entrance_tables,
    journal_tables,
    mirror_tables,
    runway_tables,
    science_tables,
    shell_tables,
    skillway_tables,
)
from pipeline.games.rrs.table_readers import DataTableError, collect_keys
from pipeline.tlc.pe_image import PeImage

ACTIVITY_MODULES = (
    shell_tables,
    entrance_tables,
    board_tables,
    skillway_tables,
    mirror_tables,
    runway_tables,
    science_tables,
    journal_tables,
    email_tables,
)


def extract(exe_bytes, loaded):
    tables = build_tables(PeImage(exe_bytes), loaded)
    validate_against_resources(tables, loaded)
    return tables


def build_tables(image, loaded):
    tables = {}
    ui_strings = {}
    for module in ACTIVITY_MODULES:
        merge(tables, module.read_tables(image, loaded), module)
        merge(ui_strings, module.read_ui_strings(image, loaded), module)
    tables["ui_strings"] = ui_strings
    return tables


def merge(target, additions, module):
    repeated = sorted(target.keys() & additions.keys())
    if repeated:
        raise DataTableError(f"{module.__name__}: tables defined twice: {repeated}")
    target.update(additions)


def validate_against_resources(tables, loaded):
    for kind, keys in collect_keys(tables).items():
        available = loaded["movies"] if kind == "movies" else loaded["resources"].get(kind, {})
        missing = sorted(keys - available.keys())
        if missing:
            raise DataTableError(f"{len(missing)} {kind} missing, first {missing[:5]}")
    blank = sorted(name for name, text in tables["ui_strings"].items() if not text.strip())
    if blank:
        raise DataTableError(f"blank strings: {blank}")
    for module in ACTIVITY_MODULES:
        module.validate(tables, loaded)
