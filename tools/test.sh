#!/usr/bin/env bash
# Runs the GUT test suites headless. Exits non-zero if any test fails.
#
#   tools/test.sh            unit + integration + accessibility + e2e (default)
#   tools/test.sh --fast     unit + accessibility only (pre-commit hook)
#   tools/test.sh --slow     balance simulation only (takes a minute or two)
#   tools/test.sh --all      everything, including --slow
#   tools/test.sh <dir>...   specific res:// test dirs, e.g. res://tests/unit
#
# Set GODOT to choose the engine binary (default: ~/Applications/Godot/GodotStable.app,
# then `godot` on PATH).
set -euo pipefail

cd "$(dirname "$0")/.."

GODOT="${GODOT:-}"
if [[ -z "$GODOT" ]]; then
	if [[ -x "$HOME/Applications/Godot/GodotStable.app" ]]; then
		GODOT="$HOME/Applications/Godot/GodotStable.app"
	else
		GODOT="godot"
	fi
fi

dirs=()
case "${1:-}" in
	"" ) dirs=(res://tests/unit res://tests/integration res://tests/accessibility res://tests/e2e) ;;
	--fast ) dirs=(res://tests/unit res://tests/accessibility) ;;
	--slow ) dirs=(res://tests/slow) ;;
	--all ) dirs=(res://tests/unit res://tests/integration res://tests/accessibility res://tests/e2e res://tests/slow) ;;
	* ) dirs=("$@") ;;
esac

# Make sure imports (textures, audio, class names) are current before testing.
if [[ ! -f .godot/global_script_class_cache.cfg ]] || [[ -n "$(find . -path ./.godot -prune -o -newer .godot/global_script_class_cache.cfg \( -name '*.gd' -o -name '*.png' -o -name '*.ogg' \) -print -quit)" ]]; then
	"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
fi

args=()
for d in "${dirs[@]}"; do
	args+=("-gdir=$d")
done

log="$(mktemp)"
trap 'rm -f "$log"' EXIT
set +e
"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd "${args[@]}" -ginclude_subdirs -gprefix=test_ -gsuffix=.gd -glog=1 -gdisable_colors -gexit >"$log" 2>&1
status=$?
grep -E "^(res://|    \[Failed\]|    \[Risky\]|[0-9]+/[0-9]+ passed|Totals|Scripts|Tests |Passing Tests|Failing Tests|Pending|Asserts|Time|---- )|SCRIPT ERROR|Parse Error" "$log"
set -e

if grep -qE "SCRIPT ERROR|Parse Error|Ignoring script|Nothing was run|leaked at exit|still in use at exit" "$log"; then
	echo "test.sh: script errors or leaks during the run (see above)" >&2
	status=1
fi
if [[ $status -ne 0 ]]; then
	echo "test.sh: FAILED (exit $status). Full log:" >&2
	tail -60 "$log" >&2
fi
exit "$status"
