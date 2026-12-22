PLACE_COUNT = 4
STATES_PER_PLACE = 4
FIRST_PLACE_STATE = 4
ACTIVITY_LETTERS = ("a", "b")
EXTRA_TOPICS = {"activity_2b": ["activity_store.c"]}


def brief(name, title, scene, topics=()):
    return {"name": name, "title": title, "packs": [], "topics": list(topics), "scene": f"{scene}:full" if scene else ""}


def place_slugs(number):
    return [f"place_{number}", f"place_{number}_inside"] + [f"activity_{number}{letter}" for letter in ACTIVITY_LETTERS]


def place_titles(number):
    return [f"Place {number} First Screen", f"Place {number} Inside"] + [f"Activity {number}{letter.upper()}" for letter in ACTIVITY_LETTERS]


def place_briefs(number):
    first_state = FIRST_PLACE_STATE + (number - 1) * STATES_PER_PLACE
    briefs = []
    for offset, (name, title) in enumerate(zip(place_slugs(number), place_titles(number))):
        briefs.append(brief(name, title, f"state_{first_state + offset:02d}", EXTRA_TOPICS.get(name, ())))
    return briefs


def build_briefs():
    briefs = [
        brief("opening", "Opening", "state_00", ["shell_opening.c"]),
        brief("sign_in", "Sign In", "state_02", ["shell_sign_in.c"]),
        brief("yes_no", "Yes Or No Question", "yes_no"),
        brief("remove_name", "Remove Name Question", "remove_name"),
        brief("notice", "Sign In Notice", "notice"),
        brief("hub", "Hub", "state_03"),
        brief("travel", "Travel", "", ["shell_travel.c"]),
        brief("progress_clock", "Progress Clock", "state_20"),
        brief("progress", "Progress Picture", "progress"),
        brief("hour_movie", "Hour Movie", "hour_movie", ["shell_progress_clock.c"]),
        brief("options", "Options Board", "options_board"),
    ]
    for number in range(1, PLACE_COUNT + 1):
        briefs.extend(place_briefs(number))
    briefs.append(brief("finale", "Finale", "state_21", ["finale.c"]))
    return briefs


def build_areas():
    areas = ["opening", "sign_in", "hub", "travel", "progress_clock", "options", "place"]
    for number in range(1, PLACE_COUNT + 1):
        areas.append(f"place_{number}")
        areas.extend(f"activity_{number}{letter}" for letter in ACTIVITY_LETTERS)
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
