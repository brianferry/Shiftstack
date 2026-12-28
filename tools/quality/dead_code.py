#!/usr/bin/env python3
"""Dead code finder for Shiftstack's GDScript.

Lists every class-level func, const, var, signal, enum and class_name in the
game's code and counts word references to it everywhere else: game code,
scenes, resources, JSON and project.godot on one side, tests on the other.
Comments don't count as uses. Prints JSON:
  {"dead": [...], "test_only": [...]}
Each item: {"kind", "name", "file", "line", "refs_code", "refs_tests"}.

A word count overcounts on common names (`step`, `reset`), so a symbol it
calls live may still be dead; one it calls dead has no reference anywhere.
Usage: tools/quality/dead_code.py [project root]
"""

import json
import re
import sys
from pathlib import Path

GAME_DIRS = ["board", "battle", "game", "ui", "autoload"]
TEST_DIRS = ["tests"]
OTHER_GLOBS = ["**/*.tscn", "**/*.tres", "**/*.json", "project.godot", "tools/*.gd"]
SKIP_PARTS = {"addons", ".godot", "build", "out"}
## Engine virtuals: called by Godot, never by name.
VIRTUALS = {
    "_ready", "_process", "_physics_process", "_draw", "_input", "_unhandled_input",
    "_unhandled_key_input", "_gui_input", "_init", "_enter_tree", "_exit_tree",
    "_notification", "_get_minimum_size", "_to_string", "_static_init", "_has_point",
    "_get_drag_data", "_can_drop_data", "_drop_data", "_make_custom_tooltip",
    "_get_configuration_warnings", "_shortcut_input", "_validate_property",
}
DEF_RE = re.compile(
    r"^(?P<indent>\t?)(?:@\w+(?:\([^)]*\))?\s+)*(?:static\s+)?"
    r"(?P<kind>func|const|var|signal|enum|class_name|class)\s+(?P<name>[A-Za-z_]\w*)"
)


def strip_comment(line: str) -> str:
    """The line without its # comment, keeping '#' inside strings."""
    quote = ""
    i = 0
    while i < len(line):
        ch = line[i]
        if quote:
            if ch == "\\":
                i += 2
                continue
            if ch == quote:
                quote = ""
        elif ch in "\"'":
            quote = ch
        elif ch == "#":
            return line[:i]
        i += 1
    return line


def files_in(root: Path, dirs: list[str]) -> list[Path]:
    out = []
    for d in dirs:
        for p in (root / d).rglob("*.gd"):
            if not SKIP_PARTS & set(p.relative_to(root).parts):
                out.append(p)
    return sorted(out)


def code_text(p: Path) -> list[str]:
    lines = p.read_text(encoding="utf-8").splitlines()
    if p.suffix == ".gd":
        return [strip_comment(line) for line in lines]
    return lines


def definitions(root: Path, files: list[Path]) -> list[dict]:
    out = []
    for p in files:
        in_class = False
        for n, raw in enumerate(code_text(p), 1):
            if raw and not raw[0].isspace():
                in_class = raw.startswith("class ")
            m = DEF_RE.match(raw)
            if not m:
                continue
            nested = m.group("indent") == "\t"
            if nested and not in_class:
                continue  # A local var or const inside a function.
            name = m.group("name")
            if m.group("kind") == "func" and name in VIRTUALS:
                continue
            out.append({
                "kind": m.group("kind"), "name": name,
                "file": str(p.relative_to(root)), "line": n,
            })
    return out


def count_words(texts: dict[str, list[str]], name: str) -> dict[str, int]:
    pat = re.compile(r"(?<![\w$])" + re.escape(name) + r"(?!\w)")
    counts = {}
    for path, lines in texts.items():
        c = sum(len(pat.findall(line)) for line in lines)
        if c:
            counts[path] = c
    return counts


def main() -> None:
    root = Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
    game = files_in(root, GAME_DIRS)
    tests = files_in(root, TEST_DIRS)
    others = []
    for g in OTHER_GLOBS:
        others += [p for p in root.glob(g) if not SKIP_PARTS & set(p.relative_to(root).parts)]
    code_texts = {str(p.relative_to(root)): code_text(p) for p in game + others}
    test_texts = {str(p.relative_to(root)): code_text(p) for p in tests}
    dead, test_only = [], []
    for d in definitions(root, game):
        refs = count_words(code_texts, d["name"])
        refs[d["file"]] = refs.get(d["file"], 0) - 1  # The definition itself.
        d["refs_code"] = sum(refs.values())
        d["refs_tests"] = sum(count_words(test_texts, d["name"]).values())
        # A `_on_x` handler named in a scene connection counts through the
        # .tscn text above; a signal emitted only by name still counts.
        if d["refs_code"] <= 0 and d["refs_tests"] == 0:
            dead.append(d)
        elif d["refs_code"] <= 0:
            test_only.append(d)
    json.dump({"dead": dead, "test_only": test_only}, sys.stdout, indent=1)
    print()


if __name__ == "__main__":
    main()
