from pipeline.tlc import retail_source
from pipeline.tlc.retail_source import RetailNotFoundError, hash_files

GAME_DIRECTORY = "RR3WIN32"
EXECUTABLE = "RR3WIN.EXE"
CONTAINER_FILES = [
    "RR300.DLL",
    "RR301.DLL",
    "RR302.DLL",
    "RR303.DLL",
    "RR304.DLL",
    "RR305.DLL",
    "RR306.DLL",
    "RR307.DLL",
    "OPENING.DLL",
    "SCOOPWHO.DLL",
    "LEVEL1.DLL",
    "LEVEL2.DLL",
    "LEVEL3.DLL",
    "LEVEL4.DLL",
    "HNDSPK1.DLL",
    "HNDSPK2.DLL",
    "HNDSPK3.DLL",
    "HNDSPK4.DLL",
    "SNEAK1.DLL",
    "SNEAK2.DLL",
    "SNEAK3.DLL",
    "SOUNDFX.DLL",
]
MUSIC_FILES = [
    "BINTRO.MID",
    "BINTRO2.MID",
    "BMENU1.MID",
    "BMENU2.MID",
    "BMENU3.MID",
    "BELESONG.MID",
    "BSPTUNE.MID",
    "BTYPING.MID",
]
REQUIRED_FILES = [EXECUTABLE] + CONTAINER_FILES + MUSIC_FILES

__all__ = ["RetailNotFoundError", "hash_files"]


def open_source(retail_path):
    return retail_source.open_source(retail_path, GAME_DIRECTORY, REQUIRED_FILES)


def verify(source):
    retail_source.verify(source, REQUIRED_FILES)


def locate(retail_path):
    return retail_source.locate(retail_path, GAME_DIRECTORY, REQUIRED_FILES)


def read_required(source):
    return retail_source.read_required(source, REQUIRED_FILES)
