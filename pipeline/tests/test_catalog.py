import os

from PIL import Image


def test_catalog_rows(rr1_built_pack):
    with open(os.path.join(rr1_built_pack["catalog_dir"], "catalog.md"), encoding="utf-8") as file_handle:
        rows = [line for line in file_handle if line.startswith("| ") and not line.startswith("| key") and not line.startswith("| ---")]
    types = {}
    keys = set()
    for row in rows:
        cells = [cell.strip() for cell in row.strip().strip("|").split("|")]
        keys.add((cells[0], cells[1]))
        types[cells[1]] = types.get(cells[1], 0) + 1
    assert types == {"RRGB": 9, "PMAP": 9, "ASEQ": 273, "SND": 879, "NFNT": 4, "TEXT": 1}
    assert len(keys) == len(rows) == 1175


def test_contact_sheets_and_backgrounds(rr1_built_pack):
    sheets_dir = os.path.join(rr1_built_pack["catalog_dir"], "sheets")
    backgrounds_dir = os.path.join(rr1_built_pack["catalog_dir"], "backgrounds")
    assert len(os.listdir(sheets_dir)) == 273
    assert len(os.listdir(backgrounds_dir)) == 9
    with Image.open(os.path.join(sheets_dir, "RR1_256_611.png")) as image:
        assert image.mode == "RGB"
    with Image.open(os.path.join(backgrounds_dir, "600.png")) as image:
        assert image.size == (512, 384)
        assert image.mode == "RGB"
