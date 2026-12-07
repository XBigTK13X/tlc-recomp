from pipeline.tlc import retail_source
from pipeline.tlc.retail_source import RetailNotFoundError, hash_files

GAME_DIRECTORY = "RR2CDWIN"
EXECUTABLE = "RR2_32.EXE"
CONTAINER_FILES = [
    "RR2_256.DLL",
    "RR2_SND.DLL",
    "FONT.DAT",
    "TITLESND.DLL",
    "RR2DLL.DLL",
    "RR2SOUND.DLL",
    "SIGNIN.DLL",
    "MAINMENU.DLL",
    "RR2POP.DLL",
    "POPRR2.DLL",
    "POPUP.DLL",
    "WM.DLL",
    "WMSOUND1.DLL",
    "WMSOUND2.DLL",
    "VP.DLL",
    "VPSOUND.DLL",
    "MATCH.DLL",
    "MATCHSFX.DLL",
    "MATCHSND.DLL",
    "DANCE.DLL",
    "DANCESFX.DLL",
    "DANCESND.DLL",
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
