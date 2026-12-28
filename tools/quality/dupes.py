#!/usr/bin/env python3
"""Copy-paste finder for Shiftstack's GDScript.

Tokenizes each game script (comments dropped, strings and numbers kept as
they are), hashes every window of WINDOW tokens, and reports places where the
same window appears twice, grown to the longest shared run. Prints JSON:
  [{"tokens", "a": {"file", "line"}, "b": {"file", "line"}, "text"}]
Usage: tools/quality/dupes.py [project root] [--window N]
"""

import json
import re
import sys
from pathlib import Path

DIRS = ["board", "battle", "game", "ui", "autoload"]
WINDOW = 40
TOKEN = re.compile(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'|[A-Za-z_]\w*|\d+\.?\d*|\S')


def tokens(path: Path) -> list[tuple[str, int]]:
    out = []
    for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        for t in TOKEN.findall(line):  # Strings come whole, so a bare # is a comment.
            if t.startswith("#"):
                break
            out.append((t, n))
    return out


def main() -> None:
    args = sys.argv[1:]
    window = WINDOW
    if "--window" in args:
        window = int(args[args.index("--window") + 1])
        del args[args.index("--window") : args.index("--window") + 2]
    root = Path(args[0] if args else ".").resolve()
    files = sorted(p for d in DIRS for p in (root / d).rglob("*.gd"))
    toks = {str(p.relative_to(root)): tokens(p) for p in files}
    seen: dict[tuple, tuple[str, int]] = {}
    pairs: dict[tuple, int] = {}
    for f, ts in toks.items():
        words = [t for t, _ in ts]
        for i in range(len(words) - window + 1):
            key = tuple(words[i : i + window])
            if key in seen:
                g, j = seen[key]
                if g == f and abs(j - i) < window:
                    continue  # Overlaps itself.
                pairs.setdefault((g, j - i, f), i)  # One entry per aligned run.
            else:
                seen[key] = (f, i)
    out = []
    for (g, offset, f), i in pairs.items():
        j = i + offset
        a, b = toks[g], toks[f]
        n = window
        while j + n < len(a) and i + n < len(b) and a[j + n][0] == b[i + n][0]:
            n += 1
        out.append({
            "tokens": n,
            "a": {"file": g, "line": a[j][1]},
            "b": {"file": f, "line": b[i][1]},
            "text": " ".join(t for t, _ in b[i : i + min(n, 30)]),
        })
    # Keep the longest run for each place.
    best: dict[tuple, dict] = {}
    for d in sorted(out, key=lambda d: -d["tokens"]):
        k = (d["a"]["file"], d["b"]["file"], d["b"]["line"] // 10)
        best.setdefault(k, d)
    json.dump(sorted(best.values(), key=lambda d: -d["tokens"]), sys.stdout, indent=1)
    print()


if __name__ == "__main__":
    main()
