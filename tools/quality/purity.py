#!/usr/bin/env python3
"""Purity check for the scripts Shiftstack calls pure (rules and data, no scene).

Two kinds of finding:
  side_effect: a call these files must not make: autoloads (Settings, Sound),
      the scene tree, nodes, the global RNG, the clock, the OS, files (only
      Saves and Profile may touch files), printing, signals or await.
  mutates_arg: a static function that changes one of its arguments (a field,
      an item, or a mutating method such as append or add). Some are by design
      (Kit adds a member's buffs); the list makes them visible.
Prints JSON: {"side_effect": [...], "mutates_arg": [...]}, each item
{"file", "line", "func", "what"}.
Usage: tools/quality/purity.py [project root]
"""

import json
import re
import sys
from pathlib import Path

PURE = [
    "battle/buffs.gd", "battle/campaign.gd", "battle/classes.gd", "battle/combat_feed.gd",
    "battle/enemy.gd", "battle/hero.gd", "battle/kit.gd", "battle/skills.gd",
    "board/autopilot.gd", "game/profile.gd", "game/saves.gd", "game/scoring.gd",
]
FILE_IO_OK = {"game/profile.gd", "game/saves.gd"}
FORBIDDEN = [
    (r"\bSettings\.", "reads the Settings autoload"),
    (r"\bSound\.", "plays through the Sound autoload"),
    (r"\bget_tree\(", "reaches the scene tree"),
    (r"\bget_node(_or_null)?\(|\$[A-Za-z_\"%]|%[A-Z]\w*", "reaches a node"),
    (r"(?<![\w.])(randf|randi|randf_range|randi_range|randomize|randfn)\(",
     "uses the global RNG"),
    (r"\.(pick_random|shuffle)\(", "uses the global RNG"),
    (r"\bTime\.", "reads the clock"),
    (r"\bOS\.", "calls the OS"),
    (r"\bEngine\.", "reads the engine"),
    (r"\bInput\.", "reads input"),
    (r"\b(print|print_debug|prints|printt|push_warning|push_error)\(", "prints"),
    (r"\.emit\(|\bemit_signal\(", "emits a signal"),
    (r"\bawait\b", "awaits"),
]
FILE_IO = (r"\b(FileAccess|DirAccess|ConfigFile|ResourceSaver)\b", "touches files")
MUTATORS = (
    "append|append_array|push_back|push_front|pop_back|pop_front|insert|erase|clear|"
    "remove_at|sort|sort_custom|reverse|fill|resize|merge|add|remove|step|spend|set"
)


def strip_comment(line: str) -> str:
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


def strip_strings(line: str) -> str:
    return re.sub(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'', '""', line)


def functions(lines: list[str]):
    """Yields (name, is_static, params, first line no, body lines with numbers)."""
    head = re.compile(r"^(static\s+)?func\s+(\w+)\s*\((.*)")
    i = 0
    while i < len(lines):
        m = head.match(lines[i])
        if not m:
            i += 1
            continue
        sig = m.group(3)
        j = i
        while ")" not in sig.split("->")[0] and j + 1 < len(lines):
            j += 1
            sig += lines[j]
        params = [p.split(":")[0].split("=")[0].strip() for p in sig.split(")")[0].split(",")]
        body = []
        k = j + 1
        while k < len(lines) and (not lines[k].strip() or lines[k][0].isspace()):
            body.append((k + 1, lines[k]))
            k += 1
        yield m.group(2), bool(m.group(1)), [p for p in params if p], i + 1, body
        i = k


def main() -> None:
    root = Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
    side, mut = [], []
    for rel in PURE:
        raw = (root / rel).read_text(encoding="utf-8").splitlines()
        lines = [strip_strings(strip_comment(line)) for line in raw]
        rules = FORBIDDEN + ([] if rel in FILE_IO_OK else [FILE_IO])
        current = "<class>"
        for n, line in enumerate(lines, 1):
            fm = re.match(r"^(?:static\s+)?func\s+(\w+)", line)
            if fm:
                current = fm.group(1)
            for pat, what in rules:
                if re.search(pat, line):
                    side.append({"file": rel, "line": n, "func": current, "what": what})
        for name, is_static, params, _start, body in functions(lines):
            if not is_static:
                continue
            for p in params:
                pe = re.escape(p)
                hit = re.compile(
                    rf"(?<![\w.]){pe}(\.\w+)*(\[[^\]]*\])*\s*[-+*/]?=(?!=)"
                    rf"|(?<![\w.]){pe}(\.\w+)*\.({MUTATORS})\("
                )
                for n, line in body:
                    if hit.search(line):
                        mut.append({"file": rel, "line": n, "func": name,
                                    "what": "changes its argument `%s`" % p})
                        break
    json.dump({"side_effect": side, "mutates_arg": mut}, sys.stdout, indent=1)
    print()


if __name__ == "__main__":
    main()
