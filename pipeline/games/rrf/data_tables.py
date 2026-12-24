from pipeline.games.rrf import (
    options_tables,
    progress_tables,
    shell_tables,
    store_tables,
    studio_tables,
    travel_tables,
    treehouse_tables,
    workshop_tables,
)
from pipeline.games.rrf.table_readers import DataTableError
from pipeline.tlc.pe_image import PeImage

ACTIVITY_MODULES = (
    shell_tables,
    progress_tables,
    travel_tables,
    options_tables,
    treehouse_tables,
    store_tables,
    workshop_tables,
    studio_tables,
)


def extract(exe_bytes, resources):
    tables = build_tables(PeImage(exe_bytes), resources)
    validate_against_resources(tables, resources)
    return tables


def build_tables(image, resources):
    tables = {}
    ui_strings = {}
    for module in ACTIVITY_MODULES:
        merge(tables, module.read_tables(image, resources), module)
        merge(ui_strings, module.read_ui_strings(image, resources), module)
    tables["ui_strings"] = ui_strings
    return tables


def merge(target, additions, module):
    repeated = sorted(target.keys() & additions.keys())
    if repeated:
        raise DataTableError(f"{module.__name__}: tables defined twice: {repeated}")
    target.update(additions)


def validate_against_resources(tables, resources):
    for module in ACTIVITY_MODULES:
        for kind, keys in module.resource_keys_of(tables).items():
            missing = sorted(keys - resources.get(kind, {}).keys())
            if missing:
                raise DataTableError(f"{module.__name__}: {len(missing)} {kind} missing, first {missing[:5]}")
        module.validate(tables, resources)
