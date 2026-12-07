import re
import struct


from pipeline.tlc import progress

END_OPERATIONS = (0, 16)


def _sound(index, words):
    return f"play sound {index.describe('SND', words[1])}"


OPERATIONS = {
    0: lambda index, words: "end script and close the overlay",
    1: _sound,
    2: lambda index, words: f"play sound (current word base + {words[1]})",
    3: lambda index, words: "continue",
    4: lambda index, words: "wait for sound",
    5: lambda index, words: f"wait {words[1]} ms",
    6: lambda index, words: f"load sheet {index.describe('ASEQ', words[1])} into slot {words[2]}",
    8: lambda index, words: f"resume slot {words[1]}",
    9: lambda index, words: f"wait until slot {words[1]} holds",
    10: lambda index, words: f"wait for flag {words[1]}, then clear it",
    11: lambda index, words: f"set flag {words[1]}",
    12: lambda index, words: f"clear flag {words[1]}",
    13: lambda index, words: f"restart slot {words[1]}" + ("" if words[2] == -1 else f" on track {words[2]}"),
    14: lambda index, words: f"move slot {words[1]} to ({words[2]},{words[3]})",
    15: lambda index, words: f"hide slot {words[1]}",
    16: lambda index, words: "finish script and run the screen callback",
    17: lambda index, words: f"show slot {words[1]} paused",
    18: lambda index, words: f"match: open door {words[1]} (opener {words[2]})",
    19: lambda index, words: f"match: wait until door {words[1]} holds",
    20: lambda index, words: f"match: close door {words[1]}",
    21: lambda index, words: f"match: animate picture behind door {words[1]}",
    22: lambda index, words: "match: wait until both open pictures hold",
    23: lambda index, words: f"match: say the word behind door {words[1]} (blocking)",
    24: lambda index, words: "match: hide both open doors and pictures",
    25: lambda index, words: f"set slot {words[1]} to track {words[2]}",
    27: lambda index, words: "stop sound",
}

TIMED_WAIT_OPERATIONS = {
    code: operation for code, operation in OPERATIONS.items() if code not in (2, 18, 19, 20, 21, 22, 23, 24, 27)
}
TIMED_WAIT_OPERATIONS[27] = lambda index, words: f"block for {words[1] * 500} ms ({words[1]} x 500 ms)"
TIMED_WAIT_OPERATIONS[28] = OPERATIONS[27]

OPERATION_SETS = {"match_doors": OPERATIONS, "timed_wait": TIMED_WAIT_OPERATIONS}


def operations_for(layout):
    return OPERATION_SETS[layout.CUTSCENE_DIALECT]


def find_program_counter_targets(source, image, layout):
    counter_name = f"DAT_{layout.CUTSCENE_PROGRAM_COUNTER_VA:08x}"
    assignment = re.compile(re.escape(counter_name) + r" = &?(?:PTR_)?(?:DAT_|LAB_)?([0-9a-fA-F]{8});")
    targets = {}
    for function in source.functions:
        for line_number, text in function.code_lines():
            match = assignment.search(text)
            if match:
                address = int(match.group(1), 16)
                targets.setdefault(address, []).append(f"{function.label()} line {line_number}")
    code = image.section("CODE")
    code_bytes = image.data[code["raw_pointer"] : code["raw_pointer"] + code["raw_size"]]
    needle = layout.MOV_IMMEDIATE_TO_MEMORY + struct.pack("<I", layout.CUTSCENE_PROGRAM_COUNTER_VA)
    position = code_bytes.find(needle)
    while position >= 0:
        address = struct.unpack_from("<I", code_bytes, position + len(needle))[0]
        instruction_address = code["start_va"] + position
        owner = _owning_function(source, instruction_address)
        targets.setdefault(address, []).append(f"instruction @ {instruction_address:08x} in {owner}")
        position = code_bytes.find(needle, position + 1)
    return targets


def _owning_function(source, address):
    candidates = [function for function in source.functions if function.address <= address]
    if not candidates:
        return "unknown code"
    return max(candidates, key=lambda function: function.address).label()


def decode(image, layout, start_address):
    tuples = []
    address = start_address
    for _ii in range(layout.CUTSCENE_TUPLE_LIMIT):
        words = struct.unpack("<4h", image.read_bytes(address, layout.CUTSCENE_TUPLE_SIZE))
        tuples.append((address, words))
        address += layout.CUTSCENE_TUPLE_SIZE
        if words[0] in END_OPERATIONS or words[0] not in operations_for(layout):
            break
    return tuples


RESOURCE_OPERATIONS = {1: "SND", 6: "ASEQ"}


def resource_uses(image, layout, targets):
    uses = {}
    for start_address in sorted(targets):
        for step, (_address, words) in enumerate(decode(image, layout, start_address), start=1):
            type_name = RESOURCE_OPERATIONS.get(words[0])
            if type_name is not None:
                uses.setdefault(words[1], []).append((type_name, f"cutscene script @ {start_address:08x} step {step}"))
    return uses


def describe(index, words, operations=OPERATIONS):
    operation = operations.get(words[0])
    if operation is None:
        return f"unknown operation {words[0]}"
    return operation(index, words)


def write(path, source, image, layout, index):
    targets = find_program_counter_targets(source, image, layout)
    lines = [
        f"# {layout.GAME_TITLE} Cutscene Scripts",
        "",
        f"Research notes generated by `{layout.RESEARCH_MODULE}`. Each script is a list of 4-word tuples",
        "(`operation, a, b, c`) run by the cutscene player until it reaches `end` or `finish`.",
        "Sound operations always play at priority 5; extra words the player ignores still show in the raw column.",
        "",
    ]
    ordered = sorted(targets)
    for position, start_address in enumerate(ordered, start=1):
        progress.report("cutscene scripts", position, len(ordered))
        lines.append(f"## Script @ {start_address:08x}")
        lines.append("")
        lines.append("Started by:")
        for origin in sorted(set(targets[start_address])):
            lines.append(f"- {origin}")
        lines.append("")
        lines.append("| Step | Address | Raw | Operation |")
        lines.append("| ---: | :--- | :--- | :--- |")
        for step, (address, words) in enumerate(decode(image, layout, start_address), start=1):
            raw = ", ".join(str(word) for word in words)
            lines.append(f"| {step} | {address:08x} | `{raw}` | {describe(index, words, operations_for(layout))} |")
        lines.append("")
    with open(path, "w", encoding="utf-8") as file_handle:
        file_handle.write("\n".join(lines))
    return targets
