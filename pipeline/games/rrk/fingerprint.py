from pipeline.tlc import retail_source
from pipeline.tlc.retail_source import RetailNotFoundError, hash_files

GAME_DIRECTORY = "TYPHOON"
LIBRARY_DIRECTORY = "LIBS"
EXECUTABLE = "rrk32.exe"
MAIN_MENU_LIBRARY = "mainmenu.trl"
LIBRARY_FILES = (
    [
        "BirdRide.trl",
        "Closing.trl",
        "Common.trl",
        "Exit.trl",
        "Intro.trl",
        "Items.trl",
        "JukeBox.trl",
        "LevelSet.trl",
        "P2DCut.trl",
    ]
    + [f"Path{path_number}{letter}.trl" for path_number in (1, 2, 3, 4) for letter in "ABCDE"]
    + [
        "Path5A.trl",
        "Path5B.trl",
        "Path5C.trl",
        "path5d.trl",
        "Path5E.trl",
        "Pop.trl",
        "Practice.trl",
        "Progress.trl",
        "SigninDlg.trl",
        "signin.trl",
        "SpikeArcade.trl",
        MAIN_MENU_LIBRARY,
    ]
)
MOVIE_FILES = ["surf.smk"]
SETTINGS_FILE = "rrk32.ini"


def relative_path(file_name):
    if file_name.endswith(".trl") and file_name != MAIN_MENU_LIBRARY:
        return f"{LIBRARY_DIRECTORY}/{file_name}"
    return f"{GAME_DIRECTORY}/{file_name}"


REQUIRED_FILES = [relative_path(name) for name in [EXECUTABLE, SETTINGS_FILE] + LIBRARY_FILES + MOVIE_FILES]

__all__ = ["RetailNotFoundError", "hash_files"]


def open_source(retail_path):
    return retail_source.open_source(retail_path, GAME_DIRECTORY, REQUIRED_FILES, tree=True)


def verify(source):
    retail_source.verify(source, REQUIRED_FILES)


def locate(retail_path):
    return retail_source.locate(retail_path, GAME_DIRECTORY, REQUIRED_FILES, tree=True)


def read_required(source):
    return retail_source.read_required(source, REQUIRED_FILES)
