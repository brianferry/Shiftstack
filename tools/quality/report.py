#!/usr/bin/env python3
"""Runs every code-quality check and writes build/quality/report.md and
build/quality/findings.json. With --check, fails if any gated count grew past
tools/quality/baseline.json (a ratchet: counts may only go down). With
--write-baseline, stores the current counts as the new baseline.

Checks: gdlint (the project's rules, and a stricter set as smell signals),
gdradon complexity, Godot's analyzer warnings (needs $GODOT; skipped with
--no-godot), dead code, purity, duplication, file sizes and, with --bench,
the frame-part benchmark. Called by tools/quality.sh.
"""

import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = ROOT / "tools" / "quality"
OUT = ROOT / "build" / "quality"
DIRS = ["board", "battle", "game", "ui", "autoload"]
LINT_DIRS = DIRS + ["tests"]
MAX_LINES = 1000
NEAR_CAP = 0.9
## Analyzer warnings that don't gate: noise for this codebase's style
## (Dictionary reads are Variant; most discarded returns are append()).
ANALYZER_INFO = {"RETURN_VALUE_DISCARDED", "UNSAFE_CALL_ARGUMENT", "INFERRED_DECLARATION"}
RANK_C = 11
RANK_D = 21


def run(cmd: list[str], **kw) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, **kw)


def py(script: str, *args: str) -> object:
    r = run([sys.executable, "-I", str(HERE / script), *args])
    if r.returncode != 0:
        sys.exit("%s failed:\n%s" % (script, r.stderr))
    return json.loads(r.stdout)


def lint(rc: Path | None) -> list[dict]:
    cmd = ["gdlint", *LINT_DIRS]
    env = dict(os.environ)
    if rc is not None:  # gdlint finds its rc by walking up from the cwd.
        tmp = OUT / "strict"
        tmp.mkdir(parents=True, exist_ok=True)
        (tmp / "gdlintrc").write_text(rc.read_text())
        cmd = ["gdlint", *[str(ROOT / d) for d in LINT_DIRS]]
        r = subprocess.run(cmd, cwd=tmp, capture_output=True, text=True, env=env)
    else:
        r = run(cmd)
    out = []
    for line in (r.stdout + r.stderr).splitlines():
        m = re.match(r"(.+?):(\d+): Error: (.*) \(([\w-]+)\)$", line)
        if m:
            f = str(Path(m.group(1)).resolve().relative_to(ROOT))
            out.append({"file": f, "line": int(m.group(2)), "rule": m.group(4),
                        "message": m.group(3)})
    return out


def complexity() -> list[dict]:
    r = run(["gdradon", "cc", *DIRS])
    out, current = [], ""
    for line in r.stdout.splitlines():
        if not line.startswith(" "):
            current = line.strip()
            continue
        m = re.match(r"\s+[FCM] (\d+):\d+ (\S+) - (\w) \((\d+)\)", line)
        if m and int(m.group(4)) >= RANK_C:
            out.append({"file": current, "line": int(m.group(1)), "func": m.group(2),
                        "rank": m.group(3), "score": int(m.group(4))})
    return sorted(out, key=lambda d: -d["score"])


def sizes() -> list[dict]:
    out = []
    for d in DIRS:
        for p in sorted((ROOT / d).rglob("*.gd")):
            n = len(p.read_text(encoding="utf-8").splitlines())
            if n >= MAX_LINES * NEAR_CAP:
                out.append({"file": str(p.relative_to(ROOT)), "lines": n})
    return out


def bench(godot: str) -> list[dict]:
    r = run([godot, "--headless", "--path", ".", "-s", "addons/gut/gut_cmdln.gd",
             "-gtest=res://tools/quality/test_bench.gd", "-glog=1", "-gdisable_colors",
             "-gexit"], timeout=600)
    out = []
    for m in re.finditer(r"BENCH (\S+) median_us ([\d.]+) p99_us ([\d.]+)", r.stdout):
        out.append({"part": m.group(1), "median_us": float(m.group(2)),
                    "p99_us": float(m.group(3))})
    return out


def counts(f: dict) -> dict:
    gated_warn = [w for w in f.get("analyzer", []) if w["code"] not in ANALYZER_INFO]
    c = {
        "lint": len(f["lint"]),
        "complexity_c": sum(1 for x in f["complexity"] if x["score"] < RANK_D),
        "complexity_d_plus": sum(1 for x in f["complexity"] if x["score"] >= RANK_D),
        "dead": len(f["dead"]["dead"]),
        "purity_side_effects": len(f["purity"]["side_effect"]),
        "purity_mutates_arg": len(f["purity"]["mutates_arg"]),
        "duplicates": len(f["dupes"]),
        "files_near_cap": len(f["sizes"]),
    }
    if "analyzer" in f:
        c["analyzer"] = len(gated_warn)
    return c


