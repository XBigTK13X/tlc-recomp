import struct

from pipeline.games.rrf import options_tables, progress_tables, shell_tables, table_readers, travel_tables
from pipeline.tests import rrf_store_image, rrf_studio_image, rrf_treehouse_image, rrf_workshop_image

DATA_START = 0x0043C000
LONG_ROUNDS, SHORT_ROUNDS = progress_tables.ROUND_HANDLERS
ROUNDS = {"long": 8, "short": 4}
NUMBERS = {
    "player_limit": 10,
    "name_length_limit": 6,
    "visible_names": 2,
    "total_rounds": 48,
    "final_hour": 12,
    "halfway_rounds": 30,
}
LETTER_COUNT = 3
KEY_ROWS = {1: 0, 2: 1, 3: 2, 4: 2, 5: 4, 6: 5}
LETTER_KEYS = [40, 41, 42, 50, 51]
MOVIE_NAMES = {
    "company_logo": "Movies:opening:one.smk",
    "logo": "Movies:opening:two.smk",
    "opener": "Movies:opening:three.smk",
}
POSITIONS = [10, 11, 20, 21, 30, 31, 40, 41]
LONG_ACTIVITIES = ("missing_words", "word_problems", "animal_riddles", "missing_notes")
SLOTS = {"treehouse": 1, "store": 2, "workshop": 0, "studio": 3}


class SparseImage:
    def __init__(self):
        self.memory = {}
        self.next_string = DATA_START + 0x10000
        self.next_key = 1

    def write(self, address, payload):
        self.memory.update({address + index: value for index, value in enumerate(payload)})

    def write_immediate(self, row, value):
        address, opcode, width = row
        self.write(address, opcode + struct.pack(table_readers.IMMEDIATE_FORMATS[width], value))

    def write_key(self, address, count=1, reader=table_readers.PUSH_DWORD):
        self.write_immediate((address, *reader), self.next_key)
        self.next_key += count
        return self.next_key - count

    def write_run(self, run, count, extra=0):
        address, count_row = run
        self.write_immediate(count_row, count)
        return self.write_key(address, count + extra, table_readers.ADD_EAX)

    def write_text(self, address, text):
        self.write(address, text.encode("cp1252") + b"\0")

    def write_pushed_text(self, address, text):
        self.write_immediate((address, *table_readers.PUSH_DWORD), self.next_string)
        self.write_text(self.next_string, text)
        self.next_string += len(text) + 1

    def section_of(self, address):
        return table_readers.DATA_SECTION if address >= DATA_START else table_readers.CODE_SECTION

    def read_bytes(self, address, length):
        return bytes(self.memory.get(address + index, 0) for index in range(length))

    def read_u8(self, address):
        return self.read_bytes(address, 1)[0]

    def read_u32(self, address):
        return struct.unpack("<I", self.read_bytes(address, 4))[0]

    def read_c_string(self, address):
        length = 0
        while self.read_u8(address + length):
            length += 1
        return self.read_bytes(address, length)


def write_handlers(image, class_address, handler_address, handlers):
    order = list(dict.fromkeys(handlers.values()))
    for position, handler in enumerate(order):
        image.write(handler_address + 4 * position, struct.pack("<I", handler))
    for index, handler in handlers.items():
        image.write(class_address + index, bytes([order.index(handler)]))


def write_shell(image):
    for name, address in shell_tables.OPENING_MOVIE_VAS.items():
        image.write_text(address, MOVIE_NAMES[name])
    image.write_text(shell_tables.COPYRIGHT_VA, "Someone")
    for name, row in shell_tables.SIGN_IN_NUMBERS.items():
        image.write_immediate(row, NUMBERS[name])
    buffer_size = NUMBERS["player_limit"] * shell_tables.PLAYER_RECORD_SIZE
    image.write_immediate(shell_tables.PLAYER_BUFFER_SIZE, buffer_size)
    image.write_immediate(shell_tables.LETTER_COUNT, LETTER_COUNT)
    letter_address, *reader = shell_tables.LETTER_SOUND_BASE
    image.write_key(letter_address, LETTER_COUNT, reader)
    for address in shell_tables.WELCOME_SOUND_VAS:
        image.write_key(address)
    keys = [*KEY_ROWS, *LETTER_KEYS]
    image.write(shell_tables.KEY_TABLE_VA, struct.pack(f"<{len(keys)}i", *keys))
    regions = [shell_tables.FIRST_BUTTON + button for button in KEY_ROWS.values()]
    image.write(shell_tables.KEY_BUTTON_TABLE_VA, struct.pack(f"<{len(regions)}i", *regions))


def write_marks(image, marks):
    for name, (state_address, *key_addresses) in marks.items():
        image.write_immediate((state_address, *table_readers.PUSH_BYTE), progress_tables.ACTIVITY_STATES[name])
        for address in key_addresses:
            image.write_key(address)


