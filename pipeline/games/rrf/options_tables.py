from pipeline.games.rrf import animations, entries, table_readers
from pipeline.games.rrf.table_readers import PUSH_DWORD, DataTableError

CLICK_SOUND_VA = 0x00427096
MENU_SHEET_VA = 0x004270B6
BOOK_MENU_SHEET_VA = 0x004270C6
PAGE_BUTTON_SHEET_VA = 0x004270D6
PICTURE_BUTTON_SHEET_VA = 0x004270E6
BOOK_MENU_ANIMATION_VA = 0x004270F6
PICTURE_VA = 0x004274CF
PICTURE_SOUND_VA = 0x004274A8
BOOK_MENU_SOUND_VA = 0x00427550
RETURN_SOUND_VA = 0x00427991
SLIDE_SOUND_VA = 0x004276B6
SLIDE_ANIMATION_VA = 0x004276DF
SLIDE_TIME = (0x004276EC, *PUSH_DWORD)
BOOK_VAS = (0x00427755, 0x00427770, 0x0042778B)
MENU_CHOICES = ("picture", "books", "return", "slides", "quit", "sign_in")
BOOK_MENU_CLOSE_FRAME = 6
PAGE_BUTTON_COUNT = 2
PICTURE_BUTTON_COUNT = 1
FRAMES_PER_BUTTON = 2


def read_tables(image, resource_index):
    return {"options": read_options(image, resource_index)}


def read_ui_strings(image, resource_index):
    return {}


def frame_count(resource_index, key):
    if key not in resource_index[entries.ANIMATION]:
        raise DataTableError(f"{key} is not an animation")
    return animations.frame_count(resource_index[entries.ANIMATION][key])


def read_options(image, resource_index):
    books = [table_readers.read_key(image, address) for address in BOOK_VAS]
    slides = table_readers.read_key(image, SLIDE_ANIMATION_VA)
    return {
        "click_sound": table_readers.read_key(image, CLICK_SOUND_VA),
        "menu": {
            "sheet": table_readers.read_key(image, MENU_SHEET_VA),
            "buttons": [
                {"choice": choice, "frame": FRAMES_PER_BUTTON * index} for index, choice in enumerate(MENU_CHOICES)
            ],
        },
        "return_sound": table_readers.read_key(image, RETURN_SOUND_VA),
        "picture": {
            "picture": table_readers.read_key(image, PICTURE_VA),
            "sheet": table_readers.read_key(image, PICTURE_BUTTON_SHEET_VA),
            "sound": table_readers.read_key(image, PICTURE_SOUND_VA),
        },
        "books": {
            "animation": table_readers.read_key(image, BOOK_MENU_ANIMATION_VA),
            "sheet": table_readers.read_key(image, BOOK_MENU_SHEET_VA),
            "close_frame": BOOK_MENU_CLOSE_FRAME,
            "sound": table_readers.read_key(image, BOOK_MENU_SOUND_VA),
            "page_sheet": table_readers.read_key(image, PAGE_BUTTON_SHEET_VA),
            "books": [
                {"frame": FRAMES_PER_BUTTON * index, "animation": key, "pages": frame_count(resource_index, key)}
                for index, key in enumerate(books)
            ],
        },
        "slides": {
            "animation": slides,
            "count": frame_count(resource_index, slides),
            "sound": table_readers.read_key(image, SLIDE_SOUND_VA),
            "slide_ms": table_readers.read_code_immediate(image, *SLIDE_TIME),
        },
    }


def resource_keys_of(tables):
    options = tables["options"]
    books = options["books"]
    return {
        entries.ANIMATION: {
            options["menu"]["sheet"],
            options["picture"]["sheet"],
            options["slides"]["animation"],
            books["animation"],
            books["sheet"],
            books["page_sheet"],
            *(book["animation"] for book in books["books"]),
        },
        entries.PICTURE: {options["picture"]["picture"]},
        entries.SOUND: {
            options["click_sound"],
            options["return_sound"],
            options["picture"]["sound"],
            books["sound"],
            options["slides"]["sound"],
        },
    }


def validate(tables, resource_index):
    options = tables["options"]
    books = options["books"]
    button_counts = {
        options["menu"]["sheet"]: len(options["menu"]["buttons"]),
        options["picture"]["sheet"]: PICTURE_BUTTON_COUNT,
        books["sheet"]: len(books["books"]) + 1,
        books["page_sheet"]: PAGE_BUTTON_COUNT,
    }
    for key, button_count in button_counts.items():
        frames = frame_count(resource_index, key)
        if frames != FRAMES_PER_BUTTON * button_count:
            raise DataTableError(f"button sheet {key} has {frames} frames for {button_count} buttons")
