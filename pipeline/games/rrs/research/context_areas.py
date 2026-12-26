SCREEN_BRIEFS = (
    ("opening", "Opening Movies", "Tower"),
    ("sign_in", "Sign In", "SignIn"),
    ("world", "World Hub", "World"),
    ("transition", "Transition", "Transition"),
    ("activity_room", "Tower Room And Activity Rooms", "Activity"),
    ("runway_entrance", "Runway Entrance", "RunwayEntrance"),
    ("skillway_entrance", "Skillway Entrance", "SkillwayEntrance"),
    ("bezel", "Bezel", "Bezel"),
    ("options", "Options Board", "PopOption"),
    ("quit_question", "Quit Question", "PopDialog"),
    ("progress", "Progress", "Progress"),
    ("sam", "Shell And Sam", "Shell"),
    ("closing", "Closing Movies", "Tower"),
    ("runway", "Runways", "Runway"),
    ("skillway", "Skillways", "SkillWay"),
    ("science", "Science Factways", "Science"),
    ("email", "Enchanted E-mail", "EMail"),
    ("journal", "Castle Journal", "Writing"),
    ("mirror_hall", "Mirror Hall", "Mirror"),
    ("mirror", "Read And Reflect Hallways", "MirrorFact"),
)


def build_briefs():
    return [
        {"name": name, "title": title, "packs": [], "topics": [], "scene": f"{scene}:full"}
        for name, title, scene in SCREEN_BRIEFS
    ]


CONTEXT = {
    "research_dir": "work/research/rrs",
    "decomp_dir": "work/decomp/rrs",
    "decomp_prefix": "rrs",
    "digest_dir": "work/digest",
    "brief_dir": "work/research/rrs/screens",
    "brief_module": "pipeline.tlc.research.scene_brief",
    "core_digest": "rrs_core_api.md",
    "digest_prefix": "rrs_",
    "missing_hint": "Run tools/decomp.sh for rrs and pipeline.games.rrs.research first.",
    "core_scopes": ["engine/", "game/rrs/rrs_", "game/rrs/screen/rrs_screen", "testing/run_tests.gd", "testing/suites/"],
    "required": ["work/research/rrs", "work/decomp/rrs/rrs_decompiled.c", "work/decomp/rrs/by_topic"],
    "areas": [
        "screen", "overlay", "world", "text", "closing",
        "skillway", "mirror", "runway", "science", "journal", "email",
    ],
    "briefs": build_briefs(),
}
