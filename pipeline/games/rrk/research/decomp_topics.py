def topic(*keywords):
    return {"keywords": list(keywords), "patterns": []}


TOPIC_RULES = {
    "engine_resources": topic("TResourceManager", "TCacheManager", "TLibrary", "ResMgr", "BasePath", "CommonLib", ".trl", "StgOpenStorage"),
    "engine_graphics": topic("TResourceAnimation", "DirectDrawCreate", "DDRaw", "BitDepth", "CPalette", "CBitmap"),
    "engine_sound": topic("TResourceSound", "TResourceSoundMIDI", "DirectSoundCreate", "TResourceLipSync", "LipSync", "$Midi"),
    "engine_movie": topic("smackw32", "surf.smk", "SmackPath"),
    "engine_text_cursor": topic("TResourceString", "STR_", "CUR_"),
    "engine_speech": topic("Speech Rec", "SRCentral", "ISRNotifySink", "Grammar"),
    "engine_printing": topic("Printer:", "StartDoc", "ANI_PRINT"),
    "shell_intro": topic("intro.trl", "StartActivity", "SceneEIntro"),
    "shell_sign_in": topic("signin.trl", "SigninDlg", "User_List", "NumUsers"),
    "shell_practice": topic("practice.trl", "ANI_PRACTICE", "PracticeLevel"),
    "shell_campsite": topic("mainmenu.trl"),
    "shell_camp_overlays": topic("items.trl", "levelset.trl", "ANI_LEVELBACK"),
    "shell_owl_ride": topic("birdride.trl", "ANI_BIRDRIDE"),
    "shell_pop": topic("pop.trl", "ANI_POPBACK", "ANI_POPTEXT"),
    "shell_progress": topic("progress.trl", "ANI_PROGRESS", "BCK_PROGRESS", "BCK_CHART"),
    "shell_quit": topic("exit.trl", "ANI_QUITBACK"),
    "shell_jukebox": topic("JukeBox"),
    "path_1": topic("path1"),
    "path_2": topic("path2", "p2dcut"),
    "path_3": topic("path3"),
    "path_4": topic("path4"),
    "path_5": topic("path5"),
    "closing": topic("closing.trl", "STR_THEEND"),
    "spike_arcade": topic("SpikeArcade"),
    "save_and_settings": topic("rrk32.ini", "User_List", "NumUsers", "%s\\%s\\%s%04d.%s", "WritePrivateProfile", "RegSetValue"),
}
