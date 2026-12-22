import json
import os

import pytest

from pipeline.games.rrf.research import retail_layout

DECOMP_INDEX = os.path.join("work", "decomp", "rrf", "rrf_index.json")

pytestmark = pytest.mark.skipif(not os.path.exists(DECOMP_INDEX), reason="RRF decomp not present")


@pytest.fixture(scope="module")
def functions():
    with open(DECOMP_INDEX, "r", encoding="utf-8") as handle:
        return {int(entry["address"], 16): entry for entry in json.load(handle)}


def layout_functions():
    for name, value in vars(retail_layout).items():
        if name.endswith("_TABLE_VA") or name == "ENGINE_CODE_START_VA":
            continue
        if name.endswith("_VA"):
            yield name, value
        elif name.endswith("_VAS") or name == "RESOURCE_REFERENCE_CALLS":
            for address in value:
                yield name, address
        elif name in ("STATE_FUNCTIONS", "OVERLAY_FUNCTIONS"):
            for address in value.values():
                yield name, address


def test_layout_addresses_are_functions(functions):
    addresses = list(layout_functions())
    assert len(addresses) > 80
    for name, address in addresses:
        assert address in functions, f"{name} {address:#x}"


def test_director_calls_every_state(functions):
    calls = functions[retail_layout.DIRECTOR_VA]["calls"]
    assert sorted(retail_layout.STATE_FUNCTIONS) == list(range(retail_layout.STATE_QUIT))
    for state, address in retail_layout.STATE_FUNCTIONS.items():
        assert functions[address]["name"] in calls, state
        assert functions[address]["called_by"] == [functions[retail_layout.DIRECTOR_VA]["name"]], state


def test_idle_check_is_called_by_the_idle_states_only(functions):
    callers = set(functions[retail_layout.IDLE_CHECK_VA]["called_by"])
    expected = {functions[retail_layout.STATE_FUNCTIONS[state]]["name"] for state in retail_layout.IDLE_STATES}
    assert callers == expected


def test_unreached_functions_have_no_caller(functions):
    for address in retail_layout.UNREACHED_VAS:
        assert functions[address]["called_by"] == [], hex(address)


def test_id_bases_cover_every_screen_state():
    assert set(retail_layout.STATE_ID_BASES) == set(retail_layout.STATE_FUNCTIONS) - {0, 1}
    assert len(set(retail_layout.STATE_ID_BASES.values())) == len(retail_layout.STATE_ID_BASES)
