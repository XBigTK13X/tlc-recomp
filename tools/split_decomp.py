import json
import os
import re
import sys


TOPIC_RULES = {
    "aseq_and_render": {
        "keywords": [
            "ASEQ",
            "PMAP",
            "RRGB",
            "WING32",
            "Screen Elements",
            "gr not initialized",
        ],
        "patterns": [
            r"\b32513\b",
            r"\b32514\b",
            r"\b32515\b",
            r"\b0x7f01\b",
            r"\b0x7f02\b",
            r"\b0x7f03\b",
        ],
    },
    "audio_and_font": {
        "keywords": ["WAVE", "SND", "NFNT", "rr1_snd", "font.dat", "Font %d"],
        "patterns": [r"\b500\b", r"\b501\b", r"\b502\b"],
    },
    "activity_sort": {
        "keywords": [
            "SORT",
            "sort.dll",
            "sort256.dll",
            "Sorter level",
            "winners or losers",
        ],
        "patterns": [r"\b4000\b", r"\b4001\b", r"\b4002\b"],
    },
    "activity_train": {
        "keywords": ["TRAIN", "train.dll", "train256.dll"],
        "patterns": [r"\b3000\b", r"\b3001\b", r"\b3002\b"],
    },
    "activity_match": {
        "keywords": ["MATCH", "match.dll", "match256.dll"],
        "patterns": [r"\b2000\b", r"\b2001\b", r"\b2002\b"],
    },
    "activity_label": {
        "keywords": ["LABEL", "label.dll", "label256.dll"],
        "patterns": [r"\b5000\b", r"\b5001\b", r"\b5002\b"],
    },
    "popups_and_ui": {
        "keywords": [
            "POPUP",
            "popup.dll",
            "popup256.dll",
            "Press F1",
            "ENTER to Play",
            "ENTER to go on",
            "ESC to leave",
        ],
        "patterns": [],
    },
}


def expand_call_tree(seed_funcs, call_map, caller_counts, max_depth=3):
    visited = set(seed_funcs)
    frontier = set(seed_funcs)
    for depth_idx in range(max_depth):
        next_frontier = set()
        for func_name in frontier:
            for callee_name in call_map.get(func_name, []):
                if callee_name in visited:
                    continue
                if caller_counts.get(callee_name, 0) > 8:
                    continue
                visited.add(callee_name)
                next_frontier.add(callee_name)
        frontier = next_frontier
        if not frontier:
            break
    return visited


def main():
    if len(sys.argv) != 2:
        print("usage: split_decomp.py <decomp_dir>", file=sys.stderr)
        sys.exit(2)
    decomp_dir = sys.argv[1]
    index_path = os.path.join(decomp_dir, "rr32_index.json")
    c_path = os.path.join(decomp_dir, "rr32_decompiled.c")
    split_dir = os.path.join(decomp_dir, "by_topic")
    os.makedirs(split_dir, exist_ok=True)

    with open(index_path, "r", encoding="utf-8") as index_handle:
        index_entries = json.load(index_handle)

    with open(c_path, "r", encoding="utf-8") as c_handle:
        full_c = c_handle.read()

    blocks = re.split(r"(?=/\* =+\n \* Function: )", full_c)
    func_blocks = {}
    for block in blocks:
        match = re.search(r"\* Function: (\S+) @ (\S+)", block)
        if match:
            func_blocks[match.group(1)] = block.strip()

    call_map = {}
    caller_counts = {}
    for entry in index_entries:
        func_name = entry["name"]
        call_map[func_name] = entry["calls"]
        caller_counts[func_name] = len(entry["called_by"])

    topic_funcs = {}
    all_assigned = set()

    for topic_name, rules in TOPIC_RULES.items():
        seeds = set()
        keywords = [kw.lower() for kw in rules["keywords"]]
        compiled_patterns = [re.compile(pat) for pat in rules["patterns"]]

        for entry in index_entries:
            func_name = entry["name"]
            c_text = func_blocks.get(func_name, "")
            haystack = (" ".join(entry["strings"]) + " " + c_text).lower()

            matched = any(kw in haystack for kw in keywords)
            if not matched and compiled_patterns:
                matched = any(pat.search(c_text) for pat in compiled_patterns)

            if matched:
                seeds.add(func_name)

        expanded = expand_call_tree(seeds, call_map, caller_counts, max_depth=3)
        topic_funcs[topic_name] = expanded
        all_assigned.update(expanded)

    for topic_name in TOPIC_RULES:
        ordered_blocks = [
            func_blocks[entry["name"]]
            for entry in index_entries
            if entry["name"] in topic_funcs[topic_name] and entry["name"] in func_blocks
        ]
        out_path = os.path.join(split_dir, f"{topic_name}.c")
        with open(out_path, "w", encoding="utf-8") as out_handle:
            out_handle.write("\n\n".join(ordered_blocks))
        print(f"{topic_name}: {len(ordered_blocks)} functions")

    shared_or_core = []
    small_runtime = []
    for entry in index_entries:
        func_name = entry["name"]
        if func_name in all_assigned or func_name not in func_blocks:
            continue
        if entry["size"] < 48 and not entry["strings"]:
            small_runtime.append(func_blocks[func_name])
        else:
            shared_or_core.append(func_blocks[func_name])

    with open(
        os.path.join(split_dir, "game_core_and_shared.c"), "w", encoding="utf-8"
    ) as core_handle:
        core_handle.write("\n\n".join(shared_or_core))
    print(f"game_core_and_shared: {len(shared_or_core)} functions")

    with open(
        os.path.join(split_dir, "crt_and_helpers.c"), "w", encoding="utf-8"
    ) as crt_handle:
        crt_handle.write("\n\n".join(small_runtime))
    print(f"crt_and_helpers: {len(small_runtime)} functions")


if __name__ == "__main__":
    main()
