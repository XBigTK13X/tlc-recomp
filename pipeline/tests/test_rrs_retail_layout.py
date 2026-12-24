import json
import os
import struct

import pytest

from pipeline.games.rrs.research import retail_layout
from pipeline.games.rrs.research.decomp_topics import BORLAND_RTTI_EXECUTABLE
from tools.borland_rtti import Image

DECOMP_ROOT = os.path.join("work", "decomp", "rrs")
DECOMP_INDEX = os.path.join(DECOMP_ROOT, "rrs_index.json")
DECOMP_CLASSES = os.path.join(DECOMP_ROOT, "rrs_classes.json")

pytestmark = pytest.mark.skipif(
    not all(os.path.exists(path) for path in (DECOMP_INDEX, DECOMP_CLASSES, BORLAND_RTTI_EXECUTABLE)),
    reason="RRS decomp or retail copy not present",
)


@pytest.fixture(scope="module")
def functions():
    with open(DECOMP_INDEX, "r", encoding="utf-8") as handle:
        return {int(entry["address"], 16): entry for entry in json.load(handle)}


@pytest.fixture(scope="module")
def image():
    return Image(BORLAND_RTTI_EXECUTABLE)


def layout_functions():
    for name, value in vars(retail_layout).items():
        if name.endswith("_TABLE_VA"):
            continue
        if name.endswith("_VA"):
            yield name, value
        elif name.endswith("_VAS") or name == "RESOURCE_REFERENCE_CALLS":
            for address in value:
                yield name, address
        elif name == "OVERLAY_FUNCTIONS":
            for address in value.values():
                yield name, address
        elif name == "SCREEN_CLASSES":
            for addresses in value.values():
                for address in addresses:
                    yield name, address


def test_layout_addresses_are_functions(functions):
    addresses = list(layout_functions())
    assert len(addresses) > 100
    for name, address in addresses:
        assert address in functions, f"{name} {address:#x}"


def test_state_table_creates_every_screen(functions, image):
    assert sorted(retail_layout.STATE_CLASSES) == list(range(20))
    for state, class_name in retail_layout.STATE_CLASSES.items():
        slot = retail_layout.STATE_CREATOR_TABLE_VA + state * retail_layout.STATE_CREATOR_TABLE_STRIDE
        creator = functions[image.read("<I", slot)]
        constructor = retail_layout.SCREEN_CLASSES[class_name][0]
        assert functions[constructor]["name"] in creator["calls"], state


def test_screen_vtables_hold_message_and_destructor():
    with open(DECOMP_CLASSES, "r", encoding="utf-8") as handle:
        methods = {entry["class"]: entry["methods"] for entry in json.load(handle)}
    for class_name, (_, destructor, message) in retail_layout.SCREEN_CLASSES.items():
        assert methods[class_name] == [message, destructor], class_name


def test_order_of_play_names_known_states(image):
    values = [
        image.read("<i", retail_layout.STATE_ORDER_TABLE_VA + ii * 4)
        for ii in range(retail_layout.STATE_ORDER_COUNT + 1)
    ]
    assert values.index(0) == retail_layout.STATE_ORDER_COUNT
    values.pop()
    assert set(values) - {retail_layout.STATE_ORDER_SKIP} <= set(retail_layout.STATE_CLASSES)


def test_idle_timers_have_one_caller_each_and_an_overlay_delay(functions):
    starters = {functions[address]["name"] for address, _ in retail_layout.IDLE_TICKS.values()}
    callers = set(functions[retail_layout.TIMER_CREATE_VA]["called_by"])
    assert starters < callers
    assert len(callers - starters) == 1


def test_unreached_functions_have_no_caller_and_no_pointer(functions, image):
    for address in retail_layout.UNREACHED_VAS:
        assert functions[address]["called_by"] == [], hex(address)
        assert struct.pack("<I", address) not in image.data, hex(address)
