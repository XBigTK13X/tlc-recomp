from pipeline.games.rrk import table_readers
from pipeline.games.rrk.table_readers import DataTableError

ITEMS_LIBRARY = "Items"
CAMPSITE_LIBRARY = "mainmenu"
POP_LIBRARY = "Pop"
PROGRESS_LIBRARY = "Progress"
CLOSING_LIBRARY = "Closing"

SUPPLIES_PER_LEVEL = 3
SUPPLIES_PER_UPDATE = 5
LEVEL_COUNT = 4
SUPPLIES_PER_SITE = SUPPLIES_PER_LEVEL * LEVEL_COUNT
REPORT_COUNT = LEVEL_COUNT + 1

DIVISOR_CODE = {
    "supplies_per_level": (0x00461E1C, bytes.fromhex("b856555555")),
    "supplies_per_update": (0x00466ACA, bytes.fromhex("b867666666f7e9d1fa")),
}

TOTAL_ITEMS = (0x00466A96, bytes.fromhex("83fe"), 1)
FIRST_LIST_FRAMES = {
    "diner_lineup": (0x00408712, bytes.fromhex("8d57"), 1),
    "number_lumber": (0x0040875F, bytes.fromhex("8d57"), 1),
    "get_your_bearings": (0x004087B0, bytes.fromhex("8d57"), 1),
    "counting_lake": (0x00408801, bytes.fromhex("8d57"), 1),
}
BONUS_LIST_FRAMES = {
    "canoe_match": (0x004086E3, bytes.fromhex("83c0"), 1),
    "diner_lineup": (0x0040872E, bytes.fromhex("83c1"), 1),
    "number_lumber": (0x0040877B, bytes.fromhex("83c1"), 1),
    "get_your_bearings": (0x004087CC, bytes.fromhex("83c1"), 1),
    "counting_lake": (0x0040881D, bytes.fromhex("83c1"), 1),
}
BANNER_FRAMES = {
    "canoe_match": (0x00461FF2, bytes.fromhex("6a"), 1),
    "diner_lineup": (0x004621D2, bytes.fromhex("6a"), 1),
    "number_lumber": (0x004623BE, bytes.fromhex("6a"), 1),
    "get_your_bearings": (0x004625AD, bytes.fromhex("6a"), 1),
    "counting_lake": (0x00462799, bytes.fromhex("6a"), 1),
}
LOUDSPEAKER_NUMBERS = {
    "trivia_last": (0x0040D1EB, bytes.fromhex("83f8"), 1),
    "trivia_first": (0x0040D1F0, bytes.fromhex("b8"), 4),
    "trivia_even_last": (0x00466BB9, bytes.fromhex("c7414c"), 4),
    "trivia_odd_last": (0x00466BCB, bytes.fromhex("c7414c"), 4),
    "trivia_odd_heard": (0x00466BD2, bytes.fromhex("c74134"), 4),
    "story_even_last": (0x00466B8E, bytes.fromhex("c74148"), 4),
    "story_odd_last": (0x00466B9A, bytes.fromhex("c74148"), 4),
    "story_odd_heard": (0x00466BA1, bytes.fromhex("c74144"), 4),
}

SITES = ("canoe_match", "diner_lineup", "number_lumber", "get_your_bearings", "counting_lake")

SUPPLY_LIST_VA = 0x004A9674
SUPPLY_COUNTER_VA = 0x004A99BC
CAMPSITE_STAGE_VA = 0x004A9FC0
RIVER_STAGE_VA = 0x004A9F6C
RIVER_STAGES = ((1,), (2,), (2, 3), (3, 4))
CAVE_STAGE_VAS = (
    (0x004A9FB4, 0x004A9FA8, 0x004A9F9C),
    (0x004A9F90,),
    (0x004A9F84,),
    (0x004A9F78,),
)

TRIVIA_SOUND_VA = 0x004A9F14
STORY_SOUND_VA = 0x004AA500
CLOSING_SOUND_VAS = (0x004A93C0, 0x004A93CC)

