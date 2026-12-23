PLACES = (
    ("treehouse", "Treehouse", ("picture_spelling", "Picture Spelling"), ("missing_words", "Missing Words"), ("word_blends", "Word Blends")),
    ("store", "Store", ("week_days", "Week Days"), ("word_problems", "Word Problems"), ("coin_counter", "Coin Counter")),
    ("workshop", "Workshop", ("animal_map", "Animal Map"), ("animal_riddles", "Animal Riddles"), ("board_measure", "Board Measure")),
    ("studio", "Studio", ("feelings", "Feelings"), ("missing_notes", "Missing Notes"), ("picture_painting", "Picture Painting")),
)
FIRST_PLACE_STATE = 4
EXTRA_TOPICS = {"coin_counter": ["coin_counter.c"]}


def brief(name, title, scene, topics=()):
    return {"name": name, "title": title, "packs": [], "topics": list(topics), "scene": f"{scene}:full" if scene else ""}


def place_briefs():
    briefs = []
    state = FIRST_PLACE_STATE
    for slug, title, outside_game, first_activity, second_activity in PLACES:
        for name, screen_title in (outside_game, (slug, title), first_activity, second_activity):
            briefs.append(brief(name, screen_title, f"state_{state:02d}", EXTRA_TOPICS.get(name, ())))
            state += 1
    return briefs


def build_briefs():
    return [
        brief("opening", "Opening", "state_00", ["shell_opening.c"]),
        brief("sign_in", "Sign In", "state_02", ["shell_sign_in.c"]),
        brief("yes_no", "Yes Or No Question", "yes_no"),
        brief("remove_name", "Remove Name Question", "remove_name"),
        brief("sign_in_notice", "Sign In Notice", "notice"),
        brief("hub", "Hub", "state_03"),
        brief("travel", "Travel", "", ["shell_travel.c"]),
        brief("progress_clock", "Progress Clock", "state_20"),
        brief("progress_picture", "Progress Picture", "progress"),
        brief("hour_movie", "Hour Movie", "hour_movie", ["shell_progress_clock.c"]),
        brief("options", "Options Board", "options_board"),
        *place_briefs(),
        brief("finale", "Finale", "state_21", ["finale.c"]),
    ]


def build_areas():
    areas = ["opening", "sign_in", "hub", "travel", "progress_clock", "options", "overlay", "character", "place"]
    for _slug, _title, *games in PLACES:
        areas.extend(name for name, _game_title in games)
    areas.append("finale")
    return areas


CONTEXT = {
    "research_dir": "work/research/rrf",
    "decomp_dir": "work/decomp/rrf",
    "decomp_prefix": "rrf",
    "digest_dir": "work/digest",
    "brief_dir": "work/research/rrf/screens",
    "brief_module": "pipeline.tlc.research.scene_brief",
    "core_digest": "rrf_core_api.md",
    "digest_prefix": "rrf_",
    "missing_hint": "Run tools/decomp.sh for rrf and pipeline.games.rrf.research first.",
    "core_scopes": ["engine/", "game/rrf/rrf_", "game/rrf/screen/rrf_screen", "testing/run_tests.gd", "testing/suites/"],
    "required": ["work/research/rrf", "work/decomp/rrf/rrf_decompiled.c", "work/decomp/rrf/by_topic"],
    "areas": build_areas(),
    "briefs": build_briefs(),
}
