TOPIC_RULES = {
    "engine_render": {
        "keywords": [
            "ASEQ",
            "PMAP",
            "RRGB",
            "WING32",
        ],
        "patterns": [
            r"\b32513\b",
            r"\b32514\b",
            r"\b32515\b",
            r"\b0x7f01\b",
            r"\b0x7f02\b",
            r"\b0x7f03\b",
        ],
    },
    "engine_audio_font": {
        "keywords": ["SND", "NFNT", "font.dat", "rr2_snd", "titlesnd"],
        "patterns": [r"\b500\b", r"\b501\b", r"\b502\b"],
    },
    "shell_title": {
        "keywords": ["rr2dll", "titlesnd", "rr2sound"],
        "patterns": [r"\b510\b", r"\b540\b", r"\b550\b", r"\b0x1fe\b", r"\b0x21c\b", r"\b0x226\b"],
    },
    "shell_sign_in": {
        "keywords": ["signin"],
        "patterns": [r"\b801\b", r"\b802\b", r"\b803\b", r"\b0x320\b", r"\b0x321\b", r"\b0x322\b", r"\b0x323\b"],
    },
    "shell_main_menu": {
        "keywords": ["mainmenu"],
        "patterns": [r"\b1000\b", r"\b1020\b", r"\b1050\b", r"\b0x3e8\b", r"\b0x3fc\b", r"\b0x41a\b"],
    },
    "overlay_popup": {
        "keywords": ["rr2pop", "poprr2", "popup"],
        "patterns": [r"\b22000\b", r"\b22001\b", r"\b22002\b", r"\b0x55f0\b", r"\b0x55f1\b", r"\b0x55f2\b"],
    },
    "activity_word_mine": {
        "keywords": ["wm.dll", "wmsound1", "wmsound2", "WMGW", "WMBW", "WMLF", "LIPS", "STRN"],
        "patterns": [r"\b11000\b", r"\b11001\b", r"\b12300\b", r"\b0x2af8\b", r"\b0x2af9\b", r"\b0x300c\b"],
    },
    "activity_vp": {
        "keywords": ["VP.dll", "VPsound"],
        "patterns": [r"\b9000\b", r"\b9001\b", r"\b9100\b", r"\b0x2328\b", r"\b0x2329\b", r"\b0x238c\b"],
    },
    "activity_match": {
        "keywords": ["match.dll", "matchsfx", "matchsnd", "SSTR"],
        "patterns": [r"\b6000\b", r"\b6128\b", r"\b6800\b", r"\b0x1770\b", r"\b0x17f0\b", r"\b0x1a90\b"],
    },
    "activity_dance": {
        "keywords": ["dance.dll", "dancesfx", "dancesnd"],
        "patterns": [r"\b4000\b", r"\b4001\b", r"\b5000\b", r"\b0xfa0\b", r"\b0xfa1\b", r"\b0x1388\b"],
    },
    "save_and_settings": {
        "keywords": ["rr2.dat", "rr2wincd.ini"],
        "patterns": [],
    },
}
