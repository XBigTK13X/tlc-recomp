TOPIC_RULES = {
    "aseq_and_render": {
        "keywords": [
            "ASEQ",
            "PMAP",
            "RRGB",
            "WING32",
            "Screen Elements",
            "gr not initialized",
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
    "audio_and_font": {
        "keywords": ["WAVE", "SND", "NFNT", "rr1_snd", "font.dat", "Font %d"],
        "patterns": [r"\b500\b", r"\b501\b", r"\b502\b"],
    },
    "activity_sort": {
        "keywords": [
            "SORT",
            "sort.dll",
            "sort256.dll",
            "Sorter level",
            "winners or losers",
        ],
        "patterns": [r"\b4000\b", r"\b4001\b", r"\b4002\b"],
    },
    "activity_train": {
        "keywords": ["TRAIN", "train.dll", "train256.dll"],
        "patterns": [r"\b3000\b", r"\b3001\b", r"\b3002\b"],
    },
    "activity_match": {
        "keywords": ["MATCH", "match.dll", "match256.dll"],
        "patterns": [r"\b2000\b", r"\b2001\b", r"\b2002\b"],
    },
    "activity_label": {
        "keywords": ["LABEL", "label.dll", "label256.dll"],
        "patterns": [r"\b5000\b", r"\b5001\b", r"\b5002\b"],
    },
    "popups_and_ui": {
        "keywords": [
            "POPUP",
            "popup.dll",
            "popup256.dll",
            "Press F1",
            "ENTER to Play",
            "ENTER to go on",
            "ESC to leave",
        ],
        "patterns": [],
    },
}
