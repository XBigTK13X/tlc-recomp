import os

import pytest

from pipeline.games.rr1.research import cutscene_scripts, decomp_source

from .conftest import REPO_ROOT, RR1_RETAIL_ROOT

SYNTHETIC_DECOMP = """
/* ============================================================
 * Function: FUN_00400010 @ 00400010
 * Strings: none
 * Calls: FUN_00400100
 * ============================================================ */

undefined4 __cdecl FUN_00400010(undefined4 arg_1)

{
  FUN_00400100(CONCAT22(uVar1,(undefined2)arg_1),&DAT_00400200);
  FUN_00400300(0x263,
               0x1f,5,0xffffffff,FUN_00400010);
  return 611;
}



/* ============================================================
 * Function: FUN_00400100 @ 00400100
 * Strings: none
 * Calls: none
 * ============================================================ */

undefined4 __cdecl FUN_00400100(undefined4 arg_1,undefined4 arg_2)

{
  return 0;
}
"""


class FakeIndex:
    def describe(self, type_name, number):
        return f"{type_name}:{number}"


@pytest.fixture()
def synthetic_functions(tmp_path):
    path = os.path.join(str(tmp_path), "decomp.c")
    with open(path, "w", encoding="utf-8") as file_handle:
        file_handle.write(SYNTHETIC_DECOMP)
    return decomp_source.parse_functions(path)


def test_parse_functions_reads_names_addresses_and_bodies(synthetic_functions):
    assert [function.name for function in synthetic_functions] == ["FUN_00400010", "FUN_00400100"]
    assert synthetic_functions[0].address == 0x00400010
    body = synthetic_functions[0].text()
    assert "Strings" not in body
    assert "return 611;" in body


def test_find_calls_skips_definition_and_spans_lines(synthetic_functions):
    first = synthetic_functions[0]
    calls = decomp_source.find_calls(first, "FUN_00400300")
    assert len(calls) == 1
    assert len(calls[0]["arguments"]) == 5
    assert decomp_source.constant_argument(calls[0]["arguments"][0]) == 611
    assert decomp_source.constant_argument(calls[0]["arguments"][3]) == -1
    assert decomp_source.find_calls(synthetic_functions[1], "FUN_00400100") == []


def test_unwrap_argument_strips_concat_and_casts(synthetic_functions):
    call = decomp_source.find_calls(synthetic_functions[0], "FUN_00400100")[0]
    assert decomp_source.unwrap_argument(call["arguments"][0]) == "arg_1"
    assert decomp_source.global_address(call["arguments"][1]) == 0x00400200


def test_numbers_in_ignores_identifier_digits():
    assert decomp_source.numbers_in("DAT_00444f14 = FUN_00411af2(0x263) + 611;") == [0x263, 611]


def test_cutscene_operations_read_as_plain_language():
    index = FakeIndex()
    assert cutscene_scripts.describe(index, (1, 607, 5, 0)) == "play sound SND:607"
    assert cutscene_scripts.describe(index, (6, 610, 2, 0)) == "load sheet ASEQ:610 into slot 2"
    assert cutscene_scripts.describe(index, (14, 2, 160, 160)) == "move slot 2 to (160,160)"
    assert cutscene_scripts.describe(index, (9, 2, 0, 0)) == "wait until slot 2 holds"
    assert cutscene_scripts.describe(index, (4, 0, 0, 0)) == "wait for sound"
    assert cutscene_scripts.describe(index, (13, 1, -1, 0)) == "restart slot 1"
    assert cutscene_scripts.describe(index, (99, 0, 0, 0)) == "unknown operation 99"


DECOMP_DIR = os.path.join(REPO_ROOT, "work", "decomp")


def test_research_outputs_from_retail(tmp_path):
    if not os.path.isdir(os.path.join(RR1_RETAIL_ROOT, "RR1CDWIN")) or not os.path.isdir(DECOMP_DIR):
        pytest.skip("RR1 retail files or work/decomp not present")
    from pipeline.games.rr1.research.__main__ import OUTPUT_FILES, run

    output_dir = os.path.join(str(tmp_path), "research")
    result = run(RR1_RETAIL_ROOT, DECOMP_DIR, output_dir)
    for name in OUTPUT_FILES:
        assert os.path.getsize(os.path.join(output_dir, name)) > 0
    confirmed = [table for table in result["tables"].values() if table.confirmed]
    assert len(confirmed) >= 13
    assert len(result["cutscenes"]) == 4
    assert {"SND", "ASEQ", "PMAP", "RRGB", "NFNT"} <= {type_name for type_name, _index in result["loaders"].values()}
