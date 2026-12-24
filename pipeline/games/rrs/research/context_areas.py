SCREEN_BRIEFS = (
    ("opening", "Opening Movies", "Tower"),
    ("sign_in", "Sign In", "SignIn"),
    ("world", "World Hub", "World"),
    ("transition", "Transition", "Transition"),
    ("tower", "Tower And Lab Rooms", "Activity"),
    ("runway_entrance", "Runway Entrance", "RunwayEntrance"),
    ("skillway_entrance", "Skillway Entrance", "SkillwayEntrance"),
    ("bezel", "Bezel", "Bezel"),
    ("options", "Options Board", "PopOption"),
    ("quit_question", "Quit Question", "PopDialog"),
    ("progress", "Progress", "Progress"),
    ("sam", "Shell And Sam", "Shell"),
    ("closing", "Closing Movies", "Tower"),
    ("runway", "Runway", "Runway"),
    ("skillway", "Skillway", "SkillWay"),
    ("science", "Science", "Science"),
    ("email", "Email", "EMail"),
    ("journal", "Journal", "Writing"),
    ("mirror", "Mirror", "Mirror"),
    ("mirror_fact", "Mirror Fact", "MirrorFact"),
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
        "opening", "sign_in", "world", "tower", "entrances", "bezel", "progress", "sam", "closing",
        "runway", "skillway", "science", "email", "journal", "mirror",
    ],
    "briefs": build_briefs(),
}
