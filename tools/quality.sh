#!/usr/bin/env bash
# Code-quality report: lint, complexity, Godot's analyzer warnings, dead code,
# purity, duplication and file sizes, written to build/quality/report.md.
#   tools/quality.sh                  the full report
#   tools/quality.sh --check          also fail if any gated count grew past
#                                     tools/quality/baseline.json (CI runs this)
#   tools/quality.sh --bench          add the frame-part benchmark
#   tools/quality.sh --write-baseline store the current counts as the baseline
#   tools/quality.sh --no-godot       skip the analyzer (no Godot needed)
# Godot comes from $GODOT, else the dev machine's install.
set -euo pipefail
cd "$(dirname "$0")/.."
export GODOT="${GODOT:-$HOME/Applications/Godot/GodotStable.app}"
exec python3 -I tools/quality/report.py "$@"
