import hashlib
import io
import os

import pycdlib

GAME_DIRECTORY = "RR1CDWIN"
EXECUTABLE = "RR32.EXE"
CONTAINER_FILES = [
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
REQUIRED_FILES = [EXECUTABLE] + CONTAINER_FILES


class RetailNotFoundError(FileNotFoundError):
    pass


class DirectorySource:
    def __init__(self, directory):
        self.description = directory
        self.names = {name.upper(): os.path.join(directory, name) for name in os.listdir(directory)}

    def has(self, name):
        return name.upper() in self.names

    def read(self, name):
        with open(self.names[name.upper()], "rb") as file_handle:
            return file_handle.read()


class IsoSource:
    def __init__(self, iso_path):
        self.description = iso_path
        self.iso = pycdlib.PyCdlib()
        self.iso.open(iso_path)
        self.facade_key, self.names = self._index_game_directory()

    def _facades(self):
        if self.iso.has_rock_ridge():
            yield "rr_path", self.iso.get_rock_ridge_facade()
        if self.iso.has_joliet():
            yield "joliet_path", self.iso.get_joliet_facade()
        yield "iso_path", self.iso.get_iso9660_facade()

    def _index_game_directory(self):
        for facade_key, facade in self._facades():
            for directory, _subdirectories, files in self.iso.walk(**{facade_key: "/"}):
                file_map = {_clean_iso_name(name): f"{directory.rstrip('/')}/{name}" for name in files}
                if all(name in file_map for name in REQUIRED_FILES):
                    return facade_key, file_map
        raise RetailNotFoundError(f"{self.description}: no directory holds every required RR1 file")

    def has(self, name):
        return name.upper() in self.names

    def read(self, name):
        buffer = io.BytesIO()
        self.iso.get_file_from_iso_fp(buffer, **{self.facade_key: self.names[name.upper()]})
        return buffer.getvalue()


def _clean_iso_name(name):
    return name.split(";", 1)[0].rstrip(".").upper()


def _find_case_insensitive(directory, wanted):
    for name in sorted(os.listdir(directory)):
        if name.upper() == wanted and os.path.isdir(os.path.join(directory, name)):
            return os.path.join(directory, name)
    return None


def open_source(retail_path):
    if os.path.isfile(retail_path) and retail_path.lower().endswith(".iso"):
        return IsoSource(retail_path)
    if not os.path.isdir(retail_path):
        raise RetailNotFoundError(f"{retail_path}: not a directory or .iso")
    nested = _find_case_insensitive(retail_path, GAME_DIRECTORY)
    source = DirectorySource(nested if nested is not None else retail_path)
    verify(source)
    return source


def verify(source):
    missing = [name for name in REQUIRED_FILES if not source.has(name)]
    if missing:
        raise RetailNotFoundError(f"{source.description}: missing {', '.join(missing)}")


def locate(retail_path):
    try:
        source = open_source(retail_path)
    except RetailNotFoundError:
        return None
    return source


def read_required(source):
    return {name: source.read(name) for name in REQUIRED_FILES}


def hash_files(file_bytes):
    return {name: hashlib.sha256(file_bytes[name]).hexdigest() for name in sorted(file_bytes)}
