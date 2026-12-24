from pipeline.games.rrf.research.retail_layout import CURSOR_GROUP_IDS
from pipeline.tlc.cursors import PALETTE, Cursor, CursorError, cursor_id, decode, decode_groups

KEY_PREFIX = "EXE"

__all__ = ["PALETTE", "Cursor", "CursorError", "cursor_id", "decode", "decode_all"]


def decode_all(executable):
    return {f"{KEY_PREFIX}:{group_id}": cursor for group_id, cursor in decode_groups(executable, CURSOR_GROUP_IDS).items()}
