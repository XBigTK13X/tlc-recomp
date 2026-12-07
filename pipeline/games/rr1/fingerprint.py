from pipeline.tlc import retail_source
from pipeline.tlc.retail_source import RetailNotFoundError, hash_files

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

__all__ = ["RetailNotFoundError", "hash_files"]


def open_source(retail_path):
    return retail_source.open_source(retail_path, GAME_DIRECTORY, REQUIRED_FILES)


def verify(source):
    retail_source.verify(source, REQUIRED_FILES)


def locate(retail_path):
    return retail_source.locate(retail_path, GAME_DIRECTORY, REQUIRED_FILES)


def read_required(source):
    return retail_source.read_required(source, REQUIRED_FILES)