def markdown(f: dict, c: dict) -> str:
    L = ["# Shiftstack code quality report", "", "## Counts (gated by the ratchet)", "",
         "| Check | Count |", "|---|---|"]
    L += ["| %s | %d |" % (k, v) for k, v in c.items()]

    def section(title: str, rows: list[str]) -> None:
        L.extend(["", "## " + title, ""] + (rows or ["None."]))

    section("Lint (project rules)", ["- %(file)s:%(line)d %(rule)s: %(message)s" % x
                                     for x in f["lint"]])
    section("Complexity (rank C and worse)", [
        "- %(file)s:%(line)d `%(func)s` %(rank)s (%(score)d)" % x for x in f["complexity"]])
    section("Dead code", ["- %(file)s:%(line)d %(kind)s `%(name)s`" % x
                          for x in f["dead"]["dead"]])
    section("Used only by tests (report, don't delete)", [
        "- %(file)s:%(line)d %(kind)s `%(name)s` (%(refs_tests)d test refs)" % x
        for x in f["dead"]["test_only"]])
    section("Purity: side effects in pure files", [
        "- %(file)s:%(line)d `%(func)s` %(what)s" % x for x in f["purity"]["side_effect"]])
    section("Purity: static functions that change their arguments", [
        "- %(file)s:%(line)d `%(func)s` %(what)s" % x for x in f["purity"]["mutates_arg"]])
    section("Duplicated code", [
        "- %d tokens: %s:%d and %s:%d: `%s…`" % (x["tokens"], x["a"]["file"], x["a"]["line"],
                                                 x["b"]["file"], x["b"]["line"], x["text"][:70])
        for x in f["dupes"]])
    section("Files near the %d-line cap" % MAX_LINES, ["- %(file)s: %(lines)d" % x
                                                       for x in f["sizes"]])
    if "analyzer" in f:
        gated = [w for w in f["analyzer"] if w["code"] not in ANALYZER_INFO]
        info: dict[str, int] = {}
        for w in f["analyzer"]:
            if w["code"] in ANALYZER_INFO:
                info[w["code"]] = info.get(w["code"], 0) + 1
        section("Analyzer warnings (gated)", [
            "- %(file)s:%(line)d %(code)s: %(message)s" % w for w in gated])
        section("Analyzer warnings (not gated, counts)", [
            "- %s: %d" % kv for kv in sorted(info.items())])
    section("Smells (stricter lint, not gated)", [
        "- %(file)s:%(line)d %(rule)s: %(message)s" % x for x in f["strict"]])
    if "bench" in f:
        section("Benchmark (µs, this machine)", [
            "- %(part)s: median %(median_us).1f, p99 %(p99_us).1f" % b for b in f["bench"]])
    return "\n".join(L) + "\n"


def main() -> None:
    args = set(sys.argv[1:])
    godot = os.environ.get("GODOT", "")
    OUT.mkdir(parents=True, exist_ok=True)
    project_lint = lint(None)
    strict_all = lint(HERE / "gdlintrc_strict")
    seen = {(x["file"], x["line"], x["rule"]) for x in project_lint}
    f: dict = {
        "lint": project_lint,
        "strict": [x for x in strict_all if (x["file"], x["line"], x["rule"]) not in seen],
        "complexity": complexity(),
        "dead": py("dead_code.py", str(ROOT)),
        "purity": py("purity.py", str(ROOT)),
        "dupes": py("dupes.py", str(ROOT)),
        "sizes": sizes(),
    }
    if "--no-godot" not in args:
        if not godot:
            sys.exit("Set GODOT to the Godot binary, or pass --no-godot.")
        f["analyzer"] = py("analyzer.py", godot, str(ROOT))
        if "--bench" in args:
            f["bench"] = bench(godot)
    c = counts(f)
    (OUT / "findings.json").write_text(json.dumps({"counts": c, **f}, indent=1))
    (OUT / "report.md").write_text(markdown(f, c))
    print("\n".join("%-20s %d" % kv for kv in c.items()))
    print("report: %s" % (OUT / "report.md"))
    base_path = HERE / "baseline.json"
    if "--write-baseline" in args:
        base_path.write_text(json.dumps(c, indent=1) + "\n")
        print("baseline written: %s" % base_path)
    if "--check" in args:
        base = json.loads(base_path.read_text())
        grew = [k for k, v in c.items() if k in base and v > base[k]]
        if grew:
            for k in grew:
                print("quality: %s grew from %d to %d" % (k, base[k], c[k]), file=sys.stderr)
            sys.exit(1)
        print("quality: no category grew past the baseline")


if __name__ == "__main__":
    main()
