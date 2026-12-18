import os

import pytest

from pipeline.tlc import ne_container

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RR1_RETAIL_ROOT = os.path.join(REPO_ROOT, "airef", "games", "rr1d")
RR1_GAME_DIR = os.path.join(RR1_RETAIL_ROOT, "RR1CDWIN")
SLOW_FIXTURES = {"built_pack", "rr1_built_pack", "rr2_built_pack", "rr3_built_packs", "rrk_animations"}
RR1_USED_CONTAINERS = [
    "RR1_256.DLL",
    "RR1_SND.DLL",
    "FONT.DAT",
    "MATCH256.DLL",
    "MATCH.DLL",
    "TRAIN256.DLL",
    "TRAIN.DLL",
    "SORT256.DLL",
    "SORT.DLL",
    "LABEL256.DLL",
    "LABEL.DLL",
    "POPUP256.DLL",
    "POPUP.DLL",
]


def pytest_configure(config):
    basetemp = config.option.basetemp
    if basetemp:
        os.makedirs(os.path.dirname(os.path.abspath(basetemp)), exist_ok=True)


def pytest_collection_modifyitems(items):
    for item in items:
        if SLOW_FIXTURES.intersection(getattr(item, "fixturenames", ())):
            item.add_marker(pytest.mark.slow)


@pytest.fixture(scope="session")
def rr1_game_dir():
    if not os.path.isdir(RR1_GAME_DIR):
        pytest.skip("RR1 retail files not present")
    return RR1_GAME_DIR


@pytest.fixture(scope="session")
def rr1_containers(rr1_game_dir):
    return {
        file_name: ne_container.read(os.path.join(rr1_game_dir, file_name))
        for file_name in RR1_USED_CONTAINERS
    }


@pytest.fixture(scope="session")
def rr1_resources(rr1_containers):
    merged = {}
    for file_name, container in rr1_containers.items():
        stem = os.path.splitext(file_name)[0].upper()
        for type_name, entries in container["types"].items():
            for resource_id, blob in entries.items():
                merged.setdefault(type_name, {})[f"{stem}:{resource_id}"] = blob
    return merged


@pytest.fixture(scope="session")
def rr1_built_pack(rr1_game_dir, tmp_path_factory):
    from pipeline.games.rr1 import extract

    output_dir = tmp_path_factory.mktemp("rr1_pack")
    pack_path = os.path.join(str(output_dir), "rr1.tlczip")
    catalog_dir = os.path.join(str(output_dir), "catalog")
    counts = extract.extract(os.path.dirname(rr1_game_dir), pack_path, catalog_dir)
    return {"pack_path": pack_path, "catalog_dir": catalog_dir, "counts": counts}
