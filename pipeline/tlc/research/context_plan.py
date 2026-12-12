import importlib
import sys

MODULE_NAME = "pipeline.tlc.research.context_plan"
FIELD_SEPARATOR = "|"


def load_context(game_id):
    module = importlib.import_module(f"pipeline.games.{game_id}.research.context_areas")
    return module.CONTEXT


def plan_lines(game_id, context):
    prefix = context["digest_prefix"]
    lines = [
        FIELD_SEPARATOR.join(["research_dir", context["research_dir"]]),
        FIELD_SEPARATOR.join(["decomp_dir", context["decomp_dir"]]),
        FIELD_SEPARATOR.join(["decomp_prefix", context["decomp_prefix"]]),
        FIELD_SEPARATOR.join(["digest_dir", context["digest_dir"]]),
        FIELD_SEPARATOR.join(["brief_dir", context["brief_dir"]]),
        FIELD_SEPARATOR.join(["brief_module", context["brief_module"]]),
        FIELD_SEPARATOR.join(["hint", context["missing_hint"]]),
        FIELD_SEPARATOR.join(["core", context["core_digest"], " ".join(context["core_scopes"])]),
    ]
    for required in context["required"]:
        lines.append(FIELD_SEPARATOR.join(["required", required]))
    for area in context["areas"]:
        lines.append(FIELD_SEPARATOR.join(["area", area, f"{prefix}{area}_api.md", f"game/{game_id}/{area}/"]))
    for brief in context["briefs"]:
        lines.append(FIELD_SEPARATOR.join(["brief", brief["name"], brief["title"], ",".join(brief["packs"]), ",".join(brief["topics"]), brief["scene"]]))
    return lines


def main(arguments):
    if len(arguments) != 1:
        print(f"usage: python -m {MODULE_NAME} <game_id>", file=sys.stderr)
        return 2
    try:
        context = load_context(arguments[0])
    except ModuleNotFoundError:
        print(f"{arguments[0]}: no context_areas.py for this game", file=sys.stderr)
        return 2
    print("\n".join(plan_lines(arguments[0], context)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
