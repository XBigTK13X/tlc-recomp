import io
import os

import pycdlib
import pytest

from pipeline.games.rr1 import fingerprint


def build_iso(path, file_names):
    iso = pycdlib.PyCdlib()
    iso.new(joliet=3)
    iso.add_directory("/RR1CDWIN", joliet_path="/RR1CDWIN")
    for file_name in file_names:
        payload = file_name.encode("ascii")
        stem, extension = file_name.split(".")
        iso.add_fp(io.BytesIO(payload), len(payload), f"/RR1CDWIN/{stem}.{extension};1", joliet_path=f"/RR1CDWIN/{file_name.lower()}")
    iso.write(path)
    iso.close()


def test_iso_source_reads_case_insensitively(tmp_path):
    iso_path = os.path.join(str(tmp_path), "disc.iso")
    build_iso(iso_path, fingerprint.REQUIRED_FILES)
    source = fingerprint.open_source(iso_path)
    assert source.read("rr32.exe") == b"RR32.EXE"
    file_bytes = fingerprint.read_required(source)
    assert sorted(file_bytes) == sorted(fingerprint.REQUIRED_FILES)


def test_iso_missing_file_is_rejected(tmp_path):
    iso_path = os.path.join(str(tmp_path), "disc.iso")
    build_iso(iso_path, fingerprint.REQUIRED_FILES[1:])
    with pytest.raises(fingerprint.RetailNotFoundError):
        fingerprint.open_source(iso_path)
    assert fingerprint.locate(iso_path) is None


def test_directory_forms(rr1_game_dir):
    parent_source = fingerprint.open_source(os.path.dirname(rr1_game_dir))
    direct_source = fingerprint.open_source(rr1_game_dir)
    assert parent_source.read("FONT.DAT") == direct_source.read("FONT.DAT")


def test_directory_missing_files_rejected(tmp_path):
    with pytest.raises(fingerprint.RetailNotFoundError):
        fingerprint.open_source(str(tmp_path))
