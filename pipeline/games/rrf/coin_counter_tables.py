import itertools

from pipeline.games.rrf import clip_tables, entries, table_readers, texts
from pipeline.games.rrf.table_readers import ADD_EAX, COMPARE_EBX, PUSH_BYTE, PUSH_DWORD, DataTableError

COIN_COUNT = texts.COIN_COUNT
LEVELS = (1, 2, 3)
LARGEST_AMOUNT = 100
FIRST_TENS_AMOUNT = 20
MOVE_EBX = (bytes.fromhex("bb"), 4)
ADD_SMALL_EAX = (bytes.fromhex("83c0"), 1)
COIN_PLACES = (0x00415DD4, bytes.fromhex("8b04f5"), 4)
COIN_SOUND_VAS = (
    (0x00414C78, 0x00416C6C),
    (0x00414C68, 0x00416C7E),
    (0x00414C58, 0x00416C90),
    (0x00414C88, 0x00416CA2),
)
FIRST_VISIT_VAS = ((0x004162CD, 0x004162EC, 0x0041630B), (0x0041633D,))
GREETING_VA = 0x0041637E
GREETING_END_VAS = (0x004163B8, 0x004163D9, 0x004163FA)
EXPLAIN_CHOOSING_VAS = (0x00416E22, 0x00416E41)
EXPLAIN_PAYING_VAS = (0x0041711C,)
IDLE_CHOOSING_VAS = (0x00416D91, 0x00416DB2)
IDLE_NOTHING_PAID_VA = 0x004170A8
IDLE_PAID_VA = 0x004170C9
CHOSEN_VAS = (0x00416EFA, 0x00416F1B, 0x00416F3C)
CHOSEN_NEXT_VAS = (0x00416F5B, 0x00416F7A)
FIRST_CHOICE_VA = 0x00416FC8
PRAISE_VA = 0x00416B2C
REFUSED_VAS = (0x004167BA, 0x004171F3)
TOO_MUCH_PLAIN_VA = 0x00416BA5
TOO_MUCH_BEFORE_VAS = (0x00416BC2, 0x00416BDD)
TOO_MUCH_AFTER_VA = 0x00416C07
ONES_ROWS = ((0x004168D9, *clip_tables.LOAD_EAX_FROM_EBX), (0x00416962, *ADD_EAX))
TENS_ROWS = ((0x00416932, *ADD_EAX), (0x00416923, *ADD_SMALL_EAX))
HUNDRED_VA = 0x00416904
ONE_CENT_VA = 0x00416987
CENTS_VA = 0x004169AE
SHOW = (0x004177C2, (0x004177B8, *PUSH_BYTE))
PRESENT_VA = 0x0041769C
PICK_COUNTS = {
    0x00416396: len(GREETING_END_VAS),
    0x00416D69: len(IDLE_CHOOSING_VAS),
    0x00416ED8: len(CHOSEN_VAS),
    0x00416B8B: 2,
}
PRESENT_COUNT_VAS = (0x004173E0, 0x004175DE)
PRESENT_COUNT = 4
PRESENT_SHEET_SWAPS = ((0x004173C8, 0x004173CD), (0x004173D4, 0x004173D9))
PRESENT_SHEETS = (0x004173E7, *clip_tables.ADD_EBX)
PRESENT_RABBITS = (0x00417600, *clip_tables.ADD_EBX)


def read_table(image, resource_index):
    def key(address):
        return table_readers.read_key(image, address)

    def keys(addresses):
        return [key(address) for address in addresses]

    for address, count in PICK_COUNTS.items():
        clip_tables.require_count(image, address, count)
    prices = texts.read_price_table(resource_index[entries.TEXT][str(texts.PRICE_ID)])
    if tuple(sorted(prices.levels)) != LEVELS:
        raise DataTableError(f"the coin counter has prices for levels {sorted(prices.levels)}")
    return {
        "values": list(prices.coin_values),
        "levels": [read_level(prices.levels[level]) for level in LEVELS],
        "coin_places": read_coin_places(image),
        "coin_sounds": [clip_tables.read_loaded_key(image, *addresses) for addresses in COIN_SOUND_VAS],
        "first_visit": [keys(addresses) for addresses in FIRST_VISIT_VAS],
        "greeting": key(GREETING_VA),
        "greeting_ends": keys(GREETING_END_VAS),
        "explain_choosing": keys(EXPLAIN_CHOOSING_VAS),
        "explain_paying": keys(EXPLAIN_PAYING_VAS),
        "idle_choosing": keys(IDLE_CHOOSING_VAS),
        "idle_nothing_paid": key(IDLE_NOTHING_PAID_VA),
        "idle_paid": key(IDLE_PAID_VA),
        "chosen": keys(CHOSEN_VAS),
        "chosen_next": keys(CHOSEN_NEXT_VAS),
        "first_choice": key(FIRST_CHOICE_VA),
        "praise": key(PRAISE_VA),
        "refused": str(table_readers.read_shared_immediate(image, [(address, *PUSH_DWORD) for address in REFUSED_VAS])),
        "too_much": {
            "plain": key(TOO_MUCH_PLAIN_VA),
            "before": keys(TOO_MUCH_BEFORE_VAS),
            "after": key(TOO_MUCH_AFTER_VA),
        },
        "money": {
            "ones": table_readers.read_shared_immediate(image, ONES_ROWS),
            "tens": sum(table_readers.read_code_immediate(image, *row) for row in TENS_ROWS),
            "hundred": key(HUNDRED_VA),
            "one_cent": key(ONE_CENT_VA),
            "cents": key(CENTS_VA),
        },
        "show": table_readers.read_voice_run(image, SHOW),
        "present": key(PRESENT_VA),
        "presents": read_presents(image),
    }


