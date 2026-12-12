import os

import pytest

from pipeline.games.rr3.research import retail_layout

DECOMP_INDEX = os.path.join("work", "decomp", "rr3", "rr3win_index.json")

pytestmark = pytest.mark.skipif(not os.path.exists(DECOMP_INDEX), reason="RR3 decomp not present")


def _functions():
    import json

    with open(DECOMP_INDEX, "r", encoding="utf-8") as handle:
        return {int(entry["address"], 16): entry for entry in json.load(handle)}


def test_layout_addresses_are_functions():
    functions = _functions()
    addresses = [
        retail_layout.RESOURCE_LOOKUP_VA,
        retail_layout.RESOURCE_LOOKUP_RAW_VA,
        retail_layout.RESOURCE_DIRECTORY_READER_VA,
        retail_layout.HOTSPOT_CREATE_VAS[0],
        retail_layout.HUB_VA,
        retail_layout.SOUND_PLAY_VA,
        retail_layout.OBJECT_CLASS_CREATE_VA,
        retail_layout.OBJECT_METHOD_ADD_VA,
    ]
    addresses.extend(retail_layout.HUB_ACTIVITY_VAS)
    addresses.extend(retail_layout.RESOURCE_TYPED_WRAPPERS)
    for address in addresses:
        assert address in functions, hex(address)


def test_lookup_and_directory_strings():
    functions = _functions()
    raw = functions[retail_layout.RESOURCE_LOOKUP_RAW_VA]
    assert "*** Unable to find type %s resource #%d in %s ***" in raw["strings"]
    assert raw["called_by"] == ["FUN_0043f45d"]
    directory = functions[retail_layout.RESOURCE_DIRECTORY_READER_VA]
    assert retail_layout.RESOURCE_DIRECTORY_TYPE_NAME in directory["strings"]


def test_hub_calls_every_destination():
    functions = _functions()
    hub = functions[retail_layout.HUB_VA]
    for address in retail_layout.HUB_ACTIVITY_VAS:
        assert functions[address]["name"] in hub["calls"], hex(address)
    assert len(retail_layout.HUB_ACTIVITY_VAS) == len(retail_layout.HUB_ACTIVITY_NAMES)


def test_selector_counts():
    functions = _functions().values()
    messages = {entry["strings"][0] for entry in functions if entry["size"] < 120 and len(entry["strings"]) == 1 and "FUN_00437dbc" in entry["calls"]}
    methods = {entry["strings"][0] for entry in functions if entry["size"] < 120 and len(entry["strings"]) == 1 and "FUN_00438484" in entry["calls"]}
    assert len(messages) <= retail_layout.OBJECT_MESSAGE_SELECTOR_COUNT
    assert len(methods) <= retail_layout.OBJECT_METHOD_SELECTOR_COUNT
    assert "soundFinished" in messages and "processEvent" in methods
