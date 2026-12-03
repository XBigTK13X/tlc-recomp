import argparse
import importlib
import sys


SUPPORTED_TARGETS = ["rr1"]
SUPPORTED_ACTIONS = ["extract"]


def parse_args():
    parser = argparse.ArgumentParser(
        description="Asset extraction and engine generation CLI"
    )
    parser.add_argument(
        "-t",
        "--target",
        default="rr1",
        choices=SUPPORTED_TARGETS,
        help="Target game module under src/ (default: rr1)",
    )
    parser.add_argument(
        "-a",
        "--action",
        required=True,
        choices=SUPPORTED_ACTIONS,
        help="Action to perform on the target game",
    )
    parser.add_argument(
        "input_path", help="Path to the game ISO file or extracted directory"
    )
    parser.add_argument(
        "output_dir", help="Directory to write extracted assets and manifest"
    )
    return parser.parse_args()


def main():
    args = parse_args()
    module_name = f"src.{args.target}.{args.action}"

    try:
        action_module = importlib.import_module(module_name)
    except ModuleNotFoundError as exc:
        print(f"Error: Could not load module '{module_name}': {exc}", file=sys.stderr)
        sys.exit(1)

    if not hasattr(action_module, "run"):
        print(
            f"Error: Module '{module_name}' does not define a run() entrypoint.",
            file=sys.stderr,
        )
        sys.exit(1)

    action_module.run(input_path=args.input_path, output_dir=args.output_dir)


if __name__ == "__main__":
    main()