def read_level(price_sets):
    return {
        "prices": read_columns([price_set.prices for price_set in price_sets]),
        "coins": read_columns([price_set.coins for price_set in price_sets]),
    }


def read_columns(price_sets):
    return [
        [[price_set[stand][row] for price_set in price_sets] for row in range(len(price_sets[0][stand]))]
        for stand in range(texts.ITEM_COUNT)
    ]


def read_coin_places(image):
    numbers = table_readers.read_indexed_table(image, COIN_PLACES, 2 * COIN_COUNT)
    return [list(point) for point in itertools.batched(numbers, 2)]


def read_presents(image):
    for address in PRESENT_COUNT_VAS:
        clip_tables.require_count(image, address, PRESENT_COUNT, COMPARE_EBX)
    sheet_offsets = list(range(PRESENT_COUNT))
    for compare_address, move_address in PRESENT_SHEET_SWAPS:
        round_index = table_readers.read_code_immediate(image, compare_address, *COMPARE_EBX)
        sheet_offsets[round_index] = table_readers.read_code_immediate(image, move_address, *MOVE_EBX)
    first_sheet = table_readers.read_code_immediate(image, *PRESENT_SHEETS)
    first_rabbit = table_readers.read_code_immediate(image, *PRESENT_RABBITS)
    return [
        {"sheet": str(first_sheet + offset), "rabbit": str(first_rabbit + round_index)}
        for round_index, offset in enumerate(sheet_offsets)
    ]


def money_clips(money, amount):
    if amount == LARGEST_AMOUNT:
        return [money["hundred"]]
    clips = []
    ones = amount
    if amount >= FIRST_TENS_AMOUNT:
        tens, ones = divmod(amount, 10)
        clips.append(str(money["tens"] + tens))
    if ones:
        clips.append(str(money["ones"] + ones))
    return [*clips, money["one_cent" if amount == 1 else "cents"]]


def clips_of(table):
    names = "greeting_ends explain_choosing explain_paying idle_choosing chosen chosen_next show"
    clips = {clip for name in names.split() for clip in table[name]}
    clips.update(clip for speech in table["first_visit"] for clip in speech)
    clips |= {table[name] for name in "greeting idle_nothing_paid idle_paid first_choice praise present".split()}
    too_much = table["too_much"]
    clips |= {too_much["plain"], *too_much["before"], too_much["after"]}
    for amount in range(1, LARGEST_AMOUNT + 1):
        clips.update(money_clips(table["money"], amount))
    return clips


def resource_keys_of(table):
    return clip_tables.merge_kinds(
        {
            entries.SOUND: {*table["coin_sounds"], table["refused"]},
            entries.ANIMATION: {present["sheet"] for present in table["presents"]},
            entries.CHARACTER: {present["rabbit"] for present in table["presents"]},
        },
        clip_tables.clip_kinds(clips_of(table)),
    )


def validate(table, resource_index):
    if table["values"] != sorted(set(table["values"])):
        raise DataTableError(f"the coins are worth {table['values']}")
    for level in table["levels"]:
        prices = [price for stand in level["prices"] for row in stand for price in row]
        if min(prices) < 1 or max(prices) > LARGEST_AMOUNT:
            raise DataTableError(f"prices from {min(prices)} to {max(prices)} cannot all be said")
    if len({present["sheet"] for present in table["presents"]}) != PRESENT_COUNT:
        raise DataTableError("two presents look the same")