REPORT_TEXT_VAS = {
    "canoe_match": (0x004B3740, 0x004B374C),
    "diner_lineup": (0x004B3724, 0x004B3730),
    "number_lumber": (0x004B3708, 0x004B3714),
    "get_your_bearings": (0x004B36E8, 0x004B36F8),
    "counting_lake": (0x004B36D0, 0x004B36DC),
}
PROGRESS_BAR_VA = 0x004B3698
BANNER_VA = 0x004B3758
SKILLS_CHART_VA = 0x004B36C4
EDUCATION_ANIMATION_VA = 0x004B35C4
EDUCATION_SEQUENCE_VAS = {
    "menu": 0x004B35BC,
    "what_to_know": 0x004B35DC,
    "about_school": 0x004B35E4,
    "series": 0x004B35EC,
}

UI_STRING_VAS = {
    "progress_print_title": 0x004B36A8,
}


def read_numbers(image, rows):
    return {name: table_readers.read_code_immediate(image, *row) for name, row in rows.items()}


def read_tables(image, loaded):
    for address, code in DIVISOR_CODE.values():
        table_readers.require_code(image, address, code)
    return {
        "camp_supplies": read_camp_supplies(image, loaded),
        "loudspeaker": read_loudspeaker(image, loaded),
        "progress_report": read_progress_report(image, loaded),
        "education_pages": read_education_pages(image, loaded),
    }


def read_ui_strings(image):
    return {name: table_readers.read_ui_string(image, address) for name, address in UI_STRING_VAS.items()}


def read_camp_supplies(image, loaded):
    first_frames = {"canoe_match": 0, **read_numbers(image, FIRST_LIST_FRAMES)}
    bonus_frames = read_numbers(image, BONUS_LIST_FRAMES)
    stages = read_campsite_stages(image, loaded)
    sites = []
    for index, site in enumerate(SITES):
        first_frame = first_frames[site]
        supplies = [
            {
                "number": number,
                "level": (number - 1) // SUPPLIES_PER_LEVEL + 1,
                "list_frame": first_frame + number,
            }
            for number in range(1, SUPPLIES_PER_SITE + 1)
        ]
        sites.append(
            {
                "site": site,
                "path": index + 1,
                "empty_list_frame": first_frame,
                "supplies": supplies,
                "bonus": {"missing_list_frame": bonus_frames[site], "earned_list_frame": bonus_frames[site] + 1},
                "campsite_stages": stages[site],
            }
        )
    return {
        "total": table_readers.read_code_immediate(image, *TOTAL_ITEMS),
        "supplies_per_level": SUPPLIES_PER_LEVEL,
        "list_animation": table_readers.named_key(image, loaded, ITEMS_LIBRARY, SUPPLY_LIST_VA),
        "counter_animation": table_readers.named_key(image, loaded, ITEMS_LIBRARY, SUPPLY_COUNTER_VA),
        "sites": sites,
    }


def read_campsite_stages(image, loaded):
    stages = {}
    for path in (1, 2, 5):
        stages[SITES[path - 1]] = [
            [table_readers.named_key(image, loaded, CAMPSITE_LIBRARY, CAMPSITE_STAGE_VA, path, level)]
            for level in range(1, LEVEL_COUNT + 1)
        ]
    stages["number_lumber"] = [
        [table_readers.named_key(image, loaded, CAMPSITE_LIBRARY, RIVER_STAGE_VA, number) for number in numbers]
        for numbers in RIVER_STAGES
    ]
    shown = []
    stages["get_your_bearings"] = []
    for addresses in CAVE_STAGE_VAS:
        shown = shown + [table_readers.named_key(image, loaded, CAMPSITE_LIBRARY, address) for address in addresses]
        stages["get_your_bearings"].append(shown)
    return stages


def read_loudspeaker(image, loaded):
    numbers = read_numbers(image, LOUDSPEAKER_NUMBERS)
    story_sets = []
    ranges = ((0, numbers["story_even_last"]), (numbers["story_odd_heard"], numbers["story_odd_last"]))
    for (heard, last), closing_address in zip(ranges, CLOSING_SOUND_VAS):
        story_sets.append(
            {
                "sounds": speaker_sounds(image, loaded, STORY_SOUND_VA, heard + 1, last),
                "closing_sound": table_readers.named_key(image, loaded, CLOSING_LIBRARY, closing_address),
            }
        )
    return {
        "trivia": {
            "sounds": speaker_sounds(
                image, loaded, TRIVIA_SOUND_VA, numbers["trivia_first"], numbers["trivia_last"]
            ),
            "replay_ranges": [
                {"heard": 0, "last": numbers["trivia_even_last"]},
                {"heard": numbers["trivia_odd_heard"], "last": numbers["trivia_odd_last"]},
            ],
        },
        "story_updates": {"supplies_per_update": SUPPLIES_PER_UPDATE, "sets": story_sets},
    }


