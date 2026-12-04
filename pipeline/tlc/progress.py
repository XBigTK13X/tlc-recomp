import sys


def report(label, index, total):
    if sys.stdout.isatty():
        end = "\n" if index == total else ""
        print(f"\r{label} {index}/{total}", end=end, flush=True)
        return
    step = max(1, total // 10)
    if index == 1 or index == total or index % step == 0:
        print(f"{label} {index}/{total}", flush=True)
