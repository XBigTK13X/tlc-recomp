import importlib.util
import json
import os
import re
import sys

import borland_rtti


REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def load_topic_rules(game_id):
    rules_path = os.path.join(REPO_ROOT, "pipeline", "games", game_id, "research", "decomp_topics.py")
    if not os.path.isfile(rules_path):
        print(f"topic rules not found: {rules_path}", file=sys.stderr)
        sys.exit(2)
    spec = importlib.util.spec_from_file_location(f"decomp_topics_{game_id}", rules_path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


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
    if len(sys.argv) != 4:
        print("usage: split_decomp.py <decomp_dir> <file_prefix> <game_id>", file=sys.stderr)
        sys.exit(2)
    decomp_dir = sys.argv[1]
    file_prefix = sys.argv[2]
    topic_module = load_topic_rules(sys.argv[3])
    topic_rules = topic_module.TOPIC_RULES
    index_path = os.path.join(decomp_dir, f"{file_prefix}_index.json")
    c_path = os.path.join(decomp_dir, f"{file_prefix}_decompiled.c")
    split_dir = os.path.join(decomp_dir, "by_topic")
    os.makedirs(split_dir, exist_ok=True)

    if hasattr(topic_module, "BORLAND_RTTI_EXECUTABLE"):
        executable = os.path.join(REPO_ROOT, topic_module.BORLAND_RTTI_EXECUTABLE)
        borland_rtti.annotate(executable, decomp_dir, file_prefix)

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

    for topic_name, rules in topic_rules.items():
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

    for topic_name in topic_rules:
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
