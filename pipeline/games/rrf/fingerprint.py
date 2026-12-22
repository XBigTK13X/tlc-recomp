from pipeline.tlc import retail_source
from pipeline.tlc.retail_source import RetailNotFoundError, hash_files

GAME_DIRECTORY = "RRF"
EXECUTABLE = "RRF.EXE"
SETTINGS_FILE = "RRF.INI"
CONTAINER_FILES = ["EDATA_HD.DF", "DATA/EDATA_CD.DF"]
MOVIE_DIRECTORY = "DATA/MOVIES"
MOVIE_NAMES = {
    "OPENING": ["TLCIN", "COMET", "OPENERF", "OPENERS"],
    "TRANSIT": [
        "BTRUNIN",
        "BTRUNOUT",
        "OTRUNIN",
        "OTRUNOUT",
        "PTRUNIN",
        "PTRUNOUT",
        "RTRUNINA",
        "RTRUNINB",
        "RTRUNOUT",
        "RTRUNOTC",
    ],
    "CLOCKHRS": [f"CHSP{hour:02d}" for hour in range(1, 13)],
    "FINALE": ["TFMAT1", "TFMAT2", "TFB1", "TFB2", "TFB3", "FOJ2", "FOJ6", "TOJ3", "TFINALE"],
}
MOVIE_FILES = [f"{MOVIE_DIRECTORY}/{folder}/{name}.SMK" for folder, names in MOVIE_NAMES.items() for name in names]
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
