def runs(numbers):
    found = []
    for number in sorted(numbers):
        if found and found[-1][1] == number - 1:
            found[-1][1] = number
        else:
            found.append([number, number])
    return [tuple(run) for run in found]


def run_text(run):
    return str(run[0]) if run[0] == run[1] else f"{run[0]}..{run[1]}"


def spans(numbers):
    return ", ".join(run_text(run) for run in runs(numbers)) or "none"


def owner_text(owners, address):
    return ", ".join(f"scene {name}" for name in owners.get(address, [])) or "engine or no unit"
