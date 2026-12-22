from pipeline.games.rrk import path_1_tables, path_2_tables, path_3_tables, path_4_tables, path_5_tables, shell_tables
from pipeline.games.rrk.table_readers import DataTableError
from pipeline.tlc.pe_image import PeImage

ACTIVITY_MODULES = (shell_tables, path_1_tables, path_2_tables, path_3_tables, path_4_tables, path_5_tables)


def extract(exe_bytes, loaded):
    tables = build_tables(PeImage(exe_bytes), loaded)
    validate_against_resources(tables, loaded)
    return tables


def build_tables(image, loaded):
    tables = {}
    ui_strings = {}
    for module in ACTIVITY_MODULES:
        merge(tables, module.read_tables(image, loaded), module)
        merge(ui_strings, module.read_ui_strings(image), module)
    tables["ui_strings"] = ui_strings
    return tables


def merge(target, additions, module):
    repeated = sorted(target.keys() & additions.keys())
    if repeated:
        raise DataTableError(f"{module.__name__}: tables defined twice: {repeated}")
    target.update(additions)


def validate_against_resources(tables, loaded):
    for module in ACTIVITY_MODULES:
        for kind, keys in module.resource_keys_of(tables).items():
            missing = sorted(keys - loaded["resources"][kind].keys())
            if missing:
                raise DataTableError(f"{module.__name__}: {len(missing)} {kind} missing, first {missing[:5]}")
        module.validate(tables, loaded)