def write_progress(image):
    for name, row in progress_tables.CLOCK_NUMBERS.items():
        image.write_immediate(row, NUMBERS[name])
    image.write_immediate(progress_tables.HOUR_SHIFT, 2)
    image.write_text(progress_tables.HOUR_MOVIE_VA, "Movies:hours:h%02d.smk")
    for (handler, rows), name in zip(progress_tables.ROUND_HANDLERS.items(), ROUNDS):
        image.write_immediate(rows["rounds"], ROUNDS[name])
        image.write_immediate(rows["level_3"], ROUNDS[name] - 2)
        image.write(*rows["level_2"][:2])
    handlers = {}
    for name, state in progress_tables.ACTIVITY_STATES.items():
        handlers[state - progress_tables.FIRST_ROUND_STATE] = LONG_ROUNDS if name in LONG_ACTIVITIES else SHORT_ROUNDS
    write_handlers(image, progress_tables.ROUND_CLASS_VA, progress_tables.ROUND_HANDLER_VA, handlers)
    for address in (progress_tables.CLOCK_MUSIC_VA, *progress_tables.CLOCK_VOICE_VAS.values()):
        image.write_key(address)
    for count, run in enumerate(progress_tables.CLOCK_VOICE_RUNS.values(), start=2):
        image.write_run(run, count)
    write_marks(image, progress_tables.CLOCK_MARKS)
    write_marks(image, progress_tables.PICTURE_MARKS)
    image.write_key(progress_tables.DRAWING_ANIMATION_VA)
    image.write_immediate(progress_tables.DRAWING_COUNT, 4)
    image.write(*progress_tables.DRAWING_FRAME_CODE)


def write_travel(image):
    image.write(travel_tables.DRAWING_POSITION_VA, struct.pack("<8i", *POSITIONS))
    arrival_handlers = {}
    for index, (name, row) in enumerate(travel_tables.PLACES.items()):
        first_state = travel_tables.STATES_PER_PLACE * (index + 1)
        image.write_immediate(row["state"], first_state)
        image.write_immediate(row["slot"], SLOTS[name])
        image.write_pushed_text(row["movie"], f"Movies:trips:{name}in.smk")
        for field in ("music", "farewell", "greeting"):
            image.write_key(row[field])
        image.write_run(row["return_voices"], 2)
        handler = list(travel_tables.ARRIVAL_HANDLERS)[index]
        arrival_handlers.update({first_state + offset: handler for offset in range(travel_tables.STATES_PER_PLACE)})
    inside_handler = list(travel_tables.ARRIVAL_HANDLERS)[4]
    arrival_handlers.update({state: inside_handler for state in range(17, 20)})
    write_handlers(image, travel_tables.ARRIVAL_CLASS_VA, travel_tables.ARRIVAL_HANDLER_VA, arrival_handlers)
    return_key = image.next_key
    for index, (handler, (slot_address, movie_address)) in enumerate(travel_tables.ARRIVAL_HANDLERS.items()):
        image.next_key = return_key
        image.write_key(handler)
        slot = list(SLOTS.values())[min(index, 3)]
        image.write_immediate((slot_address, *table_readers.PUSH_BYTE), slot)
        image.write_pushed_text(movie_address, f"Movies:trips:back{index}.smk")
    image.write_immediate(travel_tables.INSIDE_TRIP["slot"], SLOTS["studio"])
    image.write_pushed_text(travel_tables.INSIDE_TRIP["movie"], "Movies:trips:inside.smk")
    for address in (
        travel_tables.INSIDE_TRIP["music"],
        travel_tables.CLOCK_FAREWELL_VA,
        travel_tables.CLOCK_GREETING_VA,
        travel_tables.HUB_MUSIC_VA,
        travel_tables.HUB_FIRST_VISIT_VA,
    ):
        image.write_key(address)
    image.write_run(travel_tables.HUB_WELCOME_VOICES, 5)
    image.write_run(travel_tables.HUB_HINT_VOICES, 3)
    image.write_immediate(travel_tables.FINAL_HOUR, NUMBERS["final_hour"])
    image.write_key(travel_tables.HOURS_LEFT_VOICE_VA, NUMBERS["final_hour"] + 1, table_readers.ADD_EAX)
    image.write_immediate(travel_tables.HOURS_LEFT_ODDS, 7)


def write_options(image):
    addresses = [value for name, value in vars(options_tables).items() if name.endswith("_VA")]
    for address in (*addresses, *options_tables.BOOK_VAS):
        image.write_key(address)
    image.write_immediate(options_tables.SLIDE_TIME, 900)


def animation_frames(image):
    frames = {}
    for marks in (progress_tables.CLOCK_MARKS, progress_tables.PICTURE_MARKS):
        for name, (_, address, *_) in marks.items():
            frames[table_readers.read_key(image, address)] = ROUNDS["long" if name in LONG_ACTIVITIES else "short"]
    frames[table_readers.read_key(image, progress_tables.DRAWING_ANIMATION_VA)] = ROUNDS["short"]
    sheets = {
        options_tables.MENU_SHEET_VA: 12,
        options_tables.BOOK_MENU_SHEET_VA: 8,
        options_tables.PAGE_BUTTON_SHEET_VA: 4,
        options_tables.PICTURE_BUTTON_SHEET_VA: 2,
        options_tables.BOOK_MENU_ANIMATION_VA: 1,
        options_tables.SLIDE_ANIMATION_VA: 6,
        **{address: index + 2 for index, address in enumerate(options_tables.BOOK_VAS)},
    }
    frames.update({table_readers.read_key(image, address): count for address, count in sheets.items()})
    frames.update(rrf_treehouse_image.treehouse_frames())
    frames.update(rrf_workshop_image.workshop_frames())
    frames.update(rrf_studio_image.studio_frames())
    return frames


def build_image():
    built = SparseImage()
    write_shell(built)
    write_progress(built)
    write_travel(built)
    write_options(built)
    rrf_treehouse_image.write_all(built)
    rrf_store_image.write_all(built)
    rrf_workshop_image.write_all(built)
    rrf_studio_image.write_all(built)
    return built
