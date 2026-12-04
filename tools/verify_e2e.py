import os
import subprocess
import sys


def run_step(label, cmd_list):
    print("==>", label)
    proc = subprocess.run(cmd_list, check=False)
    if proc.returncode != 0:
        print("FAIL:", label, "exited with", proc.returncode)
        return False
    return True


def main():
    steps = [
        ("Verify two-pass decompilation", ["uv", "run", "python", os.path.join("tools", "verify_decomp.py")]),
        ("Lift retail C core", ["uv", "run", "python", os.path.join("tools", "lift_c.py")]),
        (
            "Build and run HAL unit tests",
            [
                "bash",
                "-c",
                "gcc -O2 -Wall -Wextra -Werror native/rr1_core/hal_impl.c native/rr1_core/test_hal.c -o work/test_hal && ./work/test_hal airef/games/rr1d/RR1CDWIN",
            ],
        ),
        (
            "Build and run lifted C screen harness",
            [
                "bash",
                "-c",
                "mkdir -p work/verify_shots && gcc -O2 -Werror=implicit-function-declaration native/rr1_core/hal_impl.c native/rr1_core/rr32_data.c native/rr1_core/rr32_game.c native/rr1_core/test_screens.c -o work/test_screens && ./work/test_screens airef/games/rr1d/RR1CDWIN work/verify_shots",
            ],
        ),
        ("Build Godot 4.7 GDExtension", ["cmake", "--build", os.path.join("work", "build_gdext")]),
        (
            "Run Godot headless native E2E verification",
            ["godot", "--headless", "--path", os.path.join("game", "rr1"), "--script", "res://testing/verify_native.gd"],
        ),
    ]

    total = len(steps)
    for idx, (label, cmd_list) in enumerate(steps):
        print("[%d/%d] %s" % (idx + 1, total, label))
        if not run_step(label, cmd_list):
            return 1

    print("ALL END-TO-END CHECKS PASSED (%d/%d)" % (total, total))
    return 0


if __name__ == "__main__":
    sys.exit(main())
