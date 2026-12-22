TOPIC_RULES = {
    "engine_resources": {
        "keywords": [
            "edata_hd.df",
            "edata_cd.df",
            "CDDrive",
            "_lopen",
            "_llseek",
            "_hread",
            "GlobalAlloc",
        ],
        "patterns": [],
    },
    "engine_graphics": {
        "keywords": [
            "WING32.DLL",
            "WinGCreateBitmap",
            "WinGBitBlt",
            "CreateDIBSection",
            "SetDIBColorTable",
            "CreatePalette",
            "RealizePalette",
            "StretchDIBits",
        ],
        "patterns": [],
    },
    "engine_sound": {
        "keywords": [
            "waveOutOpen",
            "waveOutWrite",
            "waveOutReset",
            "waveOutPause",
            "Talker",
        ],
        "patterns": [],
    },
    "engine_movie": {
        "keywords": [
            "smackw32.dll",
            "_SmackOpen",
            "_SmackDoFrame",
            "Movies:",
        ],
        "patterns": [],
    },
    "engine_input_cursor": {
        "keywords": [
            "SetCursor",
            "LoadCursorA",
            "GetAsyncKeyState",
            "GetKeyState",
            "MainWndProc",
        ],
        "patterns": [],
    },
    "engine_timing": {
        "keywords": [
            "timeGetTime",
            "timeBeginPeriod",
            "PeekMessageA",
        ],
        "patterns": [],
    },
    "engine_dialogs": {
        "keywords": [
            "DialogProc",
            "SimpleDialogProc",
            "DialogBoxParamA",
            "NoCDDialogProc",
            "ColorDialogProc",
            "ResolutionDialogProc",
        ],
        "patterns": [],
    },
    "shell_opening": {
        "keywords": [
            "Movies:opening:",
            "tlcin",
            "comet",
            "openers",
            "openerf",
        ],
        "patterns": [],
    },
    "shell_sign_in": {
        "keywords": [
            "USERS.DAT",
            "Sign-in",
            "remove %s from the list",
        ],
        "patterns": [],
    },
    "shell_travel": {
        "keywords": [
            "Movies:transit:",
        ],
        "patterns": [],
    },
    "shell_progress_clock": {
        "keywords": [
            "chsp%02d",
            "Movies:clockhrs:",
        ],
        "patterns": [],
    },
    "shell_files": {
        "keywords": [
            "GetSaveFileNameA",
            "GetOpenFileNameA",
            "(Untitled)",
            "file.tmp",
        ],
        "patterns": [],
    },
    "finale": {
        "keywords": [
            "Movies:finale:",
            "tfinale",
        ],
        "patterns": [],
    },
    "activity_store": {
        "keywords": [
            "Coin Values",
            "Prices",
            "$1.%02d",
        ],
        "patterns": [
            r"\bItem\b",
        ],
    },
    "save_and_settings": {
        "keywords": [
            "USERS.DAT",
            "B%06d%d.DAT",
            "%s%s.INI",
            "WritePrivateProfileStringA",
            "GetPrivateProfileIntA",
            "SoundOn",
            "_lcreat",
            "_hwrite",
        ],
        "patterns": [],
    },
}
