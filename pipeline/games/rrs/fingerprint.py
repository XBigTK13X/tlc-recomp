from pipeline.tlc import retail_source
from pipeline.tlc.retail_source import RetailNotFoundError, hash_files

GAME_DIRECTORY = "RR2G"
DATA_DIRECTORY = "DATA"
SKILLWAY_DIRECTORY = "DATA/SKILLWAY"
EXECUTABLE = "RR2G/RR2GW32.EXE"
SETTINGS_FILE = "DATA/RR2G.INI"
DATA_CONTAINER_NAMES = [
    "BEZEL",
    "BEZSPCH",
    "DUNSPCH",
    "EMAIL",
    "EMSPCH",
    "JOURNAL",
    "JPICSPCH",
    "LAANTE",
    "LLSPCH",
    "MMIRROR",
    "PROGRESS",
    "RUNWAY",
    "RUNWAYSP",
    "RWANTE",
    "RWMUSIC",
    "SAMANIM",
    "SAMSPCH",
    "SAMSWSP",
    "SCANTE",
    "SCIENCE",
    "SCSPCH",
    "SIGNIN",
    "SKLWAYSP",
    "SWANTE",
    "SWDATA",
    "SWMUSIC",
    "TURRET",
    "WORLD",
]
SKILLWAY_ROOM_COUNT = 30
CONTAINER_FILES = [f"{DATA_DIRECTORY}/{name}.RSC" for name in DATA_CONTAINER_NAMES] + [
    f"{SKILLWAY_DIRECTORY}/SW{room_number:02d}.RSC" for room_number in range(1, SKILLWAY_ROOM_COUNT + 1)
]
MOVIE_FILES = [
    f"{DATA_DIRECTORY}/{name}.SMK" for name in ("RRINTR2", "COMETS", "OPENS", "SONG1", "SONG2", "CLOSING")
]
REQUIRED_FILES = [EXECUTABLE, SETTINGS_FILE] + CONTAINER_FILES + MOVIE_FILES

__all__ = ["RetailNotFoundError", "hash_files"]


def open_source(retail_path):
    return retail_source.open_source(retail_path, GAME_DIRECTORY, REQUIRED_FILES, tree=True)


def verify(source):
    retail_source.verify(source, REQUIRED_FILES)


def locate(retail_path):
    return retail_source.locate(retail_path, GAME_DIRECTORY, REQUIRED_FILES, tree=True)


def read_required(source):
    return retail_source.read_required(source, REQUIRED_FILES)
