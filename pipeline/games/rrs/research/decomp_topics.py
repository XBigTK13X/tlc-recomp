BORLAND_RTTI_EXECUTABLE = "airef/games/rrs/RR2G/RR2GW32.EXE"

TOPIC_RULES = {
    "engine_resources": {
        "keywords": [
            "OMResFile",
            "OMIStreamDLL16",
            "OMIStreamRes",
            "OMCachedFile",
            ".rsc",
            "CDDrive",
            "RR2G.INI",
            "FindResourceA",
            "CreateFileA",
            "ReadFile",
        ],
        "patterns": [],
    },
    "engine_graphics": {
        "keywords": [
            "OMCanvas",
            "OMWndCanvas",
            "OMMemCanvas",
            "StampCanvas",
            "AOBackground",
            "OMTBackground",
            "CreateDIBSection",
            "SetDIBColorTable",
            "CreatePalette",
            "RealizePalette",
            "StretchDIBits",
            "RRGB",
        ],
        "patterns": [
            r"\bCOMB\b",
        ],
    },
    "engine_animation": {
        "keywords": [
            "OMAnimation",
            "ASEQ",
            "HOT_ANIM",
            "OMTrinket",
            "OMTask",
            "Timer",
        ],
        "patterns": [],
    },
    "engine_sound": {
        "keywords": [
            "OMSound",
            "OMWaveSound",
            "OMWaveSoundQueueInfo",
            "SoundFactory",
            "AOSoundRecord",
            "BackgroundMusic",
            "waveOutOpen",
            "waveOutWrite",
            "sndPlaySoundA",
            "Lips",
        ],
        "patterns": [],
    },
    "engine_record": {
        "keywords": [
            "mciSendCommandA",
            "waveaudio",
            ".WAV",
            "WritingRecordBox",
        ],
        "patterns": [],
    },
    "engine_movie": {
        "keywords": [
            "RSmackerMovie",
            "_SmackOpen",
            "_SmackDoFrame",
            "_SmackToBufferRect",
            ".smk",
        ],
        "patterns": [],
    },
    "engine_input_regions": {
        "keywords": [
            "OMRegion",
            "RHotSpot",
            "CreatePolygonRgn",
            "CreateEllipticRgn",
            "PtInRegion",
            "OMCursor",
            "SetCursor",
            "GetAsyncKeyState",
            "OMKeyDownSent",
        ],
        "patterns": [],
    },
    "engine_text": {
        "keywords": [
            "RText",
            "OMFont",
            "OMNFNTFont",
            "OMTTFont",
            "OMSysFont",
            ".fot",
            ".ttf",
            "AddFontResourceA",
            "CreateFontA",
            "&T,",
            "&G,",
            "&I,",
        ],
        "patterns": [
            r"\bTEXT\b",
        ],
    },
    "engine_script": {
        "keywords": [
            "OMScriptableObject",
            "OMSDataProperty",
            "OMSEventProperty",
            "OMSMethodProperty",
            "OMSParameter",
            "OMLink",
            "OMLinkToFct",
        ],
        "patterns": [],
    },
    "engine_dialogs": {
        "keywords": [
            "DialogBoxParamA",
            "MessageBoxA",
            "PopDialog",
            "PopOption",
            "PopTextRsrc",
        ],
        "patterns": [],
    },
    "engine_print": {
        "keywords": [
            "PrintDlgA",
            "StartPage",
            "EndPage",
            "EndDoc",
            "CreateDCA",
        ],
        "patterns": [],
    },
    "shell_opening": {
        "keywords": [
            "RRINTR2.SMK",
            "COMETS.SMK",
            "OPENS.SMK",
            "s_song1_smk",
            "Tower",
        ],
        "patterns": [],
    },
    "shell_sign_in": {
        "keywords": [
            "SignIn",
            "UserInfo",
        ],
        "patterns": [],
    },
    "shell_world": {
        "keywords": [
            "World",
            "dunspch",
            "Transition",
        ],
        "patterns": [],
    },
    "shell_rooms": {
        "keywords": [
            "Activity",
            "turret",
            "scante",
            "laante",
        ],
        "patterns": [],
    },
    "shell_bezel": {
        "keywords": [
            "Bezel",
            "BEZSPCH",
            "EffectsWindow",
        ],
        "patterns": [],
    },
    "shell_progress": {
        "keywords": [
            "Progress",
            "GameInfo",
        ],
        "patterns": [],
    },
    "shell_sam": {
        "keywords": [
            "samanim",
            "samspch",
        ],
        "patterns": [],
    },
    "closing": {
        "keywords": [
            "CLOSING.SMK",
            "song1.smk",
            "song2.smk",
        ],
        "patterns": [],
    },
    "activity_runway": {
        "keywords": [
            "Runway",
            "RunwayEntrance",
            "RunwayData",
            "rwante",
            "runwaysp",
            "rwmusic",
        ],
        "patterns": [],
    },
    "activity_skillway": {
        "keywords": [
            "SkillWay",
            "SkillwayEntrance",
            "SkillwayData",
            "WordList",
            "SWDATA",
            "SKILLWAY\\SW%02d",
            "swante",
            "sklwaysp",
            "samswsp",
            "swmusic",
        ],
        "patterns": [],
    },
    "activity_science": {
        "keywords": [
            "Science",
            "SCData",
            "scspch",
        ],
        "patterns": [],
    },
    "activity_email": {
        "keywords": [
            "EMail",
            "EMData",
            "EMailTextRsrc",
            "emspch",
        ],
        "patterns": [],
    },
    "activity_journal": {
        "keywords": [
            "Writing",
            "WritingTextBox",
            "WritingTextRsrc",
            "journal",
            "jpicspch",
        ],
        "patterns": [],
    },
    "activity_mirror": {
        "keywords": [
            "Mirror",
            "MirrorFact",
            "MMData",
            "mmirror",
            "llspch",
        ],
        "patterns": [],
    },
    "save_and_settings": {
        "keywords": [
            "RR2GDATA",
            "TLCWIN\\RSG",
            "UserInfo",
            "GameInfo",
            "WritePrivateProfileStringA",
            "GetPrivateProfileStringA",
            "CreateDirectoryA",
            "WriteFile",
            "DeleteFileA",
        ],
        "patterns": [],
    },
}