def speaker_sounds(image, loaded, address, first, last):
    return [
        table_readers.named_key(image, loaded, table_readers.SHARED_LIBRARY, address, number)
        for number in range(first, last + 1)
    ]


def read_progress_report(image, loaded):
    banner_frames = read_numbers(image, BANNER_FRAMES)
    sites = []
    for site in SITES:
        intro_address, level_address = REPORT_TEXT_VAS[site]
        sites.append(
            {
                "site": site,
                "banner_frame": banner_frames[site],
                "introduction_text": table_readers.named_key(image, loaded, PROGRESS_LIBRARY, intro_address),
                "level_texts": [
                    table_readers.named_key(image, loaded, PROGRESS_LIBRARY, level_address, number)
                    for number in range(1, REPORT_COUNT + 1)
                ],
            }
        )
    return {
        "bar_animation": table_readers.named_key(image, loaded, PROGRESS_LIBRARY, PROGRESS_BAR_VA),
        "banner_animation": table_readers.named_key(image, loaded, PROGRESS_LIBRARY, BANNER_VA),
        "skills_backdrop": table_readers.named_key(image, loaded, PROGRESS_LIBRARY, SKILLS_CHART_VA),
        "sites": sites,
    }


def read_education_pages(image, loaded):
    animation = table_readers.named_key(image, loaded, POP_LIBRARY, EDUCATION_ANIMATION_VA)
    sequences = {
        sequence.name: sequence for sequence in table_readers.animation_descriptor(loaded, animation).sequences
    }
    topics = []
    for topic, address in EDUCATION_SEQUENCE_VAS.items():
        name = table_readers.read_string(image, address)
        if name not in sequences:
            raise DataTableError(f"education sequence {name} is missing from {animation}")
        topics.append({"topic": topic, "sequence": name, "page_count": len(sequences[name].placements)})
    return {"animation": animation, "topics": topics}


def resource_keys_of(tables):
    supplies = tables["camp_supplies"]
    speaker = tables["loudspeaker"]
    report = tables["progress_report"]
    animations = {supplies["list_animation"], supplies["counter_animation"]}
    animations |= {report["bar_animation"], report["banner_animation"], tables["education_pages"]["animation"]}
    for site in supplies["sites"]:
        for shown in site["campsite_stages"]:
            animations.update(shown)
    sounds = set(speaker["trivia"]["sounds"])
    for story_set in speaker["story_updates"]["sets"]:
        sounds.update(story_set["sounds"])
        sounds.add(story_set["closing_sound"])
    strings = set()
    for site in report["sites"]:
        strings.add(site["introduction_text"])
        strings.update(site["level_texts"])
    return {"ANI": animations, "SND": sounds, "STR": strings, "BCK": {report["skills_backdrop"]}}


def validate(tables, loaded):
    supplies = tables["camp_supplies"]
    item_count = sum(len(site["supplies"]) + 1 for site in supplies["sites"])
    if item_count != supplies["total"]:
        raise DataTableError(f"{item_count} camp items listed, retail needs {supplies['total']}")
    frames = []
    for site in supplies["sites"]:
        frames.append(site["empty_list_frame"])
        frames.extend(supply["list_frame"] for supply in site["supplies"])
        frames.extend(site["bonus"].values())
    require_frames(loaded, supplies["list_animation"], frames)
    report = tables["progress_report"]
    require_frames(loaded, report["banner_animation"], [site["banner_frame"] for site in report["sites"]])
    require_frames(loaded, report["bar_animation"], range(REPORT_COUNT))


def require_frames(loaded, key, frames):
    wanted = sorted(frames)
    frame_count = table_readers.animation_descriptor(loaded, key).header.frame_count
    if wanted != list(range(frame_count)):
        raise DataTableError(f"{key} has {frame_count} frames and the table does not use each one once")
