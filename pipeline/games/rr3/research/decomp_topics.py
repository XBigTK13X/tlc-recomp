TOPIC_RULES = {
    "engine_graphics": {
        "keywords": [
            "GGGG",
            "RRGB",
            "WinG",
            "CEL.C",
            "offScreenBMap",
        ],
        "patterns": [],
    },
    "engine_sound_music": {
        "keywords": [
            "WAVX",
            "SNDB",
            "WINSOUND.C",
            "nSndChannel",
            "waveOut",
            "mciSendString",
            "sequencer",
            "midiOut",
        ],
        "patterns": [],
    },
    "engine_text_font": {
        "keywords": [
            "FNT_",
            "TTTT",
            "FFFF",
            "Arial",
            "textEdit",
            "draw formatted",
        ],
        "patterns": [],
    },
    "engine_object_model": {
        "keywords": [
            "OMID",
            "classInfo",
            "type/Method",
            "Error in type.c",
            "subViewNew",
            "gotoCard",
            "processEvent",
        ],
        "patterns": [],
    },
    "engine_resources": {
        "keywords": [
            "Resource_Directory",
            "Unable to find type",
            "Error during FindResource",
        ],
        "patterns": [],
    },
    "shell_opening": {
        "keywords": [
            "OPENING.DLL",
            "bintro",
            "could not be found",
        ],
        "patterns": [
            r"\b1025\b",
            r"\b0x401\b",
        ],
    },
    "shell_sign_in": {
        "keywords": [
            "PLAYERS.DAT",
            "Sign-In list",
            "Remove Player Name",
        ],
        "patterns": [],
    },
    "shell_main_menu": {
        "keywords": [
            "Return to Main Menu",
            "exit Reader Rabbit 3",
        ],
        "patterns": [],
    },
    "shell_help": {
        "keywords": [
            "TLCHELP",
        ],
        "patterns": [],
    },
    "activity_whats_the_scoop": {
        "keywords": [
            "Scoop",
            "SCOOPWHO",
        ],
        "patterns": [
            r"\b2049\b",
            r"\b3073\b",
            r"\b4097\b",
            r"\b0x801\b",
            r"\b0xc01\b",
            r"\b0x1001\b",
        ],
    },
    "activity_clue_hounds": {
        "keywords": [
            "Clue Hounds",
            "HNDSPK",
            "mystery",
        ],
        "patterns": [
            r"\b7169\b",
            r"\b8193\b",
            r"\b9217\b",
            r"\b10241\b",
            r"\b0x1c01\b",
            r"\b0x2001\b",
            r"\b0x2401\b",
            r"\b0x2801\b",
        ],
    },
    "activity_sneak_peek": {
        "keywords": [
            "Sneak Peek",
            "SNEAK",
        ],
        "patterns": [
            r"\b11265\b",
            r"\b12289\b",
            r"\b13313\b",
            r"\b0x2c01\b",
            r"\b0x3001\b",
            r"\b0x3401\b",
        ],
    },
    "activity_ed_words": {
        "keywords": [
            "Ed Words",
            "ED%04X",
            "Type your own",
        ],
        "patterns": [],
    },
    "printing_press": {
        "keywords": [
            "Printing Press",
            "Daily Skywriter",
            "rr3news",
            "PrintDlg",
            "RR3Print",
        ],
        "patterns": [],
    },
    "save_and_settings": {
        "keywords": [
            "RR3WIN.INI",
            "UseWinG",
            "cdDrive",
            "PLAYERS.DAT",
        ],
        "patterns": [],
    },
}
