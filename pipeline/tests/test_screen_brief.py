import os

from pipeline.tlc.research import screen_brief

DECOMP = """
/* ============================================================
 * Function: FUN_00400010 @ 00400010
 * Strings: none
 * Calls: none
 * ============================================================ */

void FUN_00400010(void)
{
  FUN_00400300(0x7d0);
}

/* ============================================================
 * Function: FUN_00400020 @ 00400020
 * Strings: none
 * Calls: none
 * ============================================================ */

void FUN_00400020(void)
{
  return;
}

/* ============================================================
 * Function: FUN_00400090 @ 00400090
 * Strings: none
 * Calls: none
 * ============================================================ */

void FUN_00400090(void)
{
  FUN_00400300(0x3e8);
}

/* ============================================================
 * Function: FUN_00400500 @ 00400500
 * Strings: none
 * Calls: none
 * ============================================================ */

void FUN_00400500(void)
{
  return;
}
"""

SCREENS = """# RR1 Screen State Tables

Preamble.

## Table @ 00441000 (confirmed, background ALPHA256:2000)

### enter: `FUN_00400010` @ 00400010

Resources loaded:
- PMAP ALPHA256:2000 (line 10)

## Table @ 00442000 (confirmed, background OTHER256:1000)

### enter: `FUN_00400090` @ 00400090
"""

HOTSPOTS = """# RR1 Hotspot Tables

## table 00441000 enter

| Registered in | Line | Rectangle |
| `FUN_00400010` @ 00400010 | 11 | (1,2) size 3x4 |

## table 00442000 enter

| `FUN_00400090` @ 00400090 | 30 | (5,6) size 7x8 |
"""

CUTSCENES = """# RR1 Cutscene Scripts

## Script @ 00443000

| 1 | 00443000 | `1, 2001, 5, 0` | play sound ALPHA:2001 |

## Script @ 00444000

| 1 | 00444000 | `1, 1001, 5, 0` | play sound OTHER:1001 |
"""

REFERENCES = """# RR1 Resource References

## 2000 (0x7d0)

In pack: PMAP ALPHA256:2000

- loads PMAP ALPHA256:2000 in `FUN_00400010` @ 00400010 line 11

### `FUN_00400010` @ 00400010

```c
    11:   FUN_00400300(0x7d0);
```

## 1000 (0x3e8)

In pack: PMAP OTHER256:1000

- loads PMAP OTHER256:1000 in `FUN_00400090` @ 00400090 line 30
"""


def write_inputs(root):
    research_dir = os.path.join(root, "research")
    decomp_dir = os.path.join(root, "decomp")
    os.makedirs(research_dir)
    os.makedirs(os.path.join(decomp_dir, "by_topic"))
    files = {
        os.path.join(research_dir, "screen_tables.md"): SCREENS,
        os.path.join(research_dir, "hotspot_tables.md"): HOTSPOTS,
        os.path.join(research_dir, "cutscene_scripts.md"): CUTSCENES,
        os.path.join(research_dir, "resource_references.md"): REFERENCES,
        os.path.join(decomp_dir, "alpha_decompiled.c"): DECOMP,
        os.path.join(decomp_dir, "by_topic", "activity_alpha.c"): DECOMP,
    }
    for path, text in files.items():
        with open(path, "w", encoding="utf-8") as file_handle:
            file_handle.write(text)
    return research_dir, decomp_dir


def test_brief_keeps_only_the_screen_packs(tmp_path):
    research_dir, decomp_dir = write_inputs(str(tmp_path))
    text = screen_brief.build(research_dir, decomp_dir, "alpha", "Alpha", ["ALPHA256", "ALPHA"], ["activity_alpha.c"])
    assert "Table @ 00441000" in text
    assert "Table @ 00442000" not in text
    assert "(1,2) size 3x4" in text
    assert "(5,6) size 7x8" not in text
    assert "ALPHA:2001" in text
    assert "OTHER:1001" not in text
    assert "- `2000` PMAP ALPHA256:2000; loads `FUN_00400010` 11" in text
    assert "`1000`" not in text
    assert "FUN_00400300(0x7d0)" not in text


def test_function_index_has_line_spans_roles_and_window(tmp_path):
    research_dir, decomp_dir = write_inputs(str(tmp_path))
    text = screen_brief.build(research_dir, decomp_dir, "alpha", "Alpha", ["ALPHA256", "ALPHA"], ["activity_alpha.c"])
    index = text.split("## Function Index", 1)[1]
    assert "| `FUN_00400010` | 00400010 |" in index
    assert "| 2000 | enter 00441000 |" in index
    assert "FUN_00400020" not in index
    assert "FUN_00400500" not in index


def test_main_writes_the_output_file(tmp_path):
    research_dir, decomp_dir = write_inputs(str(tmp_path))
    output_path = os.path.join(str(tmp_path), "out", "alpha.md")
    arguments = [research_dir, decomp_dir, output_path, "--decomp-prefix", "alpha", "--title", "Alpha", "--packs", "ALPHA256,ALPHA", "--topics", "activity_alpha.c"]
    assert screen_brief.main(arguments) == 0
    assert os.path.isfile(output_path)
