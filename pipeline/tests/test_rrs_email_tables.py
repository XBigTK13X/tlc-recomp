import pytest

from pipeline.games.rrs import email_tables
from pipeline.games.rrs.table_readers import DataTableError
from pipeline.tests import rrs_email_image
from pipeline.tests import rrs_shell_image as fake
from pipeline.tests.test_rrs_data_tables import build, dialogs, loaded


def test_email(loaded, dialogs):
    email = build(loaded)["email"]
    level = email["levels"][1]
    assert (level["composition"], level["text"], level["section"]) == ("BEZEL:3001", "BEZEL:3011", 2)
    assert {row["music"] for row in email["levels"]} == {"BEZEL:3020"}
    assert level["trays"] == [
        {"sheet": "BEZEL:3060", "tile_sheet": "BEZEL:3065", "first_event": 2},
        {"sheet": "BEZEL:3061", "tile_sheet": "BEZEL:3066", "first_event": 8},
    ]
    assert level["blank_sides"] == ["left", "right", "right", "left", "left", "right"]
    assert level["accepted"] == [[2, 7], [8, 13], [8, 13], [2, 7], [2, 7], [8, 13]]
    helper = {"sound": "BEZEL:3030", "lips": "BEZEL:3030"}
    introduction = [{"cue": "arrive"}, {"cue": "talk"}, helper, {"cue": "leave"}, {"cue": "sam"}, {"sound": "BEZEL:3030"}]
    assert email["introductions"] == [introduction] * 3
    sam = [{"cue": "sam"}, {"sound": "BEZEL:3031"}]
    assert email["return_lines"] == [sam] * 3
    assert email["reminder"] == sam
    counts = [[len(lists) for lists in email[name]] for name in ("idle_lines", "help_lines", "helper_lines")]
    assert counts == [[2] * 3, [2] * 3, [1] * 3]
    assert email["verdicts"] == [introduction, sam]
    assert email["wrong_lines"][1] == {"left": "BEZEL:3042", "right": "BEZEL:3043"}
    assert email["incomplete_lines"] == ["BEZEL:3046", "BEZEL:3047"]


@pytest.mark.parametrize(
    "kind, number, blob, message",
    [
        ("COMB", 3001, rrs_email_image.board(swapped=True), "level 1 has the blanks"),
        ("COMB", 3001, rrs_email_image.board(late=True), "level 1 has the blanks"),
        ("COMB", 3001, rrs_email_image.board(dropped=email_tables.MARKERS[:1]), "level 1 has 0 rows of"),
        ("COMB", 3001, rrs_email_image.board(added=email_tables.BUTTONS[:1]), "level 1 has 2 rows of"),
        ("COMB", 3001, rrs_email_image.board(added=(-1,)), "level 1 has the regions"),
        ("TEXT", 3011, rrs_email_image.letter(1), "level 1 has 0 sections 2"),
        ("TEXT", 3011, rrs_email_image.letter(2, blank_count=5), "level 1 has the text commands"),
    ],
)
def test_email_rejects_resources(loaded, dialogs, kind, number, blob, message):
    loaded["resources"][kind][f"BEZEL:{number}"] = blob
    with pytest.raises(DataTableError, match=message):
        build(loaded)


@pytest.mark.parametrize(
    "writes, message",
    [
        ({email_tables.TRAY_TABLE_VA + 20: fake.longs(5)}, "has 5 words in a tray"),
        ({email_tables.TRAY_TABLE_VA + 4: fake.longs(30001)}, "ASEQ 30001 is in none"),
        ({fake.EMAIL_HEAP_VA: fake.words(8)}, "level 0 blank 0 accepts words of another tray"),
        ({email_tables.ACCEPTED_VA + 4: fake.longs(email_tables.BLANK_SIDES_VA)}, "outside the DATA section"),
        ({email_tables.BLANK_SIDES_VA + 4: fake.longs(fake.EMAIL_HEAP_VA)}, "has a blank for tray 7"),
        ({email_tables.REMINDER_VA: fake.longs(rrs_email_image.PAUSE_LIST_VA)}, "holds a pause"),
        ({email_tables.REMINDER_VA: fake.longs(rrs_email_image.SILENT_LIST_VA)}, "a clip without a speaker"),
        ({email_tables.REMINDER_VA: fake.longs(rrs_email_image.NO_LIPS_LIST_VA)}, "a helper clip without lips"),
        ({email_tables.REMINDER_VA: fake.longs(rrs_email_image.UNKNOWN_CUE_LIST_VA)}, "code -155"),
        ({email_tables.WRONG_LINES[2]["left"][0]: bytes(9)}, "unexpected instruction"),
    ],
)
def test_email_rejects_tables(loaded, dialogs, writes, message):
    with pytest.raises(DataTableError, match=message):
        build(loaded, writes=writes)
