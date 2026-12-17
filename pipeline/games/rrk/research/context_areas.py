SHELL_BRIEFS = [
    ("intro", "Intro", "shell_intro.c", "Intro"),
    ("sign_in", "Sign In", "shell_sign_in.c", "signin"),
    ("sign_in_remove", "Sign In Remove Dialog", "shell_sign_in.c", "SigninDlg"),
    ("sign_in_replay", "Sign In Replay Dialog", "shell_sign_in.c", "signin_small"),
    ("team_screen", "Hidden Team Screen", "shell_jukebox.c", "JukeBox_second"),
    ("practice", "Practice", "shell_practice.c", "Practice"),
    ("campsite", "Campsite", "shell_campsite.c", "mainmenu"),
    ("camp", "Supplies List", "shell_camp_overlays.c", "Items"),
    ("level_set", "Practice Level Chooser", "shell_camp_overlays.c", "LevelSet"),
    ("owl_ride", "Owl Ride", "shell_owl_ride.c", "BirdRide"),
    ("pop", "POP", "shell_pop.c", "Pop"),
    ("progress", "Progress", "shell_progress.c", "Progress"),
    ("jukebox", "Dance Hall", "shell_jukebox.c", "JukeBox"),
    ("quit_box", "Quit Box", "shell_quit.c", "Exit"),
    ("closing", "Closing", "closing.c", "Closing"),
]

PATH_SCREENS = [
    ("trail", "Trail", "Path{n}A"),
    ("gateway", "Gateway", "Path{n}B"),
    ("entrance", "Skill Site Entrance", "Path{n}C"),
    ("learn", "Play And Learn", "Path{n}E"),
    ("site", "Skill Site", "Path{n}D"),
]

PATH_EXTRAS = [
    ("path_2_site_cut", "Path 2 Skill Site Cutscene", "path_2.c", "P2DCut"),
    ("path_5_speed", "Path 5 Spike Speed Dialog", "spike_arcade.c", "SpikeArcade"),
    ("path_5_kids", "Path 5 Hidden Kids Screen", "path_5.c", "path5d_second"),
]


def build_briefs():
    briefs = []
    for name, title, topic_file, scene in SHELL_BRIEFS:
        briefs.append({"name": name, "title": title, "packs": [], "topics": [topic_file], "scene": scene})
    for number in range(1, 6):
        briefs.append({"name": f"path_{number}", "title": f"Path {number}", "packs": [], "topics": [f"path_{number}.c"], "scene": ""})
        for suffix, title, scene in PATH_SCREENS:
            scene_name = scene.format(n=number)
            if number == 5 and suffix == "site":
                scene_name = "path5d"
            briefs.append({"name": f"path_{number}_{suffix}", "title": f"Path {number} {title}", "packs": [], "topics": [f"path_{number}.c"], "scene": scene_name})
    for name, title, topic_file, scene in PATH_EXTRAS:
        briefs.append({"name": name, "title": title, "packs": [], "topics": [topic_file], "scene": scene})
    return briefs


CONTEXT = {
    "research_dir": "work/research/rrk",
    "decomp_dir": "work/decomp/rrk",
    "decomp_prefix": "rrk32",
    "digest_dir": "work/digest",
    "brief_dir": "work/research/rrk/screens",
    "brief_module": "pipeline.tlc.research.scene_brief",
    "core_digest": "rrk_core_api.md",
    "digest_prefix": "rrk_",
    "missing_hint": "Run tools/decomp.sh for rrk and pipeline.games.rrk.research first.",
    "core_scopes": ["engine/", "game/rrk/rrk_", "game/rrk/screen/rrk_screen", "testing/run_tests.gd", "testing/suites/"],
    "required": ["work/research/rrk", "work/decomp/rrk/rrk32_decompiled.c", "work/decomp/rrk/by_topic"],
    "areas": [
        "intro", "sign_in", "practice", "campsite", "camp", "pop", "progress", "jukebox",
        "trail", "gateway", "entrance",
        "camp_clock", "canoe_match", "action_reaction", "diner_lineup", "seasons_scrapbook", "number_lumber",
        "playful_painting", "get_your_bearings", "camp_library", "counting_lake", "closing",
    ],
    "briefs": build_briefs(),
}
